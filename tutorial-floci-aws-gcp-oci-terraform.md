# Tutorial: Provisionamento do Floci (AWS, GCP e OCI) e Integração com Terraform

Este tutorial apresenta como provisionar os emuladores locais da família **Floci** para **AWS**, **GCP** e **OCI** e quais ajustes são necessários nos providers do **Terraform** (ou OpenTofu) para simular serviços de nuvem localmente — sem conta cloud, sem credenciais reais e sem custos.

---

## 1. Visão Geral do Ecossistema Floci

O **Floci** (`floci.io`) é uma suíte open-source (licença MIT) de emuladores cloud locais construídos com binários nativos (Quarkus Native), projetados para inicialização em milissegundos e baixo consumo de memória. Ele permite testar código de aplicação, CLIs oficiais e projetos Terraform/OpenTofu inteiramente offline ou em pipelines de CI/CD.

| Provedor Cloud | Emulador | Imagem Docker Oficial | Porta Padrão | Observação |
| :--- | :--- | :--- | :---: | :--- |
| **AWS** | `floci` | `floci/floci:latest` | `4566` | Substituto *drop-in* do LocalStack (a imagem antiga `hectorvent/floci` está depreciada) |
| **GCP** | `floci-gcp` | `floci/floci-gcp:latest` | `4588` | Endpoint único consolidando REST e gRPC (GCS, Pub/Sub, Firestore, Secret Manager, IAM, etc.) |
| **OCI** | `floci-oci` | `floci/floci-oci:latest` | `4599` | Emulador local para Oracle Cloud Infrastructure (IAM, Object Storage, Core/VCN, etc.) |

> **Nota:** A família Floci também disponibiliza o `floci-az` (`floci/floci-az:latest`, porta `4577`) para Microsoft Azure, fora do escopo principal deste guia.

### Arquitetura do Fluxo Local

```mermaid
flowchart LR
    TF["Terraform / OpenTofu"]
    TF -->|"provider aws<br/>endpoints + path-style"| AWS["floci (AWS)<br/>localhost:4566"]
    TF -->|"provider google<br/>*_custom_endpoint + access_token"| GCP["floci-gcp (GCP)<br/>localhost:4588"]
    TF -->|"provider oci<br/>TF_VAR_CLIENT_HOST_OVERRIDES + PEM local"| OCI["floci-oci (OCI)<br/>localhost:4599"]
```

---

## 2. Pré-requisitos

- **Docker** e **Docker Compose** (ou **Floci CLI**)
- **Terraform** (`>= 1.6`; recomenda-se `>= 1.11` caso deseje testar *S3 native state locking*) ou **OpenTofu**
- **OpenSSL** (para gerar uma chave RSA descartável no formato PEM exigido pelo provider OCI)
- *(Opcional)* CLIs oficiais para inspeção dos recursos criados: `aws`, `gcloud`, `oci`

---

## 3. Provisionamento dos Emuladores Floci

Você pode subir os três emuladores simultaneamente via **Docker Compose** (ideal para laboratórios multi-cloud e CI/CD) ou gerenciá-los via **Floci CLI**.

### Opção A: Provisionamento via Docker Compose (Recomendado)

Crie um arquivo `compose.yaml` na raiz do seu laboratório:

```yaml
services:
  floci-aws:
    image: floci/floci:latest
    container_name: floci-aws
    ports:
      - "4566:4566"
    volumes:
      # Opcional: necessário apenas para recursos que sobem containers (ex.: Lambda)
      - /var/run/docker.sock:/var/run/docker.sock
    restart: unless-stopped

  floci-gcp:
    image: floci/floci-gcp:latest
    container_name: floci-gcp
    ports:
      - "4588:4588"
    volumes:
      # Opcional: necessário apenas para recursos containerizados (ex.: Cloud Run)
      - /var/run/docker.sock:/var/run/docker.sock
    restart: unless-stopped

  floci-oci:
    image: floci/floci-oci:latest
    container_name: floci-oci
    ports:
      - "4599:4599"
    restart: unless-stopped
```

Suba os containers e verifique o status:

```bash
docker compose up -d
docker compose ps
```

Para acompanhar logs em tempo real (muito útil para depurar chamadas de API do Terraform):

```bash
docker compose logs -f floci-aws floci-gcp floci-oci
```

### Opção B: Provisionamento via Floci CLI

Instale a CLI unificada:

```bash
# Linux / macOS via script oficial
curl -fsSL https://floci.io/install.sh | sh

# Ou via Homebrew
brew install floci-io/floci/floci
```

Inicie cada emulador e carregue suas variáveis de ambiente na sessão atual:

```bash
# AWS (porta 4566)
floci start
eval $(floci env)

# GCP (porta 4588)
floci gcp start
eval $(floci gcp env)

# OCI (porta 4599)
floci oci start
eval $(floci oci env)
```

---

## 4. Ajustes no Terraform para o Floci AWS (`localhost:4566`)

O provider oficial `hashicorp/aws` tenta, por padrão, validar credenciais via STS, consultar o serviço de metadados EC2 (`169.254.169.254`) e endereçar buckets S3 via *virtual-hosted style* (`meu-bucket.localhost:4566`), o que falha em ambientes locais.

### Ajustes Obrigatórios no `provider "aws"`

1. **Credenciais fictícias:** defina `access_key` e `secret_key` com qualquer string (ex.: `"test"`).
2. **Desabilitar validações remotas:**
   - `skip_credentials_validation = true`
   - `skip_metadata_api_check = true`
   - `skip_requesting_account_id = true`
3. **Endereçamento S3 em Path-Style:**
   - `s3_use_path_style = true` — **obrigatório** para que o Terraform chame `http://localhost:4566/<bucket>` em vez de `http://<bucket>.localhost:4566`.
4. **Bloco `endpoints {}`:** redirecione explicitamente todos os serviços AWS que o seu projeto consome para `http://localhost:4566`.

### Exemplo Prático (AWS + Floci)

`providers.tf`:

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    s3             = "http://localhost:4566"
    dynamodb       = "http://localhost:4566"
    ec2            = "http://localhost:4566"
    iam            = "http://localhost:4566"
    sts            = "http://localhost:4566"
    kms            = "http://localhost:4566"
    sqs            = "http://localhost:4566"
    sns            = "http://localhost:4566"
    lambda         = "http://localhost:4566"
    apigateway     = "http://localhost:4566"
    cloudwatch     = "http://localhost:4566"
    cloudwatchlogs = "http://localhost:4566"
    secretsmanager = "http://localhost:4566"
    ssm            = "http://localhost:4566"
  }
}
```

`s3.tf`:

```hcl
resource "aws_s3_bucket" "this" {
  bucket = "floci-aws-demo-bucket"
}
```

### Execução e Validação

```bash
terraform init
terraform apply -auto-approve

# Validar via AWS CLI apontando para o Floci
AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1 \
  aws --endpoint-url=http://localhost:4566 s3 ls
```

### Bônus: Simulando Remote Backend S3 no Floci AWS

Caso queira simular também o armazenamento remoto de estado (`terraform.tfstate`) no Floci AWS:

```hcl
terraform {
  backend "s3" {
    bucket                      = "floci-tfstate-bucket"
    key                         = "dev/terraform.tfstate"
    region                      = "us-east-1"
    access_key                  = "test"
    secret_key                  = "test"
    use_path_style              = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true

    endpoints = {
      s3 = "http://localhost:4566"
    }
  }
}
```

---

## 5. Ajustes no Terraform para o Floci GCP (`localhost:4588`)

Diferente do provider AWS, o provider oficial `hashicorp/google` **não possui** um bloco `endpoints {}` centralizado. Ele exige atributos específicos por serviço (`<servico>_custom_endpoint`) e tenta obter credenciais via *Application Default Credentials* (ADC) se nenhum token for informado.

### Ajustes Obrigatórios no `provider "google"`

1. **Bypass de autenticação (Token Fictício):**
   - Defina `access_token = "fake-floci-token"` no bloco `provider "google"`, **ou** exporte `export GOOGLE_OAUTH_ACCESS_TOKEN="fake-floci-token"` no shell. Isso impede que o provider procure credenciais reais do Google Cloud ou o metadata server do GCE.
2. **Endpoints customizados por serviço (`*_custom_endpoint`):**
   - Atenção ao **prefixo de path e à barra final (`/`)** exigidos por cada API do GCP:
     - Cloud Storage: `http://localhost:4588/storage/v1/`
     - Pub/Sub: `http://localhost:4588/v1/`
     - Secret Manager: `http://localhost:4588/v1/`
     - Firestore: `http://localhost:4588/v1/`
     - IAM: `http://localhost:4588/v1/`
3. **Projeto fictício:** informe um `project` (ex.: `"floci-local"`) e `region` (ex.: `"us-central1"`).

### Exemplo Prático (GCP + Floci)

`providers.tf`:

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project      = "floci-local"
  region       = "us-central1"
  access_token = "fake-floci-token"

  storage_custom_endpoint        = "http://localhost:4588/storage/v1/"
  pubsub_custom_endpoint         = "http://localhost:4588/v1/"
  secret_manager_custom_endpoint = "http://localhost:4588/v1/"
  firestore_custom_endpoint      = "http://localhost:4588/v1/"
  iam_custom_endpoint            = "http://localhost:4588/v1/"
}
```

`storage.tf`:

```hcl
resource "google_storage_bucket" "this" {
  name                        = "floci-gcp-demo-bucket"
  location                    = "US"
  uniform_bucket_level_access = true
}

resource "google_pubsub_topic" "this" {
  name = "floci-gcp-demo-topic"
}
```

### Execução e Validação

```bash
terraform init
terraform apply -auto-approve

# Verificar buckets via chamada HTTP direta ao floci-gcp
curl -s "http://localhost:4588/storage/v1/b?project=floci-local" | jq .
```

---

## 6. Ajustes no Terraform para o Floci OCI (`localhost:4599`)

O provider oficial `oracle/oci` apresenta duas particularidades importantes para funcionar com o `floci-oci`:

1. **Validação sintática local da chave privada RSA:** embora o `floci-oci` não valide assinaturas contra o IAM real da Oracle, o SDK Go do provider OCI faz o *parse* da chave PEM localmente antes de disparar qualquer requisição HTTP. Uma string qualquer falha — é necessário gerar uma chave RSA descartável válida.
2. **Redirecionamento de endpoints por client (`TF_VAR_CLIENT_HOST_OVERRIDES`):** o provider OCI suporta sobrescrever o host de cada cliente de serviço via variável de ambiente `TF_VAR_CLIENT_HOST_OVERRIDES`, listando os clientes separados por ponto e vírgula (`;`).

### Passo 1: Gerar Chave RSA Descartável Local

```bash
mkdir -p ~/.oci
openssl genrsa -out ~/.oci/floci_key.pem 2048
chmod 600 ~/.oci/floci_key.pem
```

### Passo 2: Configurar `TF_VAR_CLIENT_HOST_OVERRIDES` no Shell

Antes de rodar `terraform plan` / `terraform apply`, exporte os clientes OCI utilizados pela sua stack apontando para `http://localhost:4599`:

```bash
export TF_VAR_CLIENT_HOST_OVERRIDES="\
oci_identity.IdentityClient=http://localhost:4599;\
oci_object_storage.ObjectStorageClient=http://localhost:4599;\
oci_core.VirtualNetworkClient=http://localhost:4599;\
oci_core.ComputeClient=http://localhost:4599"
```

> **Dica:** Caso utilize outros serviços OCI (como Queue, Vault, KMS, etc.), adicione o par `<pacote>.<NomeDoClient>=http://localhost:4599` correspondente à lista separada por `;`.

### Passo 3: Configurar o `provider "oci"`

`providers.tf`:

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 6.0"
    }
  }
}

provider "oci" {
  auth                 = "ApiKey"
  region               = "us-ashburn-1"
  tenancy_ocid         = "ocid1.tenancy.oc1..flocilocaltenancy000000000000000000000000000000000"
  user_ocid            = "ocid1.user.oc1..flocilocaluser000000000000000000000000000000000000"
  fingerprint          = "11:22:33:44:55:66:77:88:99:aa:bb:cc:dd:ee:ff:00"
  private_key_path     = "~/.oci/floci_key.pem"
  disable_auto_retries = true
}
```

`identity.tf`:

```hcl
resource "oci_identity_compartment" "this" {
  compartment_id = "ocid1.tenancy.oc1..flocilocaltenancy000000000000000000000000000000000"
  name           = "floci-oci-demo-compartment"
  description    = "Compartment simulado localmente com floci-oci"
}
```

### Execução e Validação

```bash
terraform init
terraform apply -auto-approve

# Validar via OCI CLI apontando para o floci-oci
export OCI_CLI_ENDPOINT="http://localhost:4599"
oci os ns get --endpoint http://localhost:4599
```

---

## 7. Como Alternar com Segurança entre Floci Local e Cloud Real

**Nunca commite endpoints `localhost` ou credenciais mockadas no código de produção.** Existem duas estratégias limpas para alternar entre simulação local e deploy real:

### Estratégia 1: Arquivo `override.tf` (Ignorado no Git)

O Terraform carrega automaticamente arquivos chamados `override.tf` ou `*_override.tf` após os arquivos `.tf` normais, mesclando e sobrescrevendo os blocos definidos.

1. Adicione ao `.gitignore`:
   ```gitignore
   override.tf
   *_override.tf
   ```
2. Mantenha `providers.tf` limpo para a cloud real:
   ```hcl
   provider "aws" {
     region = var.project.region
   }
   ```
3. Crie `provider_override.tf` localmente apenas quando quiser testar contra o Floci:
   ```hcl
   provider "aws" {
     access_key                  = "test"
     secret_key                  = "test"
     skip_credentials_validation = true
     skip_metadata_api_check     = true
     skip_requesting_account_id  = true
     s3_use_path_style           = true

     endpoints {
       s3  = "http://localhost:4566"
       ec2 = "http://localhost:4566"
     }
   }
   ```

### Estratégia 2: Pipelines de CI/CD (Ex.: GitHub Actions)

Você pode subir os emuladores Floci como `services` no workflow para validar `terraform apply` e `terraform destroy` em Pull Requests sem expor segredos cloud:

```yaml
jobs:
  terraform-integration-test:
    runs-on: ubuntu-latest
    services:
      floci-aws:
        image: floci/floci:latest
        ports:
          - 4566:4566
      floci-gcp:
        image: floci/floci-gcp:latest
        ports:
          - 4588:4588
      floci-oci:
        image: floci/floci-oci:latest
        ports:
          - 4599:4599
    steps:
      - uses: actions/checkout@v4
      - uses: hashicorp/setup-terraform@v3
      - name: Gerar chave PEM temporária para OCI
        run: |
          mkdir -p ~/.oci
          openssl genrsa -out ~/.oci/floci_key.pem 2048
      - name: Executar Terraform contra o Floci
        run: |
          terraform init
          terraform apply -auto-approve
          terraform destroy -auto-approve
```

---

## 8. Troubleshooting Comum

| Provedor | Sintoma / Erro | Causa Provável | Solução |
| :--- | :--- | :--- | :--- |
| **AWS** | `dial tcp: lookup <bucket>.localhost: no such host` | Provider tentando acessar S3 em modo *virtual-hosted* | Adicione `s3_use_path_style = true` no `provider "aws"` (e `use_path_style = true` no `backend "s3"`). |
| **AWS** | Timeout em `169.254.169.254` ou `InvalidClientTokenId` | Provider validando credenciais na AWS real / IMDS | Habilite `skip_credentials_validation = true`, `skip_metadata_api_check = true` e `skip_requesting_account_id = true`. |
| **GCP** | `google: could not find default credentials` | Provider procurando ADC real na máquina | Defina `access_token = "fake-floci-token"` no `provider "google"` ou exporte `GOOGLE_OAUTH_ACCESS_TOKEN`. |
| **GCP** | `404 Not Found` ao criar `google_storage_bucket` | URL do endpoint sem sufixo ou sem barra final | Use exatamente `http://localhost:4588/storage/v1/` (com `/storage/v1/`). |
| **OCI** | `can not parse private key` | String inválida passada em `private_key` | Gere uma chave RSA real descartável com `openssl genrsa -out ~/.oci/floci_key.pem 2048`. |
| **OCI** | Requisição tentando conectar em `*.oraclecloud.com` | Cliente do serviço ausente no override de host | Adicione `<pacote>.<Client>=http://localhost:4599` na variável `TF_VAR_CLIENT_HOST_OVERRIDES`. |
| **Todos** | `connection refused` nas portas `4566`/`4588`/`4599` | Container parado ou porta ocupada | Verifique com `docker compose ps` e `docker compose logs`. |
