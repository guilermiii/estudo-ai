# Tutorial: Configurando o Terraform MCP Server no Antigravity CLI (`agy`) sem Credenciais

Este guia mostra como instalar, configurar e utilizar o **[Terraform MCP Server](https://github.com/hashicorp/terraform-mcp-server)** oficial da HashiCorp no **Antigravity CLI (`agy`)** **sem nenhuma credencial ou conta paga** (sem `TFE_TOKEN` e sem HCP Terraform / Terraform Enterprise).

Sem credenciais, o servidor se conecta automaticamente às APIs públicas do **[Terraform Registry](https://registry.terraform.io/)**, permitindo ao agente consultar documentação atualizada de *providers*, módulos públicos, versões mais recentes e políticas (*Sentinel/OPA*).

---

## O que funciona sem credenciais?

O Terraform MCP Server divide suas ferramentas em *toolsets* (`registry`, `registry-private`, `terraform` e `search`). Sem `TFE_TOKEN`, apenas o *toolset* público **`registry`** é utilizado — e ele é **100% gratuito e aberto**:

| Ferramenta (`--toolsets=registry`) | O que faz |
| :--- | :--- |
| `search_provider_docs` | Busca páginas de documentação de recursos, *data sources*, funções e guias de um *provider* (ex.: AWS, GCP, Azure). |
| `get_provider_details` | Retorna a documentação detalhada e atualizada de um recurso/serviço de um *provider*. |
| `get_latest_provider_version` | Consulta a versão mais recente publicada de um *provider* no Terraform Registry. |
| `get_provider_capabilities` | Lista as capacidades suportadas por um *provider* (tipos de recursos, *data sources*, *ephemeral resources*, etc.). |
| `search_modules` | Pesquisa módulos públicos no Terraform Registry. |
| `get_module_details` | Retorna documentação, *inputs*, *outputs* e exemplos de uso de um módulo público. |
| `get_latest_module_version` | Consulta a versão mais recente de um módulo público. |
| `search_policies` | Pesquisa políticas públicas no Terraform Registry. |
| `get_policy_details` | Retorna os detalhes de uma política específica do Registry. |

> **Ferramentas que exigem conta HCP Terraform / Terraform Enterprise (desabilitadas sem token):** os *toolsets* `terraform` (workspaces, runs, planos, variáveis, stacks, state), `registry-private` e as execuções do `search` exigem `TFE_TOKEN`. Quando não há token configurado, o servidor ignora essas ferramentas automaticamente — e passar `--toolsets=registry` garante que apenas as 9 ferramentas públicas sejam registradas.

---

## Comparativo Rápido das Formas de Instalação

Todas as opções abaixo rodam localmente via transporte **`stdio`**, sem precisar de `TFE_TOKEN`:

| Característica | Forma 1: Docker (Imagem Oficial) | Forma 2: Docker (Build Local do Repo) | Forma 3: Binário Nativo (Sem Docker) |
| :--- | :--- | :--- | :--- |
| **Comando** | `docker run -i --rm hashicorp/terraform-mcp-server:latest --toolsets=registry` | `docker run -i --rm terraform-mcp-server:dev --toolsets=registry` | `terraform-mcp-server stdio --toolsets=registry` |
| **Dependências locais** | Docker | Docker + repositório clonado | Go (para compilar) ou download do binário |
| **Velocidade de setup** | Mais rápido (apenas `docker pull`) | Rápido (`make docker-build`) | Muito leve e instantâneo no startup |
| **Quando escolher** | Uso geral sem clonar o código-fonte | Quando você já clonou o repositório local ou quer customizar `instructions.md` | Ambientes sem Docker ou atrás de proxy corporativo com CA local |

---

## Pré-requisitos

- **Antigravity CLI (`agy`)** instalado e autenticado (`agy login`).
- *(Para Formas 1 e 2)* **Docker** instalado e com o daemon ativo (`docker info`).
- *(Para Forma 3 via código-fonte)* **Go** instalado (`go version`).

---

## Forma 1: Docker com a Imagem Oficial (Mais Rápida)

### Passo 1: Baixar a imagem oficial antecipadamente

Fazer o `pull` antes evita *timeout* na primeira conexão do `agy`:

```bash
docker pull hashicorp/terraform-mcp-server:latest
```

> **Atenção sobre a tag `:1.5.0`:** o `README.md` na branch `main` do repositório pode mencionar `hashicorp/terraform-mcp-server:1.5.0` antes de a release ser publicada no Docker Hub. Se essa tag não existir, use `:latest` (ou uma versão já lançada, como `:1.4.1`).

### Passo 2: Registrar o servidor no `agy`

#### Opção A — Pelo terminal (`agy mcp add`)

> **Importante:** use `--` antes de `docker` para que as flags `-i`, `--rm` e `--toolsets=registry` sejam repassadas ao container em vez de interpretadas pelo `agy`.

```bash
agy mcp add terraform -- \
  docker run -i --rm hashicorp/terraform-mcp-server:latest --toolsets=registry
```

#### Opção B — Editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "terraform": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "hashicorp/terraform-mcp-server:latest",
        "--toolsets=registry"
      ]
    }
  }
}
```

---

## Forma 2: Docker com Build Local a partir do Repositório

Ideal se você já clonou o repositório `terraform-mcp-server` localmente (como na pasta `terraform-mcp-server/` ao lado deste tutorial) ou deseja testar alterações locais.

### Passo 1: Clonar e compilar a imagem Docker local

```bash
git clone https://github.com/hashicorp/terraform-mcp-server.git
cd terraform-mcp-server
make docker-build
```

Isso gera a imagem local **`terraform-mcp-server:dev`**. Confira com:

```bash
docker images | grep terraform-mcp-server
```

### Passo 2: Registrar no Antigravity CLI

#### Opção A — Pelo terminal (`agy mcp add`)

```bash
agy mcp add terraform -- \
  docker run -i --rm terraform-mcp-server:dev --toolsets=registry
```

#### Opção B — Editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "terraform": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "terraform-mcp-server:dev",
        "--toolsets=registry"
      ]
    }
  }
}
```

---

## Forma 3: Binário Nativo (Sem Docker)

Se você preferir não usar Docker (ou estiver em uma rede corporativa com inspeção TLS onde o binário nativo aproveita os certificados do sistema operacional), há duas maneiras de obter o binário:

### Passo 1: Obter o binário

**Via `go install` (requer Go instalado):**

```bash
go install github.com/hashicorp/terraform-mcp-server/cmd/terraform-mcp-server@latest
```

Ou compilando a partir do repositório local:

```bash
cd terraform-mcp-server
make build
# O binário será gerado em ./bin/terraform-mcp-server
# Opcional: copie para um diretório no seu PATH
cp ./bin/terraform-mcp-server ~/.local/bin/terraform-mcp-server
```

**Ou baixando o binário pré-compilado (sem precisar de Go):**

Os binários oficiais para Linux, macOS e Windows estão disponíveis em [releases.hashicorp.com/terraform-mcp-server](https://releases.hashicorp.com/terraform-mcp-server/). Baixe o `.zip` da sua plataforma, extraia e mova o executável para `~/.local/bin/terraform-mcp-server` (ou outro diretório no `PATH`).

### Passo 2: Registrar no Antigravity CLI

#### Opção A — Pelo terminal (`agy mcp add`)

```bash
agy mcp add terraform -- \
  terraform-mcp-server stdio --toolsets=registry
```

*(Se o binário não estiver no `PATH`, informe o caminho absoluto, como `/home/seu-usuario/.local/bin/terraform-mcp-server`.)*

#### Opção B — Editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "terraform": {
      "command": "/home/seu-usuario/.local/bin/terraform-mcp-server",
      "args": [
        "stdio",
        "--toolsets=registry"
      ]
    }
  }
}
```

---

## Configuração Global vs. Por Workspace

O Antigravity CLI carrega servidores MCP de dois locais:

| Escopo | Arquivo | Quando usar |
| :--- | :--- | :--- |
| **Global** | `~/.gemini/config/mcp_config.json` | Disponível em todos os projetos da sua máquina (recomendado para o Terraform Registry). |
| **Workspace** | `<raiz-do-projeto>/.agents/mcp_config.json` | Específico de um repositório de infraestrutura. Como não há credenciais nessa configuração, é seguro versionar esse arquivo no Git. |

---

## Ajustes Avançados no Antigravity CLI

### 1. Filtrar ferramentas específicas

Além de `--toolsets=registry`, você pode escolher apenas ferramentas pontuais com `--tools` (as duas flags não podem ser usadas juntas):

```bash
agy mcp add terraform -- \
  docker run -i --rm terraform-mcp-server:dev \
  --tools=search_provider_docs,get_provider_details,get_latest_provider_version
```

### 2. Otimização de contexto (*Lazy* vs. *Eager*) e *timeout*

Por padrão, o Antigravity CLI carrega as ferramentas MCP sob demanda (*lazy*), salvando os schemas em `~/.gemini/antigravity-cli/mcp/terraform/`. Você pode ajustar o `timeoutSeconds` ou marcar ferramentas frequentes como `eager`:

```json
{
  "mcpServers": {
    "terraform": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "terraform-mcp-server:dev",
        "--toolsets=registry"
      ],
      "timeoutSeconds": 120,
      "tools": {
        "search_provider_docs": {
          "eager": true
        },
        "get_provider_details": {
          "eager": true
        }
      }
    }
  }
}
```

### 3. Permissões de execução

Por padrão, ferramentas MCP pedem confirmação (**Ask**) antes de rodar. Nas regras de permissão do Antigravity, você pode referenciar:

- `mcp(terraform/get_latest_provider_version)` — uma ferramenta específica.
- `mcp(terraform/*)` — todas as ferramentas do servidor `terraform`.

---

## Gerenciamento e Verificação

### Comandos de terminal (`agy mcp`)

```bash
# Listar servidores configurados, transporte e status
agy mcp list

# Desabilitar temporariamente sem apagar a configuração
agy mcp disable terraform

# Reabilitar
agy mcp enable terraform

# Remover completamente
agy mcp remove terraform
```

### Painel interativo (`/mcp`)

Após configurar, **reinicie o `agy`** (ou recarregue o servidor pelo painel) e digite `/mcp`:

- O servidor **`terraform`** deve aparecer com **`✓`** (conectado) e **9 ferramentas** disponíveis.
- Use as setas `↑` / `↓` e `Enter` para inspecionar as ferramentas, reiniciar (**Restart**) ou desabilitar (**Disable/Enable**).

### Teste rápido fora do `agy` (validação via `stdio`)

Se quiser confirmar pelo terminal que o servidor está respondendo ao Terraform Registry sem credenciais:

```bash
(
  printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"test","version":"1.0"}}}\n'
  printf '{"jsonrpc":"2.0","method":"notifications/initialized"}\n'
  printf '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"get_latest_provider_version","arguments":{"namespace":"hashicorp","name":"aws"}}}\n'
  sleep 3
) | docker run -i --rm terraform-mcp-server:dev --toolsets=registry 2>/dev/null
```

A resposta do `id: 2` deve retornar a versão mais recente do provider `hashicorp/aws`.

### Prompts de teste no `agy`

Com o servidor conectado (`✓`), experimente:

```text
Qual é a versão mais recente do provider hashicorp/aws no Terraform Registry?
```

```text
Busque na documentação do Terraform Registry os argumentos obrigatórios do recurso aws_s3_bucket e gere um exemplo atualizado.
```

```text
Pesquise módulos públicos confiáveis para criar uma VPC na AWS e liste os principais inputs do módulo oficial.
```

---

## Solução de Problemas (Troubleshooting)

### 1. Erro ao puxar `hashicorp/terraform-mcp-server:1.5.0` no Docker
Se o Docker retornar erro de manifesto não encontrado (*manifest unknown*) para a tag `1.5.0`, significa que essa versão ainda está em desenvolvimento na branch `main` e não foi publicada no Docker Hub.

**Como resolver:**
- Use a tag oficial `hashicorp/terraform-mcp-server:latest` (Forma 1), **ou**
- Compile a imagem localmente com `make docker-build` e use `terraform-mcp-server:dev` (Forma 2).

### 2. `agy mcp add` rejeita flags como `-i`, `--rm` ou `--toolsets`
O `agy mcp add` tenta interpretar qualquer flag que apareça antes de `--`. Coloque sempre `--` antes do comando `docker` ou `terraform-mcp-server`:

```bash
agy mcp add terraform -- docker run -i --rm terraform-mcp-server:dev --toolsets=registry
```

### 3. Avisos `No Terraform token provided, TFE client will not be available` nos logs
Esse comportamento é **esperado** quando você usa o servidor sem credenciais do HCP Terraform / Terraform Enterprise. O servidor continua funcionando normalmente para todas as consultas ao Terraform Registry público. Passar `--toolsets=registry` evita registrar ferramentas que dependem de token.

### 4. Timeout ao iniciar o container pela primeira vez
Se você usar a imagem oficial (`hashicorp/terraform-mcp-server:latest`) sem tê-la baixado antes, o `docker pull` em segundo plano pode exceder o tempo limite de inicialização do MCP. Execute `docker pull hashicorp/terraform-mcp-server:latest` manualmente antes de abrir o `agy`.

### 5. Erro de certificado TLS em rede corporativa (`x509: certificate signed by unknown authority`)
Em ambientes com proxy corporativo (ex.: Zscaler), monte o certificado da CA corporativa no container:

```json
{
  "mcpServers": {
    "terraform": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "-v", "/caminho/para/corporate-ca.pem:/etc/ssl/certs/corporate-ca.pem",
        "-e", "SSL_CERT_FILE=/etc/ssl/certs/corporate-ca.pem",
        "terraform-mcp-server:dev",
        "--toolsets=registry"
      ]
    }
  }
}
```

Ou utilize a **Forma 3 (Binário Nativo)**, que usa diretamente os certificados do sistema operacional.
