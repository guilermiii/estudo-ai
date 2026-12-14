# Tutorial: Configurando o GitHub MCP Server no Antigravity CLI (`agy`)

Este guia mostra como configurar e utilizar o **[GitHub MCP Server](https://github.com/github/github-mcp-server)** oficial no **Antigravity CLI (`agy`)** usando as duas principais abordagens suportadas:

1. **Servidor Remoto do GitHub** (via *Streamable HTTP*) — mais rápido de configurar, sem precisar rodar containers localmente, usando **GitHub PAT** *(mais simples)* ou **OAuth manual** (`clientId`/`clientSecret`).
2. **Servidor Local via Docker** (via *stdio*) — ideal para isolamento local, controle fino por variáveis de ambiente ou uso com GitHub Enterprise Server (`ghe.com` / self-hosted).

---

## Comparativo Rápido

| Característica | Forma 1: Servidor Remoto | Forma 2: Local com Docker |
| :--- | :--- | :--- |
| **Transporte MCP** | Streamable HTTP (`https://api.githubcopilot.com/mcp/`) | `stdio` (`docker run -i --rm ...`) |
| **Autenticação** | GitHub PAT (`Authorization: Bearer`) ou OAuth manual (`oauth.clientId` + `clientSecret`) | GitHub PAT (`GITHUB_PERSONAL_ACCESS_TOKEN`) ou OAuth local |
| **Dependências locais** | Nenhuma | Docker instalado e em execução |
| **GitHub Enterprise Server** | Apenas `github.com` | Suporta `GITHUB_HOST` / `--gh-host` |
| **Customização de toolsets** | Headers (`X-MCP-Toolsets`, `X-MCP-Readonly`) | Variáveis de ambiente (`GITHUB_TOOLSETS`, `GITHUB_READ_ONLY`) |

---

## Pré-requisitos

- **Antigravity CLI (`agy`)** instalado e autenticado (`agy login`).
- Uma conta no **GitHub** com acesso aos repositórios desejados.
- *(Apenas para a Forma 2)* **Docker** instalado e com o daemon ativo (`docker info`).

---

## Forma 1: Servidor Remoto do GitHub (`Streamable HTTP`)

O servidor remoto hospedado pelo GitHub (`https://api.githubcopilot.com/mcp/`) usa **Streamable HTTP**.

> **Atenção sobre OAuth automático:** o servidor OAuth do GitHub (`https://github.com/login/oauth`) **não suporta** *Client ID Metadata Documents (CIMD)* nem *Dynamic Client Registration (DCR)*. Por isso, registrar apenas a URL (`agy mcp add github https://api.githubcopilot.com/mcp/`) **sem** credenciais resulta no erro:
> `✗ github  error: calling "initialize": sending "initialize": Unauthorized`
>
> Para conectar ao servidor remoto no `agy`, escolha uma das duas opções abaixo: **PAT** (mais rápida e recomendada) ou **OAuth manual** (criando um OAuth App no GitHub).

### Opção 1A (Recomendada): Autenticação via GitHub PAT (`Authorization: Bearer`)

É o caminho mais rápido para uso pessoal, sem precisar criar um OAuth App nem rodar Docker.

#### Passo 1: Criar um GitHub Personal Access Token (PAT)

1. Acesse [GitHub Personal Access Tokens](https://github.com/settings/personal-access-tokens/new) (*Fine-grained*) ou *Classic Tokens*.
2. Conceda apenas as permissões mínimas necessárias (por exemplo, `Contents`, `Issues`, `Pull requests` no Fine-grained, ou `repo` no Classic).
3. Exporte o token em uma variável temporária no terminal:
   ```bash
   export GITHUB_PAT="ghp_seu_token_aqui"
   ```

#### Passo 2: Registrar o servidor no `agy`

##### Pelo terminal (`agy mcp add`)

```bash
agy mcp add \
  -H "Authorization: Bearer $GITHUB_PAT" \
  github https://api.githubcopilot.com/mcp/
```

> URLs que começam com `https://` são detectadas automaticamente como transporte `http` (Streamable HTTP). O comando salva a entrada em `~/.gemini/config/mcp_config.json`.

##### Ou editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "github": {
      "serverUrl": "https://api.githubcopilot.com/mcp/",
      "headers": {
        "Authorization": "Bearer ghp_seu_token_aqui"
      }
    }
  }
}
```

Proteja o arquivo para que apenas seu usuário consiga lê-lo:

```bash
chmod 600 ~/.gemini/config/mcp_config.json
```

Recarregue o `agy` e abra `/mcp`: o servidor **`github`** já deve aparecer conectado (`✓`).

---

### Opção 1B: Autenticação via OAuth 2.0 Manual (`oauth` no `mcp_config.json`)

Se preferir usar OAuth 2.0 com PKCE em vez de um PAT fixo, você precisa registrar um OAuth App próprio no GitHub e informar `clientId` e `clientSecret` no `mcp_config.json`.

#### Passo 1: Criar um GitHub OAuth App

1. Acesse [GitHub Developer Settings → OAuth Apps](https://github.com/settings/developers) e clique em **New OAuth App**.
2. Preencha os campos:
   - **Application name**: ex. `Antigravity CLI MCP`
   - **Homepage URL**: `https://antigravity.google`
   - **Authorization callback URL**:
     ```text
     https://antigravity.google/oauth-callback
     ```
3. Após criar o app, copie o **Client ID** e clique em **Generate a new client secret** para obter o **Client Secret**.

#### Passo 2: Configurar o bloco `oauth` em `~/.gemini/config/mcp_config.json`

```json
{
  "mcpServers": {
    "github": {
      "serverUrl": "https://api.githubcopilot.com/mcp/",
      "oauth": {
        "clientId": "SEU_CLIENT_ID",
        "clientSecret": "SEU_CLIENT_SECRET"
      }
    }
  }
}
```

Proteja o arquivo:

```bash
chmod 600 ~/.gemini/config/mcp_config.json
```

#### Passo 3: Autenticar pelo `/mcp` dentro do `agy`

1. Abra (ou recarregue) o Antigravity CLI:
   ```bash
   agy
   ```
2. No prompt interativo, execute:
   ```text
   /mcp
   ```
3. Use as setas `↑` / `↓` para selecionar o servidor **`github`** (agora ele aparecerá com o selo `[Auth Needed]`).
4. Pressione `Enter` para abrir o menu de ações inline.
5. Use `←` / `→` para selecionar **Authenticate** e pressione `Enter`.
6. Conclua o login na página do GitHub que será aberta no navegador (ou copie a URL exibida caso esteja em um terminal remoto/SSH).
7. Copie o **código de autorização** gerado e cole-o no terminal do `agy`.

Assim que autenticado, o servidor reconecta automaticamente, exibe `✓` e `[Authed]`, e o token OAuth fica armazenado em `~/.gemini/antigravity/mcp_oauth_tokens.json` (com renovação automática).

---

### Passo Opcional (Servidor Remoto): Restringir toolsets ou ativar modo somente leitura

Por padrão, o GitHub MCP Server expõe os conjuntos de ferramentas padrão (`context`, `repos`, `issues`, `pull_requests`, `users`). Você pode enviar headers customizados para reduzir o uso de contexto ou bloquear operações de escrita (combinando com o header `Authorization` da Opção 1A ou com o bloco `oauth` da Opção 1B):

```json
{
  "mcpServers": {
    "github": {
      "serverUrl": "https://api.githubcopilot.com/mcp/",
      "headers": {
        "Authorization": "Bearer ghp_seu_token_aqui",
        "X-MCP-Toolsets": "repos,issues,pull_requests",
        "X-MCP-Readonly": "true"
      }
    }
  }
}
```

Ou via CLI (com PAT):

```bash
agy mcp add \
  -H "Authorization: Bearer $GITHUB_PAT" \
  -H "X-MCP-Toolsets: repos,issues,pull_requests" \
  -H "X-MCP-Readonly: true" \
  github https://api.githubcopilot.com/mcp/
```

---

## Forma 2: Servidor Local com Docker (`stdio`)

Executar o `github-mcp-server` em container Docker via `stdio` é ideal quando você precisa rodar o servidor localmente, usar um **Personal Access Token (PAT)** dedicado com escopos estritos ou conectar a uma instância **GitHub Enterprise Server**.

### Passo 1: Criar um GitHub Personal Access Token (PAT)

1. Acesse [GitHub Personal Access Tokens](https://github.com/settings/personal-access-tokens/new) (Fine-grained) ou Classic Tokens.
2. Conceda apenas as permissões mínimas necessárias para o seu uso (por exemplo, `repo` para repositórios, `read:org` para organizações, `workflow` para Actions).
3. Guarde o token gerado em uma variável de ambiente temporária para facilitar o cadastro:
   ```bash
   export GITHUB_PAT="ghp_seu_token_aqui"
   ```

### Passo 2: Registrar o servidor Docker no Antigravity CLI

#### Opção A — Pelo terminal (`agy mcp add`)

> **Importante:** no `agy mcp add`, todas as flags do `agy` (`-e`, `-t`, `-H`) devem vir **antes** do `<name>`, e você precisa usar `--` antes do comando `docker` para que flags como `-i`, `--rm` e `-e` sejam repassadas ao Docker em vez de interpretadas pelo `agy`.

```bash
agy mcp add \
  -e GITHUB_PERSONAL_ACCESS_TOKEN="$GITHUB_PAT" \
  github -- \
  docker run -i --rm -e GITHUB_PERSONAL_ACCESS_TOKEN ghcr.io/github/github-mcp-server
```

#### Opção B — Editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "github": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "-e",
        "GITHUB_PERSONAL_ACCESS_TOKEN",
        "-e",
        "GITHUB_TOOLSETS",
        "-e",
        "GITHUB_READ_ONLY",
        "ghcr.io/github/github-mcp-server"
      ],
      "env": {
        "GITHUB_PERSONAL_ACCESS_TOKEN": "ghp_seu_token_aqui",
        "GITHUB_TOOLSETS": "repos,issues,pull_requests",
        "GITHUB_READ_ONLY": "0"
      }
    }
  }
}
```

> **Modo somente leitura:** altere `"GITHUB_READ_ONLY": "1"` para impedir que o agente crie issues, comente, faça commits ou dê merge em Pull Requests.

### Variantes úteis no Docker

- **GitHub Enterprise Server / `ghe.com`**: adicione `-e GITHUB_HOST` em `args` e `"GITHUB_HOST": "https://github.suaempresa.com"` em `env`.
- **Docker com OAuth local (sem PAT)**: a imagem oficial também suporta login OAuth local em `github.com` expondo a porta de callback `127.0.0.1:8085`:
  ```json
  {
    "mcpServers": {
      "github": {
        "command": "docker",
        "args": [
          "run",
          "-i",
          "--rm",
          "-p",
          "127.0.0.1:8085:8085",
          "-e",
          "GITHUB_OAUTH_CALLBACK_PORT",
          "ghcr.io/github/github-mcp-server"
        ],
        "env": {
          "GITHUB_OAUTH_CALLBACK_PORT": "8085"
        }
      }
    }
  }
  ```

---

## Configuração Global vs. Por Workspace

O Antigravity CLI carrega servidores MCP de dois locais:

| Escopo | Arquivo | Quando usar |
| :--- | :--- | :--- |
| **Global** | `~/.gemini/config/mcp_config.json` | Disponível em todos os projetos da sua máquina (recomendado para o GitHub MCP). |
| **Workspace** | `<raiz-do-projeto>/.agents/mcp_config.json` | Específico de um repositório. **Nunca** coloque PATs fixos neste arquivo se ele for versionado no Git. |

---

## Ajustes Avançados no Antigravity CLI

### 1. Otimização de contexto (*Lazy* vs. *Eager* e filtros)

Por padrão, o Antigravity CLI usa **carregamento lazy** para ferramentas MCP: os schemas JSON são salvos em cache em `~/.gemini/antigravity-cli/mcp/github/` e lidos sob demanda, economizando tokens.

Se houver ferramentas que você usa em quase toda interação, você pode marcá-las como `eager` ou restringir a lista exposta com `enabledTools` / `disabledTools`:

```json
{
  "mcpServers": {
    "github": {
      "serverUrl": "https://api.githubcopilot.com/mcp/",
      "headers": {
        "Authorization": "Bearer ghp_seu_token_aqui"
      },
      "timeoutSeconds": 300,
      "disabledTools": ["delete_file"],
      "tools": {
        "get_file_contents": {
          "eager": true
        },
        "list_issues": {
          "eager": true
        }
      }
    }
  }
}
```

### 2. Permissões de execução

Por padrão, ferramentas MCP rodam em modo **Ask** (o CLI pede sua confirmação antes de executar). Nas regras de permissão do Antigravity, você pode referenciar:

- `mcp(github/<nome_da_ferramenta>)` — uma ferramenta específica do servidor `github`.
- `mcp(github/*)` — todas as ferramentas do servidor `github`.

---

## Gerenciamento e Verificação

### Comandos de terminal (`agy mcp`)

```bash
# Listar servidores configurados, transporte e status
agy mcp list

# Desabilitar temporariamente sem apagar a configuração
agy mcp disable github

# Reabilitar
agy mcp enable github

# Remover completamente
agy mcp remove github
```

### Painel interativo (`/mcp`)

Dentro do `agy`, digite `/mcp` para:
- Conferir o status (`✓` conectado, `initializing...`, `✗` erro ou `-` desabilitado).
- Inspecionar todas as ferramentas carregadas do servidor `github`.
- Executar **Restart**, **Disable/Enable**, **Authenticate** ou **Sign Out**.

### Prompts de teste

Com o servidor conectado (`✓`), experimente no `agy`:

```text
Liste meus 5 repositórios mais recentes no GitHub.
```

```text
Busque as issues abertas com a label "bug" no repositório owner/repo e faça um resumo.
```

```text
Analise os últimos Pull Requests abertos em owner/repo e aponte possíveis riscos.
```

---

## Boas Práticas de Segurança

- **Restrinja as permissões do arquivo de configuração** caso armazene um PAT nele:
  ```bash
  chmod 600 ~/.gemini/config/mcp_config.json
  ```
- **Use o princípio do menor privilégio**: prefira OAuth ou PATs *fine-grained* limitados apenas aos repositórios necessários, e ative o modo *read-only* (`X-MCP-Readonly: true` ou `GITHUB_READ_ONLY=1`) quando o agente só precisar consultar dados.
- **Nunca versione credenciais**: nunca inclua PATs (`Authorization: Bearer ...`) nem `oauth.clientSecret` em `.agents/mcp_config.json` dentro de um repositório Git. Para credenciais pessoais, use sempre o arquivo global `~/.gemini/config/mcp_config.json`.

---

## Solução de Problemas (Troubleshooting)

### 1. Erro ao baixar a imagem `ghcr.io/github/github-mcp-server` no Docker
A imagem é pública, mas se você tiver um token expirado salvo no Docker para o `ghcr.io`, o `docker pull` pode falhar com `unauthorized`. Resolva limpando a credencial antiga:
```bash
docker logout ghcr.io
docker pull ghcr.io/github/github-mcp-server
```

### 2. `agy mcp add` rejeita flags como `-i` ou `--rm`
O `agy mcp add` interpreta flags que vêm antes de `--` como suas próprias flags. Sempre coloque `--` antes do comando `docker`:
```bash
agy mcp add -e GITHUB_PERSONAL_ACCESS_TOKEN="$GITHUB_PAT" github -- docker run -i --rm -e GITHUB_PERSONAL_ACCESS_TOKEN ghcr.io/github/github-mcp-server
```

### 3. Erro `calling "initialize": sending "initialize": Unauthorized` no servidor remoto
Esse erro acontece quando `https://api.githubcopilot.com/mcp/` é configurado sem credenciais (`headers.Authorization` ou bloco `oauth`). No log `~/.gemini/antigravity-cli/cli.log`, o `agy` registra:
```text
OAuth setup failed for github: OAuth client ID required: server supports neither client ID metadata documents nor dynamic client registration
```
Como o OAuth do GitHub não suporta CIMD nem Dynamic Client Registration (DCR), o `agy` não consegue abrir o fluxo `[Auth Needed]` automaticamente.

**Como resolver:**
- **Com PAT (Opção 1A):** adicione o header `"Authorization": "Bearer SEU_GITHUB_PAT"` (via `agy mcp add -H ...` ou em `~/.gemini/config/mcp_config.json`) e confirme que o prefixo `Bearer ` está presente e o token não expirou.
- **Com OAuth manual (Opção 1B):** crie um OAuth App no GitHub com callback `https://antigravity.google/oauth-callback`, preencha `"oauth": { "clientId": "...", "clientSecret": "..." }` em `~/.gemini/config/mcp_config.json`, recarregue o `agy` e faça **Authenticate** em `/mcp`.
- Se você já estava autenticado via OAuth manual e o token parou de funcionar, abra `/mcp`, selecione `github`, pressione `Enter` e escolha **Sign Out** seguido de **Authenticate**.

### 4. Timeout ao iniciar o container pela primeira vez
Na primeira execução, o Docker precisa baixar a imagem `ghcr.io/github/github-mcp-server`. Faça o download antecipado com `docker pull ghcr.io/github/github-mcp-server` ou aumente `timeoutSeconds` no `mcp_config.json`.
