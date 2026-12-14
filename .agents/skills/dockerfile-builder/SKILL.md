---
name: dockerfile-builder
description: >-
  Cria e valida Dockerfiles otimizados e seguros para aplicações a partir do
  diretório da app. Detecta automaticamente a linguagem/stack, gera .dockerignore
  e Dockerfile multi-stage compatível com multi-arquitetura (linux/amd64 e
  linux/arm64), imagens Alpine/unprivileged, execução rootless, HEALTHCHECK,
  varredura de segurança com Trivy e teste funcional do container com limpeza
  obrigatória após validação. Use sempre que o usuário pedir para criar, gerar
  ou otimizar um Dockerfile para uma aplicação.
---

# Dockerfile Builder (Seguro, Multi-Stage e Validado)

Runbook para analisar o diretório de uma aplicação, gerar um `Dockerfile` enxuto e seguro (multi-stage, Alpine/unprivileged, rootless, `HEALTHCHECK`), auditar com **Trivy** e validar funcionalmente o container gerado.

---

## Entrada Esperada

- **`app_dir`**: caminho do diretório onde o código da aplicação está contido (se omitido, pergunte ao usuário ou use o diretório raiz do projeto caso haja um único projeto nele).

---

## Passo 1: Analisar a Aplicação e Detectar a Stack

Inspecione os arquivos dentro de `app_dir` para identificar:

1. **Linguagem, runtime e gerenciador de pacotes:**
   - **Node.js / TypeScript:** `package.json`, `package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`, `tsconfig.json`
   - **Python:** `pyproject.toml`, `requirements.txt`, `poetry.lock`, `uv.lock`
   - **Go:** `go.mod`, `go.sum`
   - **Java / Kotlin:** `pom.xml`, `build.gradle`, `build.gradle.kts`
   - **Rust:** `Cargo.toml`, `Cargo.lock`
   - **.NET:** `*.csproj`, `*.sln`
   - **Frontend SPA / Estático:** `vite.config.*`, `next.config.*`, `angular.json`, `index.html`
2. **Detalhes de execução:**
   - Comando de build e diretório de saída (ex.: `dist/`, `build/`, binário compilado, `.jar`).
   - Comando de inicialização em produção (ex.: `node dist/main.js`, `gunicorn`, `uvicorn`, binário Go/Rust).
   - Porta da aplicação (preferir porta não privilegiada `>= 1024`, ex.: `8080`, `3000`).
   - Endpoint de healthcheck existente (ex.: `/health`, `/healthz`, `/readyz`, `/`).
3. **Criar ou atualizar `<app_dir>/.dockerignore`:**
   - Ignore arquivos desnecessários e sensíveis para reduzir o contexto de build e evitar vazamento de credenciais: `.git`, `.gitignore`, `.env*`, `node_modules`, `__pycache__`, `.venv`, `target/`, `dist/`, `coverage/`, `*.log`, `Dockerfile`, `compose*.yaml`.

---

## Passo 2: Gerar o `Dockerfile` com Boas Práticas Obrigatórias

Crie `<app_dir>/Dockerfile` aplicando **todas** as práticas abaixo:

1. **Multi-Stage Build e Multi-Arquitetura (`linux/amd64` e `linux/arm64`) obrigatórios:**
   - Estágio `builder` (`AS builder`): instala dependências de compilação/build e gera o artefato final.
   - Estágio final (`runtime`): copia **apenas** os artefatos necessários e dependências de produção (usando `COPY --from=builder --chown=appuser:appgroup ...`).
   - **Compatibilidade `amd64` e `arm64`:**
     - Utilize apenas imagens base oficiais com manifesto multi-arch (`linux/amd64` e `linux/arm64`).
     - Nunca hardcode arquiteturas (como `amd64` ou `x86_64`) em URLs de download ou flags de compilação.
     - Em linguagens compiladas (Go, Rust, etc.), aproveite os argumentos automáticos do BuildKit (`ARG TARGETOS`, `ARG TARGETARCH`, `ARG BUILDPLATFORM`) — ex.: `FROM --platform=$BUILDPLATFORM golang:1.23-alpine AS builder` com `CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build ...` — para cross-compilação rápida e portátil.
2. **Imagens Base Enxutas (Alpine / Unprivileged) com Versão Fixa:**
   - **Nunca** utilize a tag `:latest`. Fixe a versão major/minor (ex.: `node:22-alpine`, `python:3.12-alpine`, `golang:1.23-alpine`, `eclipse-temurin:21-jre-alpine`).
   - Para SPAs / conteúdo estático, utilize imagem **unprivileged** como `nginxinc/nginx-unprivileged:1.27-alpine` (porta `8080`, já executa sem root).
   - Para binários estáticos (Go/Rust), utilize `alpine:3.21` (com `ca-certificates` e usuário non-root) ou `gcr.io/distroless/static-debian12:nonroot` (se usar distroless sem shell, garanta que o `HEALTHCHECK` use um subcomando do próprio binário, ou prefira `alpine` quando precisar de `wget` para o `HEALTHCHECK`).
3. **Container Rootless / Unprivileged obrigatório:**
   - Crie grupo e usuário dedicados com UID/GID não-zero (ex.: `10001`):
     ```dockerfile
     RUN addgroup -S -g 10001 appgroup \
       && adduser -S -u 10001 -G appgroup appuser
     ```
   - Garanta que apenas os diretórios estritamente necessários pertençam ao `appuser`.
   - Defina explicitamente `USER 10001:10001` (ou `USER appuser`) antes de `ENTRYPOINT`/`CMD`.
   - Nunca execute o processo da aplicação como `root` (`uid=0`) nem escute em portas privilegiadas (`< 1024`).
4. **Otimização de Camadas e Segurança:**
   - Copie primeiro os manifests de dependências (`package*.json`, `go.mod`, `requirements.txt`, `pom.xml`) para maximizar cache de layers.
   - Use `apk add --no-cache`, `npm ci --omit=dev && npm cache clean --force`, `pip install --no-cache-dir`.
   - Use `ENTRYPOINT` / `CMD` no formato *exec* (`["..."]`) para propagação correta de `SIGTERM`.
   - Declare `EXPOSE <porta>`.
5. **`HEALTHCHECK` obrigatório:**
   - Inclua `HEALTHCHECK` usando ferramentas já presentes na imagem base (em Alpine, `wget` já vem incluso no BusyBox):
     ```dockerfile
     HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
       CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:8080/health || exit 1
     ```
   - Para aplicações sem HTTP (workers/gRPC), utilize verificação compatível (ex.: comando de probe do runtime ou checagem de socket TCP/processo).

---

## Passo 3: Construir a Imagem (Multi-Arch `amd64` + `arm64`) e Verificar Tamanho

Garanta que o `Dockerfile` realiza build com sucesso tanto para **`linux/amd64`** quanto para **`linux/arm64`** usando **Docker Buildx**:

```bash
# 1. Garantir um builder buildx ativo com suporte multi-arch
docker buildx inspect multiarch-builder >/dev/null 2>&1 || \
  docker buildx create --name multiarch-builder --driver docker-container --use
docker buildx use multiarch-builder

# 2. Validar o build simultâneo para linux/amd64 e linux/arm64 (sem push)
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  -t <app-name>:local \
  <app_dir>

# 3. Carregar a imagem da arquitetura local no daemon Docker para scan Trivy e teste funcional
docker buildx build \
  --load \
  -t <app-name>:local \
  <app_dir>

docker images <app-name>:local
```

*(Quando o objetivo for publicar em um registry, utilize `--platform linux/amd64,linux/arm64 --push` para gerar a manifest list multi-arch).*

Confirme que o build multi-arch (`linux/amd64` e `linux/arm64`) concluiu sem erros e registre o tamanho final da imagem.

---

## Passo 4: Varredura de Segurança com Trivy

Execute a análise de **misconfigurations** no `Dockerfile` e de **vulnerabilidades** na imagem gerada usando o **Trivy** (local ou via container `aquasec/trivy:latest` caso o binário `trivy` não esteja instalado):

```bash
# 1. Misconfiguration scan no Dockerfile
if command -v trivy >/dev/null 2>&1; then
  trivy config --severity HIGH,CRITICAL <app_dir>/Dockerfile
  trivy image --severity HIGH,CRITICAL --ignore-unfixed <app-name>:local
else
  docker run --rm -v "$(realpath <app_dir>):/src:ro" \
    aquasec/trivy:latest config --severity HIGH,CRITICAL /src/Dockerfile
  docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
    aquasec/trivy:latest image --severity HIGH,CRITICAL --ignore-unfixed <app-name>:local
fi
```

- Se o Trivy apontar **misconfigurations** ou **vulnerabilidades corrigíveis (`HIGH`/`CRITICAL`)**, corrija o `Dockerfile` (ex.: atualize a tag da imagem base, execute `apk upgrade --no-cache`, ajuste `USER`/`HEALTHCHECK`), refaça o `docker build` e reexecute o Trivy até zerar achados corrigíveis.

---

## Passo 5: Testar Funcionalmente o Container

Valide que o container gerado realmente funciona em condições restritas de segurança:

1. **Subir o container de teste (com hardening):**
   ```bash
   docker run -d --name <app-name>-test \
     --cap-drop=ALL \
     --security-opt=no-new-privileges:true \
     -p 18080:<porta-container> \
     <app-name>:local
   ```
   *(Adicione variáveis de ambiente mínimas de teste via `-e` apenas se a aplicação exigir configuração para iniciar).*

2. **Executar as 4 verificações obrigatórias:**
   - **Status em execução e logs:**
     ```bash
     docker ps --filter "name=<app-name>-test"
     docker logs --tail 50 <app-name>-test
     ```
   - **Confirmar execução rootless (`uid != 0`):**
     ```bash
     docker exec <app-name>-test id
     ```
   - **Confirmar `HEALTHCHECK` (`healthy`):**
     Aguarde o `start-period` / ciclo do check e verifique:
     ```bash
     docker inspect --format='{{.State.Health.Status}}' <app-name>-test
     ```
   - **Confirmar resposta funcional da aplicação:**
     ```bash
     curl -fsS -i http://127.0.0.1:18080/<endpoint-health-ou-raiz>
     ```
     *(Para workers/CLIs sem HTTP, valide nos logs que o processo iniciou e permanece estável sem erros).*

3. **Encerramento e limpeza obrigatória após os testes:**
   - Assim que os containers forem testados e confirmados funcionais, **mate e remova** os containers de teste para não deixar processos/portas ocupadas no host:
     ```bash
     docker kill <app-name>-test 2>/dev/null || true
     docker rm -f <app-name>-test
     ```

- Se qualquer teste falhar (crash loop, erro de permissão por ser non-root, falha no healthcheck ou resposta inválida), diagnostique pelos logs, corrija o `Dockerfile`, refaça build + Trivy + teste funcional até passar completamente.

---

## Passo 6: Relatório Final

Apresente ao usuário um resumo objetivo contendo:
- **Linguagem / stack detectada** e arquivos criados (`Dockerfile` e `.dockerignore`).
- **Imagem base escolhida** (multi-stage, Alpine/unprivileged), confirmação de **build multi-arch (`linux/amd64` e `linux/arm64`)** e **tamanho final da imagem**.
- **Resultado do Trivy** (`trivy config` e `trivy image` — vulnerabilidades `HIGH`/`CRITICAL`).
- **Resultado do teste funcional:** usuário/UID confirmado (rootless), status do `HEALTHCHECK` (`healthy`), resposta da aplicação e confirmação de que o container de teste foi encerrado e removido.
