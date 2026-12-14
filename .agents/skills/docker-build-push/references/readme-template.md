# Template Padrão Ouro — `DOCKERHUB.md` / README de Imagem Docker

Use este template como referência ao gerar ou atualizar `<app_dir>/DOCKERHUB.md` (compatível com o limite de 25 KB do Docker Hub e renderização limpa em GitHub/GHCR). Substitua todos os campos pelos valores reais coletados no build.

```markdown
# <Nome da Aplicação>

![Platforms](https://img.shields.io/badge/platforms-linux%2Famd64%20%7C%20linux%2Farm64-blue)
![Rootless](https://img.shields.io/badge/user-non--root%20(UID%2010001)-success)
![Trivy](https://img.shields.io/badge/trivy-0%20HIGH%2FCRITICAL-brightgreen)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

<Descrição objetiva em 1–2 frases do que a imagem entrega e qual stack/runtime utiliza.>

---

## Tags e Arquiteturas Suportadas

| Tag | Tipo | Arquiteturas | Digest (`sha256`) |
| :--- | :--- | :--- | :--- |
| `<X.Y.Z>` | Release imutável (SemVer) | `linux/amd64`, `linux/arm64` | `sha256:<digest-curto>...` |
| `<X.Y>` | Minor rolling | `linux/amd64`, `linux/arm64` | `sha256:<digest-curto>...` |
| `sha-<7chars>` | Commit imutável | `linux/amd64`, `linux/arm64` | `sha256:<digest-curto>...` |
| `latest` | Última release estável (`main`) | `linux/amd64`, `linux/arm64` | `sha256:<digest-curto>...` |

> **Recomendação para produção:** fixe sempre uma tag imutável (`<X.Y.Z>` ou `sha-<7chars>`) ou o digest completo `@sha256:...`.

---

## Quick Start

### `docker pull` e `docker run` (com Hardening)

```bash
docker pull <registry>/<repo>:<X.Y.Z>

docker run -d \
  --name <app-name> \
  --restart unless-stopped \
  --cap-drop=ALL \
  --security-opt=no-new-privileges:true \
  -p 8080:<porta-container> \
  <registry>/<repo>:<X.Y.Z>
```

### Docker Compose (`compose.yaml`)

```yaml
services:
  app:
    image: <registry>/<repo>:<X.Y.Z>
    container_name: <app-name>
    restart: unless-stopped
    ports:
      - "8080:<porta-container>"
    cap_drop:
      - ALL
    security_opt:
      - no-new-privileges:true
    healthcheck:
      test: ["CMD", "wget", "--no-verbose", "--tries=1", "--spider", "http://127.0.0.1:<porta-container>/<health-endpoint>"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 15s
```

---

## Configuração

### Portas Expostas

| Porta | Protocolo | Descrição |
| :--- | :---: | :--- |
| `<porta-container>` | TCP | Porta HTTP não privilegiada da aplicação |

### Variáveis de Ambiente

| Variável | Obrigatória | Padrão | Descrição |
| :--- | :---: | :--- | :--- |
| `<VAR_EXEMPLO>` | Não | `<valor>` | <Propósito da variável> |

*(Caso a imagem não exija variáveis de ambiente, informe explicitamente: "Nenhuma variável de ambiente obrigatória".)*

### Healthcheck

- **Endpoint:** `GET http://127.0.0.1:<porta-container>/<health-endpoint>`
- **Intervalo / Timeout / Retries:** `30s` / `5s` / `3`

---

## Segurança e Supply Chain

- **Multi-stage build:** artefato final isolado sem ferramentas de compilação.
- **Execução Rootless:** container roda com usuário não-privilegiado (`UID <uid>`).
- **Imagem Base:** `<imagem-base-com-versao-fixa>` (enxuta e sem tag `:latest`).
- **Varredura Trivy:** validada sem vulnerabilidades `HIGH`/`CRITICAL` corrigíveis (`--ignore-unfixed`).
- **SBOM & Provenance (SLSA):** attestations OCI anexados ao manifest list via BuildKit (`--sbom=true --provenance=mode=max`).

Inspeção do manifesto e attestations:

```bash
docker buildx imagetools inspect <registry>/<repo>:<X.Y.Z>
```

---

## Código-Fonte e Licença

- **Repositório:** `<url-do-repositorio>`
- **Licença:** `<MIT | Apache-2.0>`
```
