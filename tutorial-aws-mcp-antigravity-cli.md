# Tutorial: Configurando o AWS MCP Server no Antigravity CLI (`agy`)

Este guia mostra como configurar e utilizar os servidores **MCP oficiais da AWS** no **Antigravity CLI (`agy`)**, cobrindo as três principais abordagens disponíveis:

1. **AWS Knowledge MCP Server (Remoto e Gratuito — Sem Credenciais)** — conecta via *Streamable HTTP* diretamente ao endpoint público da AWS para consultar documentação, blogs e boas práticas do *Well-Architected Framework*, sem precisar de conta AWS nem instalar nada localmente.
2. **AWS MCP Server Gerenciado (Remoto com Credenciais via `mcp-proxy-for-aws`)** — conecta ao servidor MCP gerenciado pela AWS (`https://aws-mcp.us-east-1.api.aws/mcp`) assinando as requisições com **AWS SigV4** usando suas credenciais locais (`~/.aws` / AWS SSO).
3. **Servidores MCP Locais da AWS Labs (`awslabs/mcp` via `uvx`)** — servidores especializados open-source (Documentação, AWS API, Pricing, IaC, Diagramas, etc.) executados localmente via `stdio`.

---

## Comparativo Rápido

| Característica | Forma 1: AWS Knowledge (Remoto Público) | Forma 2: AWS MCP Gerenciado (Remoto + Proxy SigV4) | Forma 3: AWS Labs MCP (`awslabs/mcp` Local) |
| :--- | :--- | :--- | :--- |
| **Transporte MCP** | Streamable HTTP (`https://knowledge-mcp.global.api.aws`) | `stdio` local via `mcp-proxy-for-aws` → HTTPS (SigV4) | `stdio` local (`uvx awslabs.<servidor>@latest`) |
| **Exige conta/credenciais AWS?** | **Não** (100% gratuito e aberto) | **Sim** (AWS CLI / AWS SSO / IAM) | Depende do servidor (ex.: Docs não; API e Pricing sim) |
| **Dependências locais** | Nenhuma | `uv` (`uvx`) + Python 3.10+ + credenciais AWS | `uv` (`uvx`) + Python 3.10+ |
| **Interage com recursos reais da conta?** | Não (somente conhecimento/documentação) | **Sim** (respeitando suas permissões IAM) | Sim, nos servidores de API/serviços (ex.: `aws-api-mcp-server`) |
| **Quando escolher** | Setup instantâneo para tirar dúvidas de arquitetura e docs AWS | Experiência unificada e gerenciada pela AWS para operar recursos e consultar docs | Quando você quer servidores específicos e granulares (ex.: Pricing, IaC, Diagramas, API) |

---

## Pré-requisitos

- **Antigravity CLI (`agy`)** instalado e autenticado (`agy login`).
- *(Apenas para Formas 2 e 3)* **`uv` / `uvx`** instalado (gerenciador de pacotes Python da Astral) e **Python 3.10+**:
  ```bash
  # Linux / macOS
  curl -LsSf https://astral.sh/uv/install.sh | sh

  # Verifique a instalação (abra um novo terminal se necessário)
  uvx --version
  ```
- *(Apenas para servidores que acessam sua conta AWS)* **AWS CLI** configurada com credenciais válidas:
  ```bash
  # Usando AWS IAM Identity Center (SSO) — recomendado
  aws configure sso
  aws sso login --profile seu-perfil

  # Ou usando perfil tradicional (~/.aws/credentials)
  aws configure --profile seu-perfil

  # Valide se as credenciais estão ativas
  aws sts get-caller-identity --profile seu-perfil
  ```

---

## Forma 1: AWS Knowledge MCP Server (Remoto, Sem Credenciais)

É o caminho mais rápido para começar. O endpoint **`https://knowledge-mcp.global.api.aws`** é hospedado pela própria AWS, utiliza transporte **Streamable HTTP**, não exige conta AWS e não requer nenhuma dependência local.

Ele dá ao agente acesso em tempo real à documentação oficial da AWS, artigos do AWS Blog, recomendações do *Well-Architected Framework* e disponibilidade regional de serviços e APIs.

### Registrar o servidor no `agy`

#### Opção A — Pelo terminal (`agy mcp add`)

```bash
agy mcp add aws-knowledge https://knowledge-mcp.global.api.aws
```

> URLs iniciadas com `https://` são detectadas automaticamente pelo `agy` como transporte **Streamable HTTP** e salvas em `~/.gemini/config/mcp_config.json`.

#### Opção B — Editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "aws-knowledge": {
      "url": "https://knowledge-mcp.global.api.aws"
    }
  }
}
```

*(O `agy` aceita tanto `"url"` quanto a chave legada `"serverUrl"`.)*

---

## Forma 2: AWS MCP Server Gerenciado (Remoto com SigV4 via `mcp-proxy-for-aws`)

O **AWS MCP Server** gerenciado (`https://aws-mcp.us-east-1.api.aws/mcp`) centraliza acesso a documentação, *Standard Operating Procedures (SOPs)* e execução de chamadas de API na sua conta AWS.

Como o endpoint exige autenticação **AWS Signature Version 4 (SigV4)**, a AWS disponibiliza o bridge oficial **`mcp-proxy-for-aws`**, que roda localmente via `uvx`, assina as requisições com suas credenciais locais do `~/.aws` e as encaminha com segurança ao endpoint gerenciado.

### Passo 1: Pré-aquecer o `uvx` (opcional, mas recomendado)

Baixar o pacote antes evita *timeout* na primeira inicialização dentro do `agy`:

```bash
uvx mcp-proxy-for-aws@latest --help
```

### Passo 2: Registrar o servidor no `agy`

#### Opção A — Pelo terminal (`agy mcp add`)

> **Importante:** use sempre `--` antes de `uvx` para que flags como `--region`, `--profile` e `--metadata` sejam passadas ao proxy em vez de interpretadas pelo `agy`.

```bash
agy mcp add aws-mcp -- \
  uvx mcp-proxy-for-aws@latest \
  https://aws-mcp.us-east-1.api.aws/mcp \
  --region us-east-1 \
  --profile seu-perfil \
  --metadata AWS_REGION=us-east-1
```

#### Opção B — Editando `~/.gemini/config/mcp_config.json` diretamente

```json
{
  "mcpServers": {
    "aws-mcp": {
      "command": "uvx",
      "args": [
        "mcp-proxy-for-aws@latest",
        "https://aws-mcp.us-east-1.api.aws/mcp",
        "--region",
        "us-east-1",
        "--profile",
        "seu-perfil",
        "--metadata",
        "AWS_REGION=us-east-1"
      ],
      "timeoutSeconds": 120
    }
  }
}
```

### Principais flags do `mcp-proxy-for-aws`

| Flag | Descrição |
| :--- | :--- |
| `--region <região>` | Região AWS usada na assinatura SigV4 (ex.: `us-east-1`). Também pode vir da variável `AWS_REGION`. |
| `--profile <perfil>` | Perfil do `~/.aws/config` ou `~/.aws/credentials` usado para assinar as chamadas. Também aceita a variável `AWS_PROFILE`. |
| `--metadata AWS_REGION=<região>` | Define a região padrão das operações executadas pelo servidor na sua conta (ex.: `sa-east-1`, `us-east-1`). |

---

## Forma 3: Servidores MCP Locais da AWS Labs (`awslabs/mcp`)

O repositório open-source oficial **[awslabs/mcp](https://github.com/awslabs/mcp)** disponibiliza diversos servidores MCP especializados que rodam localmente via `uvx` (transporte `stdio`). Você pode habilitar apenas os servidores que fazem sentido para o seu fluxo de trabalho.

### Principais servidores oficiais da `awslabs`

| Servidor (`uvx`) | Exige credenciais AWS? | O que faz |
| :--- | :---: | :--- |
| `awslabs.aws-documentation-mcp-server@latest` | Não | Busca, lê e recomenda páginas da documentação oficial da AWS. |
| `awslabs.aws-api-mcp-server@latest` | **Sim** | Permite ao agente consultar e operar recursos reais na conta via AWS CLI/APIs. |
| `awslabs.aws-pricing-mcp-server@latest` | **Sim** | Consulta preços, compara instâncias/serviços e gera estimativas de custo AWS. |
| `awslabs.aws-iac-mcp-server@latest` | Opcional | Auxilia com Infrastructure as Code (CloudFormation, CDK, validação e boas práticas). |
| `awslabs.aws-diagram-mcp-server@latest` | Não | Gera diagramas de arquitetura AWS automaticamente a partir de código Python (`diagrams`). |

### Exemplo A — AWS Documentation MCP Server (sem credenciais)

#### Pelo terminal (`agy mcp add`)

```bash
agy mcp add -e FASTMCP_LOG_LEVEL=ERROR aws-docs -- \
  uvx awslabs.aws-documentation-mcp-server@latest
```

#### Ou no `~/.gemini/config/mcp_config.json`

```json
{
  "mcpServers": {
    "aws-docs": {
      "command": "uvx",
      "args": [
        "awslabs.aws-documentation-mcp-server@latest"
      ],
      "env": {
        "FASTMCP_LOG_LEVEL": "ERROR"
      }
    }
  }
}
```

### Exemplo B — AWS API + AWS Pricing MCP Servers (com perfil AWS)

#### Pelo terminal (`agy mcp add`)

```bash
# AWS API MCP Server
agy mcp add \
  -e AWS_PROFILE=seu-perfil \
  -e AWS_REGION=us-east-1 \
  -e FASTMCP_LOG_LEVEL=ERROR \
  aws-api -- \
  uvx awslabs.aws-api-mcp-server@latest

# AWS Pricing MCP Server
agy mcp add \
  -e AWS_PROFILE=seu-perfil \
  -e AWS_REGION=us-east-1 \
  -e FASTMCP_LOG_LEVEL=ERROR \
  aws-pricing -- \
  uvx awslabs.aws-pricing-mcp-server@latest
```

#### Ou no `~/.gemini/config/mcp_config.json`

```json
{
  "mcpServers": {
    "aws-api": {
      "command": "uvx",
      "args": [
        "awslabs.aws-api-mcp-server@latest"
      ],
      "env": {
        "AWS_PROFILE": "seu-perfil",
        "AWS_REGION": "us-east-1",
        "FASTMCP_LOG_LEVEL": "ERROR"
      },
      "timeoutSeconds": 120
    },
    "aws-pricing": {
      "command": "uvx",
      "args": [
        "awslabs.aws-pricing-mcp-server@latest"
      ],
      "env": {
        "AWS_PROFILE": "seu-perfil",
        "AWS_REGION": "us-east-1",
        "FASTMCP_LOG_LEVEL": "ERROR"
      },
      "timeoutSeconds": 120
    }
  }
}
```

> **Dica:** você pode combinar servidores de diferentes formas no mesmo `mcp_config.json` — por exemplo, usar `aws-knowledge` (Forma 1) para documentação junto com `aws-api` (Forma 3) ou `aws-mcp` (Forma 2) para consultar recursos da sua conta.

---

## Configuração Global vs. Por Workspace

O Antigravity CLI carrega servidores MCP de dois locais:

| Escopo | Arquivo | Quando usar |
| :--- | :--- | :--- |
| **Global** | `~/.gemini/config/mcp_config.json` | Disponível em todos os projetos da sua máquina (recomendado para `aws-knowledge` e para seus perfis pessoais da AWS). |
| **Workspace** | `<raiz-do-projeto>/.agents/mcp_config.json` | Específico de um repositório. Seguro para versionar no Git **apenas** se não contiver segredos nem chaves estáticas (referencie somente nomes de `AWS_PROFILE` genéricos ou servidores sem credenciais como `aws-knowledge`). |

---

## Boas Práticas de Segurança (IAM e Permissões no `agy`)

### 1. Nunca salve chaves estáticas no `mcp_config.json`
Prefira sempre credenciais temporárias via **AWS SSO (`aws sso login`)** ou perfis configurados em `~/.aws/config`, passando apenas `AWS_PROFILE` no `mcp_config.json`. Proteja o arquivo de configuração local:

```bash
chmod 600 ~/.gemini/config/mcp_config.json
```

### 2. Princípio do menor privilégio (perfil Read-Only)
Ao conectar um agente de IA à sua conta AWS (Forma 2 ou `aws-api-mcp-server`), utilize um perfil/role IAM com permissões **somente leitura** (ex.: `ReadOnlyAccess` ou uma policy restrita aos serviços que você está investigando) sempre que não precisar que o agente crie ou altere recursos.

### 3. Restringir ações de escrita via Condition Keys do AWS MCP (Forma 2)
O AWS MCP Server gerenciado injeta *condition keys* globais nas chamadas encaminhadas aos serviços AWS:
- `aws:ViaAWSMCPService` (Booleano — `true` para qualquer requisição originada do AWS MCP Server)
- `aws:CalledViaAWSMCP` (String — service principal do servidor MCP gerenciado)

Você pode usar essas chaves em uma **IAM Policy** ou **SCP** para manter suas permissões normais no console/CLI, mas bloquear ações destrutivas quando vierem do agente via MCP:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyDestructiveActionsViaAWSMCP",
      "Effect": "Deny",
      "Action": [
        "ec2:Terminate*",
        "ec2:Delete*",
        "s3:Delete*",
        "rds:Delete*",
        "iam:Create*",
        "iam:Delete*",
        "iam:Put*"
      ],
      "Resource": "*",
      "Condition": {
        "Bool": {
          "aws:ViaAWSMCPService": "true"
        }
      }
    }
  ]
}
```

### 4. Permissões e otimização de contexto no `agy`
- Por padrão, o `agy` pede confirmação (**Ask**) antes de executar qualquer ferramenta MCP. Nas regras de permissão do Antigravity, você pode referenciar `mcp(aws-knowledge/*)` ou uma ferramenta específica como `mcp(aws-api/call_aws)`.
- As ferramentas MCP são carregadas sob demanda (*lazy*), economizando tokens de contexto. Se precisar de maior tempo na primeira execução via `uvx`, mantenha `"timeoutSeconds": 120` no bloco do servidor.

---

## Gerenciamento e Verificação

### Comandos de terminal (`agy mcp`)

```bash
# Listar servidores configurados, transporte e status
agy mcp list

# Desabilitar temporariamente sem apagar a configuração
agy mcp disable aws-mcp

# Reabilitar
agy mcp enable aws-mcp

# Remover completamente
agy mcp remove aws-mcp
```

### Painel interativo (`/mcp`)

Após salvar a configuração, **reinicie o `agy`** (ou recarregue o servidor pelo painel) e digite `/mcp`:

- O servidor configurado (ex.: **`aws-knowledge`**, **`aws-mcp`** ou **`aws-api`**) deve aparecer com **`✓`** (conectado) e o número de ferramentas descobertas.
- Use as setas `↑` / `↓` e `Enter` para inspecionar as ferramentas, reiniciar (**Restart**) ou desabilitar (**Disable/Enable**).

### Prompts de teste no `agy`

**Para `aws-knowledge` ou `aws-docs` (sem credenciais):**
```text
Consulte a documentação oficial da AWS e compare as classes de armazenamento do Amazon S3 (Standard, Intelligent-Tiering e Glacier Instant Retrieval).
```

```text
Verifique se o Amazon Bedrock está disponível na região sa-east-1 segundo a documentação oficial da AWS.
```

**Para `aws-mcp` ou `aws-api` (com credenciais AWS):**
```text
Liste os buckets S3 existentes na minha conta AWS usando o perfil configurado.
```

```text
Verifique quais instâncias EC2 estão em execução na região us-east-1 e mostre seus IDs, tipos e estados.
```

**Para `aws-pricing`:**
```text
Estime o custo mensal de rodar 2 instâncias EC2 t3.medium On-Demand em us-east-1 com 100 GB de EBS gp3 cada.
```

---

## Solução de Problemas (Troubleshooting)

### 1. `spawn uvx ENOENT` ou `uvx: command not found`
Quando o `agy` inicia um servidor `stdio`, o ambiente pode não carregar o `~/.bashrc` / `~/.zshrc` onde `~/.local/bin` foi adicionado ao `PATH`.

**Como resolver:** descubra o caminho absoluto do `uvx` com `which uvx` (geralmente `/home/seu-usuario/.local/bin/uvx`) e use esse caminho completo no campo `"command"` do `~/.gemini/config/mcp_config.json`:

```json
"command": "/home/seu-usuario/.local/bin/uvx"
```

### 2. `agy mcp add` rejeita flags como `--region`, `--profile` ou `--metadata`
O `agy mcp add` tenta interpretar qualquer flag que apareça antes de `--`. Coloque sempre `--` imediatamente antes de `uvx`:

```bash
agy mcp add aws-mcp -- uvx mcp-proxy-for-aws@latest https://aws-mcp.us-east-1.api.aws/mcp --region us-east-1 --profile seu-perfil
```

### 3. Erro `ExpiredToken`, `Unauthorized` ou `Unable to locate credentials`
Com AWS SSO, as sessões expiram periodicamente.

**Como resolver:**
1. Renove o login no terminal:
   ```bash
   aws sso login --profile seu-perfil
   ```
2. Confirme com `aws sts get-caller-identity --profile seu-perfil`.
3. No `agy`, abra `/mcp`, selecione o servidor AWS e escolha **Restart**.

### 4. Timeout ao iniciar o servidor `uvx` pela primeira vez
Na primeira execução, o `uvx` precisa baixar o pacote e suas dependências Python, o que pode ultrapassar o tempo padrão de inicialização do MCP.

**Como resolver:**
- Pré-baixe o pacote manualmente no terminal (ex.: `uvx awslabs.aws-api-mcp-server@latest --help` ou `uvx mcp-proxy-for-aws@latest --help`), **e/ou**
- Adicione `"timeoutSeconds": 120` na entrada do servidor em `~/.gemini/config/mcp_config.json`.

### 5. Erros de JSON-RPC / saída corrompida no `stdio`
Logs verbosos de frameworks Python podem interferir na comunicação `stdio` do MCP. Garanta que `"FASTMCP_LOG_LEVEL": "ERROR"` esteja definido no bloco `"env"` dos servidores `awslabs`.

### 6. Erro de certificado TLS em rede corporativa (ex.: Zscaler)
Em redes com inspeção TLS, informe o bundle de certificados da CA corporativa no bloco `"env"` do servidor:

```json
"env": {
  "AWS_PROFILE": "seu-perfil",
  "FASTMCP_LOG_LEVEL": "ERROR",
  "SSL_CERT_FILE": "/caminho/para/corporate-ca.pem",
  "REQUESTS_CA_BUNDLE": "/caminho/para/corporate-ca.pem",
  "AWS_CA_BUNDLE": "/caminho/para/corporate-ca.pem"
}
```
