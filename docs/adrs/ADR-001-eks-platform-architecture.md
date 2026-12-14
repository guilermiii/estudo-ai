# ADR-001: Arquitetura de Plataforma EKS Produtiva com Segurança de Borda, Autoscaling Karpenter e Observabilidade Gerenciada

- **Estado:** Proposto
- **Data:** 2026-12-14
- **Destinatário:** DevOps Engineer Agent

---

## 1. Contexto e Problema

### Objetivo Técnico
Especificar a arquitetura de referência em AWS e o desenho de Infraestrutura como Código (IaC) em Terraform para provisionar uma plataforma Kubernetes gerenciada (**Amazon EKS**) pronta para produção, contemplando:
1. **Rede base Multi-AZ** (VPC, subnets públicas e privadas, IGW, NAT Gateways e tagging obrigatório para ELB e Karpenter).
2. **DNS, TLS e Segurança de Borda** com **Route 53** (`eks.devopsnanuvem.com`), **ACM** (validação DNS), **WAFv2** regional e **ALB** gerenciado dinamicamente via Ingress pelo **AWS Load Balancer Controller**.
3. **Compute e Escalabilidade** com **EKS Cluster**, **OIDC (IRSA)**, **Managed Node Group** dedicado a addons críticos e **Karpenter** (com fila SQS de interrupção Spot/EC2) para provisionamento elástico de workloads.
4. **Ecossistema de Addons e Helm Charts**: `vpc-cni`, `metrics-server`, `aws-ebs-csi-driver` (IRSA), `karpenter` (IRSA), `external-dns` (IRSA), `aws-load-balancer-controller` (IRSA) e `prometheus-node-exporter`.
5. **Observabilidade Gerenciada**: **CloudWatch** (control plane logs + Container Insights / `amazon-cloudwatch-observability`), **Amazon Managed Service for Prometheus (AMP)** com **Managed Scraper** e **Amazon Managed Grafana (AMG)**.

### Requisitos Não-Funcionais e Restrições
- **Sem deploy na AWS:** O *DevOps Engineer Agent* deve gerar e validar estaticamente (`terraform fmt`, `terraform validate`) o código de infraestrutura **sem executar `terraform apply`**.
- **Padrão de IaC obrigatório:** Todo código Terraform deve seguir estritamente `.agents/rules/terraform-naming-conventions.md` (arquivos `<dominio>.tf` e `<dominio>.<sub-recurso>.tf`, identificadores com `_`, variáveis estruturadas em `object` **sem `default`** alimentadas por `*.tfvars`, outputs no padrão `{name}_{type}_{attribute}`).
- **Padrão de Manifestos Kubernetes:** Quaisquer manifestos de workload/exemplo (Ingress, Deployment, Service, PDB) devem seguir `.agents/rules/kubernetes-manifest-best-practices.md`.
- **Segurança por padrão:** Princípio do menor privilégio via **IRSA** (sem credenciais estáticas ou permissões amplas na role do nó), criptografia em trânsito (TLS via ACM) e em repouso (KMS/EBS), e nós exclusivamente em subnets privadas.

### Premissas Assumidas (*Assumptions*)
- **Região AWS:** `us-east-1` (3 Availability Zones: `us-east-1a`, `us-east-1b`, `us-east-1c`), parametrizável via `*.tfvars`.
- **Ambientes:** Parametrizado via arquivos `<ambiente>.tfvars` (ex.: `dev.tfvars` com 1 NAT Gateway para economia; `prod.tfvars` com 1 NAT Gateway por AZ para alta disponibilidade).
- **Versão do Amazon EKS:** `1.36` (validada via AWS Docs MCP — versão N-1 madura com suporte padrão até **02/08/2027**, evitando custos de *Extended Support* e garantindo compatibilidade plena com Karpenter e Helm charts).
- **Delegação DNS:** A Hosted Zone `eks.devopsnanuvem.com` será criada via Terraform no Route 53; a delegação dos registros `NS` na zona pai (`devopsnanuvem.com`) ocorre externamente após o futuro provisionamento.
- **Autenticação do Amazon Managed Grafana:** `AWS_SSO` (IAM Identity Center) como padrão parametrizável (`AWS_SSO` ou `SAML`) e `permission_type = "CUSTOMER_MANAGED"` para controle explícito via IAM Role no Terraform.
- **Remote State:** Cada stack utilizará backend remoto S3 (com bloqueio nativo `use_lockfile = true` suportado no Terraform recente, configurável no `versions.tf`), mantendo o desacoplamento entre camadas.

---

## 2. Opções Avaliadas e Trade-offs

| Opção | Vantagens | Desvantagens / Riscos | Impacto de Custo (FinOps) |
| :--- | :--- | :--- | :--- |
| **Opção A (Escolhida):** Stacks Terraform Modulares por Camada (`01-networking`, `02-security-edge`, `03-eks-cluster`, `04-eks-addons`, `05-observability`) + Managed Node Group mínimo + Karpenter + AMP Managed Scraper + AMG | Blast radius reduzido; separação clara de ciclo de vida (rede vs. cluster vs. addons/Helm vs. observabilidade); provisionamento sub-minuto de nós via Karpenter com consolidação e Spot; coleta de métricas *agentless* no AMP sem sobrecarga de Prometheus Server no cluster. | Maior número de diretórios/estados Terraform para orquestrar na ordem correta; exige passagem de outputs entre stacks (`terraform_remote_state`). | **Otimizado:** Karpenter reduz desperdício de EC2 (right-sizing + Spot + consolidação); AMP/AMG cobram sob demanda por ingestão/usuários ativos sem custo fixo de nós dedicados a Prometheus/Grafana. |
| **Opção B:** Monólito Terraform único + Cluster Autoscaler (ASG) + `kube-prometheus-stack` self-hosted in-cluster | Menor número de estados Terraform; menos trabalho de wiring entre stacks. | Alto *blast radius*; acoplamento conhecido de providers `kubernetes`/`helm` no mesmo state que cria o EKS (falhas de plan/destroy); Cluster Autoscaler é mais lento e rígido que Karpenter; sobrecarga operacional e de memória/disco para manter Prometheus/Grafana HA no cluster. | **Médio-Alto:** Nós extras permanentes para rodar Prometheus/Thanos/Grafana + ineficiência de bin-packing com ASGs fixos. |
| **Opção C:** EKS Auto Mode / Fargate-only + CloudWatch-only | Menor esforço operacional inicial. | Não atende aos componentes explícitos da arquitetura alvo (Karpenter customizado, Prometheus Node Exporter, AMP, AMG e controle fino de addons). | **Alto em escala:** Premium de compute por vCPU/RAM e ingestão de métricas customizadas no CloudWatch tende a custar mais que AMP+Karpenter em clusters médios/grandes. |

---

## 3. Decisão Arquitetural

Adota-se a **Opção A**: arquitetura modular em **5 stacks Terraform desacopladas**, seguindo os 6 pilares do *AWS Well-Architected Framework*:

- **Excelência Operacional:** Separação de stacks por cadência de mudança (`01-networking` -> `02-security-edge` -> `03-eks-cluster` -> `04-eks-addons` -> `05-observability`), eliminando problemas clássicos de dependência de provider `helm`/`kubernetes` na criação inicial do cluster. EKS Access Entries (`API_AND_CONFIG_MAP`) substituem o legado `aws-auth` ConfigMap.
- **Segurança:**
  - Borda protegida por **ACM** (TLS 1.2/1.3) e **WAFv2** regional (`AWSManagedRulesCommonRuleSet`, `AWSManagedRulesKnownBadInputsRuleSet`, `AWSManagedRulesSQLiRuleSet`, `AWSManagedRulesAmazonIpReputationList`) associado ao **ALB** via annotation do AWS Load Balancer Controller.
  - Worker nodes isolados em **subnets privadas**, sem IPs públicos.
  - **IRSA** via OIDC Provider para todos os controladores (EBS CSI, Karpenter, External DNS, AWS LB Controller, CloudWatch Observability), com políticas IAM de menor privilégio.
  - Logs do Control Plane (`api`, `audit`, `authenticator`, `controllerManager`, `scheduler`) enviados ao CloudWatch com retenção configurável.
- **Fiabilidade:** Topologia **Multi-AZ (3 AZs)**; Managed Node Group mínimo (2–3 nós) garantindo estabilidade dos addons críticos independente da volatilidade de nós Spot; fila **SQS + EventBridge** para *graceful draining* de interrupções Spot pelo Karpenter.
- **Eficiência de Performance:** **VPC CNI**; **Karpenter** selecionando tipos de instância ideais sob demanda; **AMP Managed Scraper** coletando métricas do `prometheus-node-exporter` e do Kubernetes sem consumir CPU/RAM de um Prometheus Server in-cluster.
- **Otimização de Custos (FinOps):** Consolidação automática de nós no Karpenter, NAT Gateway configurável (1 em dev, 3 em prod via `*.tfvars`) e retenção controlada nos CloudWatch Log Groups.
- **Sustentabilidade:** Bin-packing dinâmico do Karpenter reduzindo capacidade ociosa.

### Arquitetura Alvo

```mermaid
graph TD
  User["Cliente / Internet"]

  subgraph Edge["DNS, TLS e Segurança de Borda"]
    R53["Route 53 Hosted Zone (eks.devopsnanuvem.com)"]
    ACM["ACM Certificate (*.eks.devopsnanuvem.com)"]
    WAF["AWS WAFv2 Regional Web ACL (Request Filtering)"]
  end

  subgraph VPC["VPC Multi-AZ (3 AZs)"]
    IGW["Internet Gateway"]

    subgraph PubSub["Subnets Públicas (elb=1)"]
      ALB["Application Load Balancer (Ingress Managed)"]
      NAT["NAT Gateways"]
    end

    subgraph PrivSub["Subnets Privadas (internal-elb=1, karpenter.sh/discovery)"]
      subgraph EKS["Amazon EKS Cluster (v1.36) + OIDC Provider (IRSA)"]
        subgraph MNG["Managed Node Group (Critical Addons)"]
          VPCCNI["Addon: vpc-cni"]
          MS["Addon: metrics-server"]
          EBSCSI["Addon: aws-ebs-csi-driver (IRSA)"]
          CWAddon["Addon: amazon-cloudwatch-observability (IRSA)"]
          LBC["Helm: AWS Load Balancer Controller (IRSA)"]
          ExtDNS["Helm: External DNS (IRSA)"]
          Karp["Helm: Karpenter Controller (IRSA)"]
        end

        subgraph KarpNodes["EC2 Nodes (Karpenter Provisioned)"]
          Workloads["Application Workloads (Pods)"]
          NodeExp["DaemonSet: Prometheus Node Exporter"]
        end
      end
    end
  end

  subgraph AuxAWS["Suporte a Autoscaling"]
    EB["EventBridge Rules (Spot / Health / State)"]
    SQS["SQS Interruption Queue"]
  end

  subgraph Obs["Observabilidade Gerenciada"]
    CW["Amazon CloudWatch (Control Plane Logs & Container Insights)"]
    Scraper["AMP Managed Scraper (Agentless)"]
    AMP["Amazon Managed Prometheus (Workspace)"]
    AMG["Amazon Managed Grafana (Workspace)"]
  end

  User -->|"DNS Query"| R53
  User -->|"HTTPS (443)"| WAF
  WAF -->|"Filtered Traffic"| ALB
  ACM -.->|"TLS Termination"| ALB
  IGW --- ALB
  ALB -->|"Target Group (IP/Instance)"| Workloads

  PrivSub -->|"Egress"| NAT --> IGW

  LBC -.->|"Provisiona ALB + Associa ACM/WAF"| ALB
  ExtDNS -.->|"Cria/Atualiza DNS Records"| R53
  Karp -.->|"Provisiona EC2"| KarpNodes
  EB --> SQS -->|"Interruption Events"| Karp

  EKS -->|"Control Plane Logs"| CW
  CWAddon -->|"Logs & Metrics"| CW
  Scraper -->|"Scrape Metrics"| NodeExp
  Scraper -->|"Scrape K8s API/cAdvisor"| EKS
  Scraper -->|"Remote Write"| AMP
  AMG -->|"PromQL / CloudWatch Data Sources"| AMP
  AMG -->|"Logs/Metrics Query"| CW
```

---

## 4. Diretrizes de Implementação para o DevOps Engineer Agent

### 4.1 Versões de Providers e Requisitos (Validadas via Terraform MCP)

| Provider / Runtime | Versão Latest Validada | Constraint Recomendada | Uso |
| :--- | :--- | :--- | :--- |
| **Terraform CLI** | `>= 1.9.0` | `>= 1.9.0` | Validações modernas e estabilidade |
| **`hashicorp/aws`** | `6.75.0` | `~> 6.0` | Recursos AWS em todas as stacks |
| **`hashicorp/helm`** | `3.3.0` | `~> 3.0` | Stack `04-eks-addons` (Helm charts) |
| **`hashicorp/kubernetes`** | `3.6.0` | `~> 3.0` | Stack `04-eks-addons` (K8s resources/CRDs) |
| **`hashicorp/tls`** | `4.4.2` | `~> 4.0` | Stack `03-eks-cluster` (thumbprint OIDC) |

### 4.2 Topologia de Stacks Terraform e Organização de Arquivos

Seguir rigorosamente `.agents/rules/terraform-naming-conventions.md` (arquivos `<dominio>.tf` / `<dominio>.<sub-recurso>.tf`, sem `default` em `variables.tf`, valores em `terraform.tfvars`, `count`/`for_each` no topo, `tags` por último antes de `depends_on`/`lifecycle`):

```text
infra/
├── 01-networking/
│   ├── versions.tf, providers.tf, locals.tf, variables.tf, outputs.tf, terraform.tfvars
│   ├── vpc.tf
│   ├── vpc.internet-gateway.tf
│   ├── vpc.public-subnets.tf
│   ├── vpc.private-subnets.tf
│   ├── vpc.nat-gateway.tf
│   └── vpc.route-tables.tf
├── 02-security-edge/
│   ├── versions.tf, providers.tf, locals.tf, variables.tf, outputs.tf, terraform.tfvars
│   ├── route53.tf
│   ├── acm.tf
│   ├── acm.validation.tf
│   └── wafv2.tf
├── 03-eks-cluster/
│   ├── versions.tf, providers.tf, locals.tf, variables.tf, outputs.tf, terraform.tfvars
│   ├── eks.tf
│   ├── eks.iam.tf
│   ├── eks.oidc.tf
│   ├── eks.node-group.tf
│   ├── eks.access-entries.tf
│   └── eks.cloudwatch-logs.tf
├── 04-eks-addons/
│   ├── versions.tf, providers.tf, locals.tf, variables.tf, outputs.tf, terraform.tfvars
│   ├── addons.vpc-cni.tf
│   ├── addons.metrics-server.tf
│   ├── addons.ebs-csi.tf
│   ├── addons.cloudwatch-observability.tf
│   ├── helm.aws-load-balancer-controller.tf
│   ├── helm.external-dns.tf
│   ├── helm.karpenter.tf
│   ├── helm.karpenter-interruption.tf
│   └── helm.prometheus-node-exporter.tf
└── 05-observability/
    ├── versions.tf, providers.tf, locals.tf, variables.tf, outputs.tf, terraform.tfvars
    ├── amp.workspace.tf
    ├── amp.scraper.tf
    ├── amg.workspace.tf
    └── amg.iam.tf
```

### 4.3 Inventário de Recursos AWS/Terraform e Regras Críticas por Stack

#### Stack `01-networking`
- **Recursos:** `aws_vpc`, `aws_internet_gateway`, `aws_subnet` (`public` e `private` em 3 AZs), `aws_eip`, `aws_nat_gateway`, `aws_route_table`, `aws_route`, `aws_route_table_association`.
- **Tags obrigatórias nas Subnets:**
  - **Públicas:** `kubernetes.io/role/elb = "1"`, `kubernetes.io/cluster/<cluster_name> = "shared"`.
  - **Privadas:** `kubernetes.io/role/internal-elb = "1"`, `kubernetes.io/cluster/<cluster_name> = "shared"`, `karpenter.sh/discovery = "<cluster_name>"`.
- **Requisitos DNS na VPC:** `enable_dns_support = true` e `enable_dns_hostnames = true`.
- **Outputs esperados:** `vpc_id`, `vpc_cidr_block`, `public_subnet_ids`, `private_subnet_ids`, `nat_gateway_public_ips`.

#### Stack `02-security-edge`
- **Recursos:**
  - `aws_route53_zone` para `eks.devopsnanuvem.com`.
  - `aws_acm_certificate` (`domain_name = "eks.devopsnanuvem.com"`, `subject_alternative_names = ["*.eks.devopsnanuvem.com"]`, `validation_method = "DNS"`, `lifecycle { create_before_destroy = true }`).
  - `aws_route53_record` + `aws_acm_certificate_validation`.
  - `aws_wafv2_web_acl` (`scope = "REGIONAL"`, `default_action { allow {} }`, `visibility_config` habilitada) com Managed Rule Groups (`AWSManagedRulesCommonRuleSet`, `AWSManagedRulesKnownBadInputsRuleSet`, `AWSManagedRulesSQLiRuleSet`, `AWSManagedRulesAmazonIpReputationList`, opcionalmente rate limit).
  - `aws_cloudwatch_log_group` com prefixo `aws-waf-logs-` + `aws_wafv2_web_acl_logging_configuration`.
- **Outputs esperados:** `route53_zone_id`, `route53_zone_name_servers`, `acm_certificate_arn`, `wafv2_web_acl_arn`.

#### Stack `03-eks-cluster`
- **Recursos:**
  - `aws_cloudwatch_log_group` (`/aws/eks/<cluster_name>/cluster`).
  - `aws_eks_cluster` (`version = "1.36"`, `access_config { authentication_mode = "API_AND_CONFIG_MAP" }`, `enabled_cluster_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]`, `vpc_config`).
  - `aws_ec2_tag` aplicando `karpenter.sh/discovery = "<cluster_name>"` no `cluster_security_group_id`.
  - `data "tls_certificate"` + `aws_iam_openid_connect_provider` (OIDC para IRSA).
  - `aws_iam_role` + `aws_iam_role_policy_attachment` para Control Plane e Managed Node Group.
  - `aws_eks_node_group` em subnets privadas (mínimo 2 nós).
  - `aws_eks_access_entry` + `aws_eks_access_policy_association`.
- **Outputs esperados:** `eks_cluster_name`, `eks_cluster_arn`, `eks_cluster_endpoint`, `eks_cluster_certificate_authority_data`, `eks_cluster_security_group_id`, `oidc_provider_arn`, `oidc_provider_url`.

#### Stack `04-eks-addons`
Consome outputs de `01-networking`, `02-security-edge` e `03-eks-cluster` via `data "terraform_remote_state"`.

- **EKS Managed Add-ons (`aws_eks_addon`):**
  1. `vpc-cni` (IRSA com `AmazonEKS_CNI_Policy`).
  2. `metrics-server`.
  3. `aws-ebs-csi-driver` (IRSA com `AmazonEBSCSIDriverPolicy`).
  4. `amazon-cloudwatch-observability` (IRSA com `CloudWatchAgentServerPolicy` + `AWSXrayWriteOnlyAccess`).
- **Helm Releases (`helm_release`) + Recursos de Suporte:**
  1. **AWS Load Balancer Controller** (`https://aws.github.io/eks-charts`, chart `aws-load-balancer-controller`) + IRSA.
  2. **External DNS** (`https://kubernetes-sigs.github.io/external-dns/`, chart `external-dns`) + IRSA escopada à Hosted Zone `eks.devopsnanuvem.com`.
  3. **Karpenter** (`oci://public.ecr.aws/karpenter`, chart `karpenter`) + Node IAM Role + `aws_eks_access_entry` (`EC2_LINUX`) + Controller IRSA + SQS Interruption Queue + EventBridge Rules.
  4. **Prometheus Node Exporter** (`https://prometheus-community.github.io/helm-charts`, chart `prometheus-node-exporter`).

#### Stack `05-observability`
Consome outputs de `01-networking` e `03-eks-cluster`.

- **Amazon Managed Service for Prometheus (AMP):**
  - `aws_prometheus_workspace` + `aws_prometheus_scraper` (coletando `prometheus-node-exporter`, `cadvisor`, `kube-proxy`, `kubernetes-apiservers`) + `aws_eks_access_entry` para o role do scraper.
- **Amazon Managed Grafana (AMG):**
  - `aws_iam_role` (`grafana.amazonaws.com`) com permissões de leitura para AMP e CloudWatch + `aws_grafana_workspace` (`grafana_version = "12.4"`, `authentication_providers = ["AWS_SSO"]`, `permission_type = "CUSTOMER_MANAGED"`, `data_sources = ["PROMETHEUS", "CLOUDWATCH"]`).
- **Outputs esperados:** `prometheus_workspace_id`, `prometheus_workspace_arn`, `prometheus_workspace_endpoint`, `prometheus_scraper_id`, `grafana_workspace_id`, `grafana_workspace_endpoint`.

### 4.4 Matriz de IRSA (Least Privilege)

| Componente | Namespace | ServiceAccount | Política / Escopo IAM |
| :--- | :--- | :--- | :--- |
| **VPC CNI** | `kube-system` | `aws-node` | `AmazonEKS_CNI_Policy` |
| **EBS CSI Driver** | `kube-system` | `ebs-csi-controller-sa` | `AmazonEBSCSIDriverPolicy` |
| **CloudWatch Observability** | `amazon-cloudwatch` | `cloudwatch-agent` | `CloudWatchAgentServerPolicy` + `AWSXrayWriteOnlyAccess` |
| **AWS Load Balancer Controller** | `kube-system` | `aws-load-balancer-controller` | Política oficial LBC (EC2/ELBv2/ACM/WAFv2 associate/Shield) |
| **External DNS** | `kube-system` | `external-dns` | `route53:ChangeResourceRecordSets` restrito ao ARN da Hosted Zone `eks.devopsnanuvem.com` + `List*` |
| **Karpenter Controller** | `kube-system` | `karpenter` | EC2 Fleet/LaunchTemplate (scoped por tags), `iam:PassRole` apenas para Karpenter Node Role, SQS Interruption Queue |

### 4.5 Critérios de Aceitação e Validação (Sem Deploy)

1. `terraform fmt -check -recursive` passando em todas as 5 stacks.
2. `terraform init -backend=false` + `terraform validate` passando em todas as 5 stacks.
3. Conformidade estrita com `.agents/rules/terraform-naming-conventions.md`.
4. **NÃO executar `terraform apply` ou `terraform destroy`.**
