# Boas Práticas de Permissões IAM para Utilização do `aws-mcp`

Este documento reúne recomendações práticas de segurança e governança em **AWS IAM** para o uso seguro do **AWS MCP Server (`aws-mcp`)** e demais servidores MCP integrados à AWS com agentes de IA.

> **Por que isso importa?**
> Agentes de IA operam de forma dinâmica e em velocidade de máquina. Quando conectados a uma conta AWS via MCP, uma instrução ambígua, alucinação ou tentativa de *prompt injection* pode desencadear ações amplas em segundos. Aplicar controles específicos de IAM reduz o raio de impacto (*blast radius*) sem inviabilizar a produtividade.

---

## 1. Como funciona o modelo de autorização do AWS MCP Server

O **AWS MCP Server** gerenciado adota um modelo de autorização simplificado, semelhante ao AWS CLI e aos AWS SDKs:

1. O cliente MCP (ex.: via `mcp-proxy-for-aws` ou OAuth 2.1) autentica a requisição com suas credenciais AWS (**SigV4** ou token OAuth do AWS Sign-in).
2. O AWS MCP Server valida a autenticação e **injeta automaticamente chaves de contexto globais de MCP** (`aws:ViaAWSMCPService` e `aws:CalledViaAWSMCP`).
3. A requisição é encaminhada ao serviço AWS de destino (S3, EC2, EKS, RDS, etc.).
4. O serviço de destino avalia a autorização usando suas **políticas IAM existentes**, *Permission Boundaries*, *Session Policies* e **SCPs** (Service Control Policies).

```mermaid
sequenceDiagram
    participant Agente as Agente de IA / Cliente MCP
    participant Proxy as mcp-proxy-for-aws (SigV4)
    participant MCP as AWS MCP Server
    participant AWS as Serviço AWS de Destino (S3, EC2, IAM...)

    Agente->>Proxy: Invoca ferramenta MCP
    Proxy->>MCP: Requisição assinada com credenciais temporárias (SigV4)
    MCP->>MCP: Injeta aws:ViaAWSMCPService e aws:CalledViaAWSMCP
    MCP->>AWS: Encaminha chamada de API com contexto MCP
    AWS->>AWS: Avalia IAM Policies + Boundaries + SCPs
    AWS-->>Agente: Resposta autorizada (ou AccessDenied)
```

> **Atenção — Ações IAM específicas de preview foram descontinuadas:**
> Durante o período de *preview*, o AWS MCP Server exigia as ações `aws-mcp:InvokeMcp`, `aws-mcp:CallReadOnlyTool` e `aws-mcp:CallReadWriteTool`. **Essas ações não são mais necessárias e não têm efeito no AWS MCP Server.**
> - Se você tiver essas ações em políticas antigas de `Allow`, remova-as para manter as políticas limpas.
> - **Crítico:** se você utilizava essas ações em declarações `Deny` para bloquear o uso do `aws-mcp`, **esse bloqueio não funciona mais** — migre imediatamente para as chaves de condição `aws:ViaAWSMCPService` ou `aws:CalledViaAWSMCP`.
> - *(Nota: servidores MCP especializados, como o Amazon EKS MCP Server, ainda podem definir ações próprias, como `eks-mcp:InvokeMcp`, `eks-mcp:CallReadOnlyTool` e `eks-mcp:CallPrivilegedTool`. Verifique sempre a referência de cada servidor.)*

---

## 2. Diferenciando ações humanas de ações via IA (Condition Context Keys)

A AWS disponibiliza duas **chaves de contexto globais** injetadas automaticamente em todas as chamadas que passam por servidores MCP gerenciados pela AWS:

| Chave de Contexto | Tipo | Descrição | Exemplos de Uso |
| :--- | :--- | :--- | :--- |
| `aws:ViaAWSMCPService` | Boolean | Definida como `true` para **qualquer** requisição originada de um servidor MCP gerenciado pela AWS. | Bloquear ações destrutivas ou desabilitar MCP completamente em contas sensíveis. |
| `aws:CalledViaAWSMCP` | String (valor único) | Contém o *service principal* do servidor MCP específico (ex.: `aws-mcp.amazonaws.com`, `eks-mcp.amazonaws.com`, `ecs-mcp.amazonaws.com`). | Permitir operações de EKS apenas pelo `eks-mcp`, ou aplicar regras exclusivas ao `aws-mcp`. |

**Vantagem principal:** quando um engenheiro executa um comando diretamente pelo Console ou AWS CLI, `aws:ViaAWSMCPService` **não** está presente no contexto da requisição. Assim, uma regra `Deny` condicionada a `aws:ViaAWSMCPService = true` restringe apenas o agente de IA, sem bloquear a operação humana direta.

---

## 3. Boas Práticas Fundamentais de IAM

### 3.1. Princípio do Menor Privilégio (*Least Privilege*)
- **Comece sempre com *Read-Only*:** para a maioria dos fluxos (diagnóstico, inventário, arquitetura, análise de logs e custos), crie uma role dedicada somente leitura em vez de usar sua role administrativa do dia a dia.
- **Evite `AdministratorAccess` e wildcards amplos (`*`):** nunca conecte um agente a uma sessão com permissão irrestrita de escrita ou `iam:*`.
- **Escopo por recurso, região e tags (ABAC):** restrinja ações a ARNs específicos, regiões permitidas (`aws:RequestedRegion`) e recursos marcados com tags de ambiente (ex.: `aws:ResourceTag/Environment = dev`).
- **Bloqueie escalonamento de privilégios:** negue explicitamente ações de `iam:*`, `organizations:*`, `sts:AssumeRole` não autorizado e alterações de políticas de segurança (KMS, CloudTrail, GuardDuty, S3 Public Access Block) via MCP.

### 3.2. Use Credenciais Temporárias e Federação
- **Nunca use chaves estáticas de usuário IAM (`Access Key` / `Secret Key`):** evite credenciais de longa duração em `~/.aws/credentials` ou variáveis de ambiente.
- **Prefira AWS IAM Identity Center (SSO):** configure perfis SSO dedicados para uso com MCP (ex.: `--profile mcp-dev-readonly`) com tempo de sessão curto (ex.: 1 hora).
- **Use `sts:AssumeRole` Just-in-Time (JIT):** para cenários avançados ou automações, configure o fluxo para assumir uma role restrita sob demanda, utilizando `Session Policies` para limitar ainda mais o escopo de cada sessão.

### 3.3. Separação de Ambientes e Contas (AWS Organizations)
- **Isole contas por ambiente:** permita experimentação com leitura/escrita controlada em contas de *sandbox* ou desenvolvimento, mas imponha **somente leitura** ou **bloqueio total** via SCP nas OUs de *staging* e produção.
- **Separe perfis locais no `agy`:** mantenha no `~/.aws/config` um perfil específico para o `aws-mcp` diferente do seu perfil administrativo padrão, evitando que o agente herde privilégios elevados por acidente.

### 3.4. Permission Boundaries e Guardrails
- **Permission Boundaries:** anexe um *Permission Boundary* às roles usadas por agentes para definir o teto máximo de permissões efetivas, mesmo que alguém adicione novas políticas à role posteriormente.
- **Service Control Policies (SCPs):** aplique *guardrails* organizacionais para impedir ações irreversíveis (exclusão de bancos, buckets, chaves KMS, logs de auditoria) sempre que `aws:ViaAWSMCPService` for `true`.

### 3.5. Governança de OAuth 2.1 (AWS Sign-in)
Se você conectar clientes MCP ao AWS MCP Server usando **OAuth 2.1 via AWS Sign-in**:
- Utilize a política gerenciada **`AWSMCPSignInOAuthAccessPolicy`**, que concede apenas `signin:AuthorizeOAuth2Access` e `signin:CreateOAuth2Token` restritos ao recurso `arn:aws:signin:*:*:service-principal/aws-mcp.amazonaws.com`.
- Restrinja os clientes e fluxos permitidos usando as chaves de condição do namespace `signin:`:
  - `signin:OAuthClientId` — permite apenas clientes OAuth aprovados.
  - `signin:OAuthRedirectUri` — restringe redirecionamentos a URIs confiáveis (ex.: `http://127.0.0.1:*` ou domínios corporativos).
  - `signin:OAuthGrantType` — controla os fluxos permitidos (`authorization_code`, `refresh_token`, `client_credentials`).
  - `signin:OAuthClientAuthentication` — exige método específico de autenticação do cliente.

### 3.6. Auditoria, Monitoramento e Perímetro de Rede
- **AWS CloudTrail:** garanta que o CloudTrail esteja ativo em todas as regiões (incluindo eventos de dados para S3/Lambda quando aplicável). Monitore eventos contendo contexto MCP e `aws:SignInSessionArn` para auditar o padrão de uso dos agentes.
- **Alertas de segurança:** crie alarmes (CloudWatch / EventBridge / Security Hub) para picos de erros `AccessDenied` originados por sessões MCP — isso pode indicar tentativa de exploração ou *prompt injection*.
- **IAM Access Analyzer:** execute revisões periódicas para detectar permissões excessivas ou não utilizadas nas roles dedicadas ao MCP.
- **VPC Endpoints:** em ambientes corporativos que rodam agentes dentro da AWS, roteie o tráfego por Interface VPC Endpoints e controle acesso por perímetro de rede (`aws:SourceVpce`).

---

## 4. Exemplos Práticos de Políticas IAM e SCP

### Exemplo 1 — Bloquear ações destrutivas quando chamadas via qualquer AWS MCP Server

Permite que a identidade continue operando normalmente no dia a dia, mas impede exclusões críticas quando a ação parte de um agente via MCP:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyDestructiveActionsViaMCP",
      "Effect": "Deny",
      "Action": [
        "s3:DeleteBucket",
        "s3:DeleteObject",
        "s3:DeleteObjectVersion",
        "rds:DeleteDBInstance",
        "rds:DeleteDBCluster",
        "ec2:TerminateInstances",
        "ec2:DeleteVpc",
        "dynamodb:DeleteTable",
        "kms:ScheduleKeyDeletion",
        "cloudtrail:DeleteTrail",
        "cloudtrail:StopLogging"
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

### Exemplo 2 — Bloquear escalonamento de privilégios (IAM) via MCP

Impede que um agente de IA crie usuários, altere políticas ou manipule roles através do MCP:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyIAMMutationsViaMCP",
      "Effect": "Deny",
      "Action": [
        "iam:Create*",
        "iam:Delete*",
        "iam:Put*",
        "iam:Attach*",
        "iam:Detach*",
        "iam:Update*",
        "iam:Add*",
        "iam:Remove*"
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

### Exemplo 3 — SCP para desabilitar totalmente servidores MCP em OUs de Produção

Ideal para contas críticas de produção onde nenhuma ação via agente de IA deve ser permitida:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyAllActionsViaAWSMCPInProd",
      "Effect": "Deny",
      "Action": "*",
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

### Exemplo 4 — Restringir operações a um servidor MCP específico (`aws:CalledViaAWSMCP`)

Bloqueia ações originadas especificamente do `aws-mcp` genérico, permitindo apenas servidores especializados (como `eks-mcp.amazonaws.com`) ou chamadas diretas:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyEKSMutationsViaGenericAWSMCP",
      "Effect": "Deny",
      "Action": [
        "eks:Create*",
        "eks:Delete*",
        "eks:Update*"
      ],
      "Resource": "*",
      "Condition": {
        "StringEquals": {
          "aws:CalledViaAWSMCP": "aws-mcp.amazonaws.com"
        }
      }
    }
  ]
}
```

### Exemplo 5 — Restringir uso via MCP por região e por tag de ambiente (ABAC)

Garante que o agente só consiga modificar recursos em regiões aprovadas e marcados como `Environment=dev`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyUnapprovedRegionsViaMCP",
      "Effect": "Deny",
      "NotAction": [
        "sts:*",
        "iam:Get*",
        "iam:List*",
        "support:*"
      ],
      "Resource": "*",
      "Condition": {
        "Bool": {
          "aws:ViaAWSMCPService": "true"
        },
        "StringNotEquals": {
          "aws:RequestedRegion": [
            "us-east-1",
            "sa-east-1"
          ]
        }
      }
    },
    {
      "Sid": "AllowEC2ManageOnlyDevTaggedResourcesViaMCP",
      "Effect": "Allow",
      "Action": [
        "ec2:StartInstances",
        "ec2:StopInstances",
        "ec2:RebootInstances"
      ],
      "Resource": "arn:aws:ec2:*:*:instance/*",
      "Condition": {
        "Bool": {
          "aws:ViaAWSMCPService": "true"
        },
        "StringEquals": {
          "aws:ResourceTag/Environment": "dev"
        }
      }
    }
  ]
}
```

### Exemplo 6 — Política de acesso OAuth 2.1 restrita para AWS MCP Server

Baseada na política gerenciada `AWSMCPSignInOAuthAccessPolicy`, acrescida de restrição de `RedirectUri`:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowOAuthAuthorizeLocalhostOnly",
      "Effect": "Allow",
      "Action": "signin:AuthorizeOAuth2Access",
      "Resource": "arn:aws:signin:*:*:service-principal/aws-mcp.amazonaws.com",
      "Condition": {
        "StringLike": {
          "signin:OAuthRedirectUri": [
            "http://127.0.0.1:*",
            "http://localhost:*"
          ]
        }
      }
    },
    {
      "Sid": "AllowOAuthTokenForAWSMCP",
      "Effect": "Allow",
      "Action": "signin:CreateOAuth2Token",
      "Resource": "arn:aws:signin:*:*:service-principal/aws-mcp.amazonaws.com",
      "Condition": {
        "StringEquals": {
          "signin:OAuthGrantType": [
            "authorization_code",
            "refresh_token"
          ]
        }
      }
    }
  ]
}
```

---

## 5. Cuidado Especial: Servidores MCP Locais (`awslabs/mcp`)

As chaves `aws:ViaAWSMCPService` e `aws:CalledViaAWSMCP` são injetadas automaticamente **apenas pelos servidores MCP gerenciados pela AWS** (como `https://aws-mcp.us-east-1.api.aws/mcp`).

Se você também utiliza servidores MCP **locais** open-source do repositório `awslabs/mcp` (ex.: `awslabs.aws-api-mcp-server` rodando via `uvx` na sua máquina):
- As chamadas chegam à AWS como chamadas comuns de SDK/CLI, **sem** `aws:ViaAWSMCPService`.
- Por isso, **nunca dependa apenas das condition keys de MCP** para proteger contas quando houver servidores MCP locais em uso.
- Configure um **perfil AWS dedicado e restrito** (ex.: role *ReadOnly* via AWS SSO) explicitamente no argumento `--profile` ou variável `AWS_PROFILE` do servidor MCP local.

---

## 6. Checklist Rápido de Segurança para `aws-mcp`

- [ ] Credenciais temporárias configuradas via **AWS IAM Identity Center (SSO)** ou `sts:AssumeRole` (zero *Access Keys* estáticas).
- [ ] Perfil dedicado para uso do `aws-mcp` (separado de perfis administrativos).
- [ ] Acesso padrão em modo **Read-Only** para tarefas de consulta, auditoria e troubleshooting.
- [ ] Declarações `Deny` com `aws:ViaAWSMCPService: "true"` bloqueando ações destrutivas e alterações em IAM/KMS/CloudTrail.
- [ ] Políticas antigas com `aws-mcp:InvokeMcp`, `aws-mcp:CallReadOnlyTool` e `aws-mcp:CallReadWriteTool` revisadas e migradas para `aws:ViaAWSMCPService` / `aws:CalledViaAWSMCP`.
- [ ] **SCPs** aplicadas em contas/OUs de produção definindo se MCP é bloqueado ou estritamente *read-only*.
- [ ] Restrição de regiões (`aws:RequestedRegion`) e tags (ABAC) para ambientes de desenvolvimento.
- [ ] **CloudTrail** ativo e revisão periódica com **IAM Access Analyzer**.

---

## 7. Referências Oficiais

- [How AWS MCP Server works with IAM — AWS Documentation](https://docs.aws.amazon.com/agent-toolkit/latest/userguide/security_iam_service-with-iam.html)
- [Identity-based policy examples for AWS MCP Server — AWS Documentation](https://docs.aws.amazon.com/agent-toolkit/latest/userguide/security_iam_id-based-policy-examples.html)
- [AWS managed policies for AWS MCP Server — AWS Documentation](https://docs.aws.amazon.com/agent-toolkit/latest/userguide/security-iam-awsmanpol.html)
- [Understanding IAM for Managed AWS MCP Servers — AWS Security Blog](https://aws.amazon.com/blogs/security/understanding-iam-for-managed-aws-mcp-servers/)
- [Secure AI agent access patterns to AWS resources using Model Context Protocol — AWS Security Blog](https://aws.amazon.com/blogs/security/secure-ai-agent-access-patterns-to-aws-resources-using-model-context-protocol/)
