---
name: docker-build-push
description: >-
  Executa o fluxo completo e padrão ouro de build multi-arquitetura (linux/amd64
  e linux/arm64), validação de segurança com Trivy, smoke test rootless, geração
  de SBOM/Provenance (SLSA), push para registries (Docker Hub, GHCR, Amazon ECR
  ou Floci ECR), inspeção pós-push do manifest list e preenchimento/atualização
  automática do README da imagem (local e sincronização da descrição no Docker
  Hub). Use sempre que o usuário pedir para fazer build e push de imagem Docker,
  publicar container em registry ou preencher/atualizar o README do Docker Hub.
---

# Docker Build, Push & README (Padrão Ouro)

Runbook para construir, auditar, publicar imagens Docker multi-arquitetura com boas práticas de *supply chain* (OCI Labels, SemVer + Git SHA, Trivy gate, SBOM e Provenance) e manter o **README da imagem** completo e sincronizado com o registry.

---

## Entradas Esperadas

Confirme (ou detecte automaticamente a partir do projeto/Git) antes de iniciar:

- **`app_dir`**: diretório da aplicação contendo o `Dockerfile` (se não existir `Dockerfile`, acione primeiro a skill `dockerfile-builder`).
- **`registry` / `repository`**: destino da imagem (ex.: `docker.io/<usuario>/<app>`, `ghcr.io/<org>/<app>`, `<account>.dkr.ecr.<region>.amazonaws.com/<app>`).
- **`version`**: versão SemVer a publicar (ex.: `1.2.0` — ou inferida da última tag Git).
- **`sync_dockerhub_readme`**: booleano (padrão `true` quando o destino for Docker Hub e credenciais estiverem disponíveis).

---

## Regras Obrigatórias (Padrão Ouro)

1. **Nunca publicar sem passar pelo gate de segurança e smoke test:** o push só acontece após `trivy config`, `trivy image` (zero vulnerabilidades `HIGH`/`CRITICAL` corrigíveis) e teste funcional rootless passarem.
2. **Tags imutáveis obrigatórias:** publique sempre ao menos **SemVer (`vX.Y.Z` ou `X.Y.Z`)** e **Git SHA curto (`sha-<7chars>`)**. A tag `latest` é opcional e **somente** para releases estáveis da branch `main`.
3. **Multi-Arquitetura + Supply Chain:** use sempre `docker buildx build --platform linux/amd64,linux/arm64` com `--sbom=true` e `--provenance=mode=max` (quando suportado pelo registry) e **labels OCI padrão**.
4. **Zero segredos expostos:** nunca grave senhas/PATs em arquivos, comandos no histórico ou logs. Use sempre `--password-stdin` e variáveis de ambiente (`DOCKERHUB_TOKEN`, `GITHUB_TOKEN`, `AWS_*`).
5. **README sempre atualizado:** toda publicação deve gerar ou atualizar o `DOCKERHUB.md` (ou seção de container no `README.md`) com tags reais, digest `sha256`, comando `docker run` hardened, `compose.yaml`, variáveis de ambiente, portas, `HEALTHCHECK` e resumo de segurança.

---

## Passo 1: Pré-Flight, Contexto e Autenticação no Registry

1. **Coletar metadados do repositório e da aplicação:**
   ```bash
   GIT_SHA=$(git rev-parse --short=7 HEAD)
   GIT_SHA_FULL=$(git rev-parse HEAD)
   GIT_REMOTE=$(git config --get remote.origin.url | sed -E 's#git@github\.com:#https://github.com/#; s#\.git$##')
   BUILD_DATE=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
   ```
2. **Validar presença de `Dockerfile` e `.dockerignore` em `<app_dir>`:**
   - Confirme que o `Dockerfile` é multi-stage, rootless (`USER` não-zero) e possui `HEALTHCHECK`. Caso falte algum item, corrija seguindo `dockerfile-builder` antes de prosseguir.
3. **Validar autenticação no registry alvo (sem expor credenciais):**
   - **Docker Hub:**
     ```bash
     echo "$DOCKERHUB_TOKEN" | docker login -u "$DOCKERHUB_USERNAME" --password-stdin
     ```
   - **GitHub Container Registry (GHCR):**
     ```bash
     echo "$GITHUB_TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
     ```
   - **Amazon ECR (AWS ou Floci local):**
     ```bash
     aws ecr get-login-password --region "$AWS_DEFAULT_REGION" \
       | docker login --username AWS --password-stdin "<account>.dkr.ecr.<region>.amazonaws.com"
     ```
   *(Se o usuário já estiver autenticado no `~/.docker/config.json`, apenas confirme o login antes do push).*

---

## Passo 2: Build Local, Gate Trivy e Smoke Test (Fail-Fast)

Antes de enviar qualquer layer para o registry, valide a imagem localmente na arquitetura do host:

1. **Garantir builder Buildx multi-arch ativo:**
   ```bash
   docker buildx inspect multiarch-builder >/dev/null 2>&1 || \
     docker buildx create --name multiarch-builder --driver docker-container --use
   docker buildx use multiarch-builder
   ```

2. **Build local com `--load` para auditoria:**
   ```bash
   docker buildx build \
     --load \
     -t "<image-local>:scan" \
     "<app_dir>"
   ```

3. **Varredura de segurança com Trivy (`config` + `image`):**
   ```bash
   if command -v trivy >/dev/null 2>&1; then
     trivy config --severity HIGH,CRITICAL --exit-code 1 "<app_dir>/Dockerfile"
     trivy image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "<image-local>:scan"
   else
     docker run --rm -v "$(realpath <app_dir>):/src:ro" \
       aquasec/trivy:latest config --severity HIGH,CRITICAL --exit-code 1 /src/Dockerfile
     docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
       aquasec/trivy:latest image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "<image-local>:scan"
   fi
   ```
   - **Fail-fast:** se houver qualquer vulnerabilidade `HIGH`/`CRITICAL` corrigível ou misconfiguration, **interrompa o push**, corrija o `Dockerfile` e repita o passo 2.

4. **Smoke test funcional com hardening + limpeza obrigatória:**
   ```bash
   docker run -d --name "<app>-smoke" \
     --cap-drop=ALL \
     --security-opt=no-new-privileges:true \
     -p 18080:<porta-container> \
     "<image-local>:scan"

   # Validar execução rootless (uid != 0)
   docker exec "<app>-smoke" id

   # Aguardar HEALTHCHECK = healthy e testar endpoint
   docker inspect --format='{{.State.Health.Status}}' "<app>-smoke"
   curl -fsS -I "http://127.0.0.1:18080/<health-endpoint>"

   # Limpeza obrigatória
   docker rm -f "<app>-smoke"
   ```

---

## Passo 3: Build Multi-Arch, OCI Labels, SBOM/Provenance e Push

Execute o build definitivo para `linux/amd64` e `linux/arm64` com push direto do manifest list, tags imutáveis e metadados OCI:

```bash
VERSION="<X.Y.Z>"            # ex.: 1.2.0
MAJOR_MINOR="${VERSION%.*}"  # ex.: 1.2
IMAGE="<registry>/<repo>"    # ex.: docker.io/usuario/minha-app

docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --sbom=true \
  --provenance=mode=max \
  --label "org.opencontainers.image.title=<app-name>" \
  --label "org.opencontainers.image.description=<descricao-curta>" \
  --label "org.opencontainers.image.version=${VERSION}" \
  --label "org.opencontainers.image.revision=${GIT_SHA_FULL}" \
  --label "org.opencontainers.image.created=${BUILD_DATE}" \
  --label "org.opencontainers.image.source=${GIT_REMOTE}" \
  --label "org.opencontainers.image.licenses=<MIT|Apache-2.0>" \
  -t "${IMAGE}:${VERSION}" \
  -t "${IMAGE}:${MAJOR_MINOR}" \
  -t "${IMAGE}:sha-${GIT_SHA}" \
  -t "${IMAGE}:latest" \
  --push \
  "<app_dir>"
```

*(Omita `-t "${IMAGE}:latest"` quando estiver publicando pré-releases como `-rc.1`/`-beta.1` ou branches fora da `main`. Em registries que não suportam attestations OCI — como alguns registries privados legados — substitua `--sbom=true --provenance=mode=max` por `--provenance=false` e registre isso no relatório).*

---

## Passo 4: Verificação Pós-Push (Manifest List & Digest)

Confirme no registry que o manifest list multi-arquitetura foi publicado corretamente e capture o **digest imutável**:

```bash
docker buildx imagetools inspect "${IMAGE}:${VERSION}"
```

Verifique na saída:
- [ ] Digest principal (`Digest: sha256:...`)
- [ ] Presença de `linux/amd64` e `linux/arm64`
- [ ] Attestations (`vnd.docker.reference.type=attestation-manifest`) quando habilitados

*(Opcional — Supply Chain avançado)*: caso `cosign` esteja disponível e o usuário utilize assinatura keyless/KMS:
```bash
cosign sign "${IMAGE}@<sha256-digest>"
```

---

## Passo 5: Preencher o README da Imagem e Sincronizar com o Docker Hub

1. **Gerar ou atualizar `<app_dir>/DOCKERHUB.md`** (e a seção de container do `README.md`, se existir) usando o template padrão ouro em [references/readme-template.md](./references/readme-template.md).
   - Preencha **com dados reais coletados nos passos anteriores** (nunca deixe placeholders `TODO` ou `<...>`):
     - Nome completo da imagem e badges (Docker Pulls, Image Size, Platforms, Trivy)
     - Tabela de tags publicadas (`VERSION`, `MAJOR_MINOR`, `sha-<GIT_SHA>`, `latest`) e o `sha256` digest real
     - Comandos `docker pull` e `docker run` com flags de hardening (`--cap-drop=ALL`, `--security-opt=no-new-privileges:true`)
     - Exemplo funcional de `compose.yaml`
     - Tabela real de portas, variáveis de ambiente, volumes e `HEALTHCHECK` extraídos do `Dockerfile`
     - Seção de Segurança & Supply Chain (UID rootless, imagem base, data/status do Trivy, SBOM/Provenance)
2. **Sincronizar a descrição no Docker Hub (quando aplicável):**
   - Se o destino for Docker Hub e `DOCKERHUB_USERNAME` + `DOCKERHUB_TOKEN` estiverem disponíveis no ambiente, atualize a página do repositório via API oficial do Docker Hub (limite de 25.000 bytes para `full_description`):
     ```bash
     TOKEN=$(curl -fsSL -X POST https://hub.docker.com/v2/users/login/ \
       -H "Content-Type: application/json" \
       -d "{\"username\":\"${DOCKERHUB_USERNAME}\",\"password\":\"${DOCKERHUB_TOKEN}\"}" \
       | jq -r '.token')

     jq -Rs --arg desc "<descricao-curta-ate-100-chars>" \
       '{full_description: ., description: $desc}' "<app_dir>/DOCKERHUB.md" \
     | curl -fsSL -X PATCH "https://hub.docker.com/v2/repositories/${DOCKERHUB_USERNAME}/<repo>/" \
       -H "Authorization: JWT ${TOKEN}" \
       -H "Content-Type: application/json" \
       -d @- >/dev/null
     ```
   - Caso as credenciais de API do Docker Hub não estejam definidas no shell, salve `<app_dir>/DOCKERHUB.md` completo e informe ao usuário que pode sincronizá-lo automaticamente via GitHub Actions (`peter-evans/dockerhub-description@v4`) ou colando no portal do Docker Hub.

---

## Passo 6: Relatório Final

Apresente ao usuário um resumo objetivo contendo:
- **Imagem e tags publicadas** (`VERSION`, `MAJOR_MINOR`, `sha-<GIT_SHA>`, `latest` se aplicável).
- **Digest imutável** (`sha256:...`) e **arquiteturas confirmadas** (`linux/amd64`, `linux/arm64`) + status de SBOM/Provenance.
- **Resultado do gate de segurança:** Trivy (`config` e `image`) e smoke test (UID rootless + `HEALTHCHECK` healthy + container removido).
- **README atualizado:** caminho clicável de `DOCKERHUB.md` / `README.md` e status da sincronização no Docker Hub.
