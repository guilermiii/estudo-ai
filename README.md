<p align="center">
  <img src="docs/images/hero-banner.jpg" alt="estudo-ai — DevOps, Platform Engineering & AI Agents Lab" width="100%" />
</p>

# estudo-ai

Repositório aberto de estudos e laboratório prático de **Engenharia de Plataforma, DevOps e Agentes de IA** usando **Google Antigravity CLI**, **Terraform**, **Amazon EKS**, **Floci** (emulador cloud local) e **GitFlow + GitHub Actions**.

O projeto reúne desde a especificação arquitetural (ADR) e o provisionamento completo de uma plataforma EKS em 5 stacks Terraform — validável 100% localmente sem conta AWS paga — até aplicações containerizadas multi-arquitetura, manifestos Kubernetes, pipelines CI/CD e um conjunto reutilizável de **Skills** e **Rules** para agentes de IA.

---

## Arquitetura da Plataforma EKS (5 Stacks Terraform)

A infraestrutura foi desenhada em [ADR-001](docs/adrs/ADR-001-eks-platform-architecture.md) seguindo o *AWS Well-Architected Framework* e dividida em 5 stacks desacopladas com estado remoto em S3 (`use_lockfile = true`):

<p align="center">
  <img src="docs/images/eks-architecture.jpg" alt="Arquitetura da Plataforma EKS em 5 Stacks Terraform" width="100%" />
</p>

| Stack | Camada | Principais Recursos |
| :--- | :--- | :--- |
| [`infra/01-networking`](infra/01-networking) | Rede Multi-AZ | VPC (`10.0.0.0/16`), 3 AZs (`us-east-1a/b/c`), subnets públicas e privadas, Internet Gateway, 3 NAT Gateways, EIPs e Route Tables |
| [`infra/02-security-edge`](infra/02-security-edge) | Borda e Segurança | Route 53 Hosted Zone (`eks.devopsnanuvem.com`), certificado TLS ACM com validação DNS, AWS WAFv2 Regional + CloudWatch Logs |
| [`infra/03-eks-cluster`](infra/03-eks-cluster) | Compute & Registry | Amazon EKS `1.36`, Managed Node Group (`critical-addons`), OIDC Provider (IRSA), Access Entries, IAM Admin e repositório ECR (`site-portifolio`) |
| [`infra/04-eks-addons`](infra/04-eks-addons) | Add-ons & Controllers | EKS Add-ons (`vpc-cni`, `aws-ebs-csi-driver`, `amazon-cloudwatch-observability`), fila SQS + EventBridge para Spot Interruption e Helm Charts (`aws-load-balancer-controller`, `external-dns`, `karpenter`, `prometheus-node-exporter`) |
| [`infra/05-observability`](infra/05-observability) | Observabilidade | IAM Roles/Policies de leitura CloudWatch/AMP e recursos parametrizáveis para Amazon Managed Prometheus (AMP + Scraper) e Amazon Managed Grafana (AMG) |

---

## Fluxo de Engenharia Assistida por IA & GitFlow

Todo o ciclo de desenvolvimento, validação local e entrega no GitHub é orquestrado por **Rules** e **Skills** em `.agents/`:

<p align="center">
  <img src="docs/images/ai-gitflow-workflow.jpg" alt="Fluxo AI-Assisted Platform Engineering & GitFlow Delivery" width="100%" />
</p>

### Customizações Antigravity (`.agents/`)

- **Rules (`.agents/rules/`):**
  - [`gitflow-ci-delivery.md`](.agents/rules/gitflow-ci-delivery.md) *(always_on)* — exige branch `feature/*` ou `hotfix/*`, Conventional Commits, Pull Request, verificação de CI e merge na `main` somente se o CI passar.
  - [`terraform-naming-conventions.md`](.agents/rules/terraform-naming-conventions.md) — convenções de arquivos `<dominio>.<sub-recurso>.tf`, variáveis estruturadas sem `default` (via `*.tfvars`) e outputs padronizados.
  - [`kubernetes-manifest-best-practices.md`](.agents/rules/kubernetes-manifest-best-practices.md) — padrões obrigatórios para Deployments, Services, PDBs, probes, labels e segurança.
- **Skills (`.agents/skills/`):**
  - [`floci`](.agents/skills/floci/SKILL.md) — operação, troubleshooting e consulta de cobertura dos emuladores locais Floci (AWS, GCP, Azure, OCI).
  - [`terraform-deploy`](.agents/skills/terraform-deploy/SKILL.md) — runbook multi-stack (`fmt` → `init` → `validate` → `plan` → `apply`).
  - [`dockerfile-builder`](.agents/skills/dockerfile-builder/SKILL.md) — criação de Dockerfiles multi-stage, multi-arch (`amd64`/`arm64`), rootless, com varredura Trivy e smoke test.
  - [`docker-build-push`](.agents/skills/docker-build-push/SKILL.md) — build multi-arch, gate Trivy, smoke test, SBOM/Provenance (SLSA), push em registries e preenchimento/sincronização do README da imagem.
  - [`github-workflow`](.agents/skills/github-workflow/SKILL.md) — fluxo GitFlow completo com Conventional Commits, PRs e tags SemVer.
  - [`image-generator`](.agents/skills/image-generator/SKILL.md) — geração de diagramas estáticos modernos em estilo canvas.
  - [`modern-web-guidance`](.agents/skills/modern-web-guidance/SKILL.md) — guias modernos de HTML, CSS, acessibilidade e Web APIs.

---

## Estrutura do Repositório

```text
estudo-ai/
├── .agents/
│   ├── rules/                         # Regras de governança (GitFlow+CI, Terraform, Kubernetes)
│   └── skills/                        # Skills reutilizáveis para Antigravity CLI
├── .github/workflows/
│   └── site-portifolio-ci-cd.yml      # Pipeline CI/CD (Docker multi-arch, Trivy, smoke test)
├── apps/
│   └── site-portifolio/               # Aplicação React/Vite + Dockerfile multi-stage + Nginx
├── docs/
│   ├── adrs/
│   │   └── ADR-001-eks-platform-architecture.md
│   └── images/                        # Imagens e diagramas estáticos do projeto
├── infra/
│   ├── 01-networking/                 # VPC Multi-AZ, Subnets, IGW, NAT Gateways
│   ├── 02-security-edge/              # Route 53, ACM, WAFv2
│   ├── 03-eks-cluster/                # EKS 1.36, Node Group, OIDC, ECR
│   ├── 04-eks-addons/                 # EKS Add-ons, SQS/EventBridge, Helm Releases
│   └── 05-observability/              # IAM, AMP e AMG
├── k8s/
│   ├── sample-app/                    # Manifestos de exemplo (Deployment, Service, Ingress, PDB)
│   └── site-portifolio/               # Manifestos Kustomize da aplicação de portfólio
├── skills/                            # Cópias abertas de referência de skills da comunidade
└── tutorial-*.md                      # Guias práticos passo a passo
```

---

## Quick Start: Provisionando Localmente no Floci

Você pode subir toda a infraestrutura AWS + cluster Kubernetes EKS localmente usando o **Floci** (sem custos e sem credenciais reais da AWS):

### 1. Subir o Floci e configurar as variáveis de ambiente

```bash
docker run -d --name floci \
  -p 4566:4566 \
  -p 6500-6599:6500-6599 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  floci/floci:latest

export AWS_ENDPOINT_URL="http://localhost:4566"
export AWS_DEFAULT_REGION="us-east-1"
export AWS_ACCESS_KEY_ID="test"
export AWS_SECRET_ACCESS_KEY="test"
```

### 2. Criar o bucket de state e aplicar as 5 stacks

```bash
aws s3 mb s3://eks-platform-terraform-state

for stack in 01-networking 02-security-edge 03-eks-cluster 04-eks-addons 05-observability; do
  echo "=== Provisionando $stack ==="
  (cd "infra/$stack" && terraform init -input=false && terraform apply -auto-approve -var-file="terraform.tfvars")
done
```

### 3. Gerar o `kubeconfig` e acessar o cluster EKS local

```bash
export EKS_ADMIN_ACCESS_KEY_ID=$(terraform -chdir=infra/03-eks-cluster output -raw eks_admin_access_key_id)
export EKS_ADMIN_SECRET_ACCESS_KEY=$(terraform -chdir=infra/03-eks-cluster output -raw eks_admin_secret_access_key)

AWS_ACCESS_KEY_ID="$EKS_ADMIN_ACCESS_KEY_ID" \
AWS_SECRET_ACCESS_KEY="$EKS_ADMIN_SECRET_ACCESS_KEY" \
aws eks update-kubeconfig --name eks-platform-prod --region us-east-1 --kubeconfig ~/.kube/floci-eks-config

export KUBECONFIG=~/.kube/floci-eks-config
AWS_ACCESS_KEY_ID="$EKS_ADMIN_ACCESS_KEY_ID" AWS_SECRET_ACCESS_KEY="$EKS_ADMIN_SECRET_ACCESS_KEY" kubectl get pods -A
```

Para validação completa de todos os recursos, testes de ECR local, observabilidade (`metrics-server`, `prometheus-node-exporter`, CloudWatch Logs) e deploy dos workloads em `k8s/`, consulte o guia detalhado em **[tutorial-uso-infra-eks-floci.md](tutorial-uso-infra-eks-floci.md)**.

---

## Guias e Tutoriais Disponíveis

| Documento | Descrição |
| :--- | :--- |
| [tutorial-uso-infra-eks-floci.md](tutorial-uso-infra-eks-floci.md) | Como obter o `kubeconfig`, testar todos os recursos das 5 stacks no Floci, usar o ECR local e verificar observabilidade |
| [tutorial-floci-aws-gcp-oci-terraform.md](tutorial-floci-aws-gcp-oci-terraform.md) | Provisionamento dos emuladores Floci (AWS, GCP e OCI) e integração com Terraform |
| [guia-agentes-skills-antigravity-cli.md](guia-agentes-skills-antigravity-cli.md) | Arquitetura e criação de agentes, rules e skills no Antigravity CLI |
| [tutorial-aws-mcp-antigravity-cli.md](tutorial-aws-mcp-antigravity-cli.md) | Configuração e uso do AWS MCP Server no Antigravity CLI |
| [tutorial-terraform-mcp-antigravity-cli.md](tutorial-terraform-mcp-antigravity-cli.md) | Configuração e uso do Terraform MCP Server no Antigravity CLI |
| [tutorial-github-mcp-antigravity-cli.md](tutorial-github-mcp-antigravity-cli.md) | Configuração e uso do GitHub MCP Server no Antigravity CLI |
| [boas-praticas-iam-aws-mcp.md](boas-praticas-iam-aws-mcp.md) | Boas práticas de segurança e menor privilégio IAM para uso com AWS MCP |
| [docs/adrs/ADR-001-eks-platform-architecture.md](docs/adrs/ADR-001-eks-platform-architecture.md) | Decisão arquitetural completa (ADR) da plataforma Amazon EKS |

---

## Contribuição e Licença

Este é um repositório aberto voltado para compartilhamento de conhecimento em DevOps, Cloud e Engenharia Assistida por IA. Sinta-se à vontade para abrir *Issues* ou *Pull Requests* seguindo o fluxo GitFlow e Conventional Commits documentados em [`.agents/rules/gitflow-ci-delivery.md`](.agents/rules/gitflow-ci-delivery.md).
