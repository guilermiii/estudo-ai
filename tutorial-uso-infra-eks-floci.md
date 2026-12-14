# Tutorial: Como Utilizar, Testar e Validar a Infraestrutura EKS no Floci

Este guia mostra como interagir na prática com toda a infraestrutura provisionada pelas 5 stacks Terraform em `infra/` rodando localmente no **Floci** (`http://localhost:4566`), incluindo obtenção do `kubeconfig`, validação dos recursos AWS emulados, uso do ECR local, deploy de workloads e verificação de observabilidade.

---

## 1. Pré-requisitos e Variáveis de Ambiente

Certifique-se de que o Floci está em execução na porta `4566` e que o seu shell aponta o AWS CLI para o emulador local:

```bash
export AWS_ENDPOINT_URL="http://localhost:4566"
export AWS_DEFAULT_REGION="us-east-1"
export AWS_ACCESS_KEY_ID="test"
export AWS_SECRET_ACCESS_KEY="test"
```

Verifique rapidamente a saúde do Floci e os states salvos no bucket S3 local:

```bash
curl -s http://localhost:4566/_floci/health | jq '{status, version}'
aws s3 ls s3://eks-platform-terraform-state --recursive
```

Saída esperada dos states Terraform:

```text
01-networking/terraform.tfstate
02-security-edge/terraform.tfstate
03-eks-cluster/terraform.tfstate
04-eks-addons/terraform.tfstate
05-observability/terraform.tfstate
```

---

## 2. Como Pegar o `kubeconfig` e Acessar o Cluster EKS

> **Importante (particularidade do Floci):** o token-webhook do EKS no Floci **rejeita deliberadamente** o par público `test`/`test` por motivos de segurança (já que o webhook concede `cluster-admin`). Por isso, a stack `03-eks-cluster` provisiona o usuário IAM `eks-platform-prod-eks-admin` com uma Access Key dedicada.

### Passo 1: Exportar as credenciais do usuário `eks-admin`

```bash
export EKS_ADMIN_ACCESS_KEY_ID=$(terraform -chdir=infra/03-eks-cluster output -raw eks_admin_access_key_id)
export EKS_ADMIN_SECRET_ACCESS_KEY=$(terraform -chdir=infra/03-eks-cluster output -raw eks_admin_secret_access_key)
```

### Passo 2: Gerar o arquivo `kubeconfig`

Você pode salvar em um arquivo isolado (recomendado para não misturar com seus contextos reais em `~/.kube/config`):

```bash
AWS_ACCESS_KEY_ID="$EKS_ADMIN_ACCESS_KEY_ID" \
AWS_SECRET_ACCESS_KEY="$EKS_ADMIN_SECRET_ACCESS_KEY" \
aws eks update-kubeconfig \
  --name eks-platform-prod \
  --region us-east-1 \
  --kubeconfig ~/.kube/floci-eks-config
```

### Passo 3: Testar o acesso com `kubectl` e `helm`

Exporte o `KUBECONFIG` e as credenciais do `eks-admin` na sessão atual:

```bash
export KUBECONFIG=~/.kube/floci-eks-config
export AWS_ACCESS_KEY_ID="$EKS_ADMIN_ACCESS_KEY_ID"
export AWS_SECRET_ACCESS_KEY="$EKS_ADMIN_SECRET_ACCESS_KEY"

kubectl get nodes -o wide
kubectl get pods -A
helm list -A
```

> **Dica:** se você quiser manter `test`/`test` no shell principal, pode gravar `AWS_ACCESS_KEY_ID` e `AWS_SECRET_ACCESS_KEY` diretamente no bloco `users[].user.exec.env` do `~/.kube/floci-eks-config`, ou passar as variáveis apenas antes de `kubectl`/`helm`.

### O que esperar dos pods no cluster local

| Namespace | Pod | Status esperado no Floci | Observação |
| :--- | :--- | :--- | :--- |
| `kube-system` | `coredns-*` | `Running` | DNS interno do cluster |
| `kube-system` | `metrics-server-*` | `Running` | Embutido no k3s do Floci |
| `kube-system` | `aws-load-balancer-controller-*` | `Running` | 2 réplicas instaladas via Helm |
| `kube-system` | `external-dns-*` | `Running` | Instalado via Helm |
| `monitoring` | `prometheus-node-exporter-*` | `Running` | Expõe métricas do nó na porta `9100` |
| `kube-system` | `karpenter-*` | `CrashLoopBackOff` / `Pending` | Esperado localmente: 1 réplica fica `Pending` por anti-affinity (cluster local tem 1 nó) e a outra tenta validar credenciais IRSA/EC2 reais |

---

## 3. Como Testar os Recursos Provisionados por Stack

### 3.1. Stack `01-networking` (VPC, Subnets, NAT, IGW, Route Tables)

```bash
# Listar VPC
aws ec2 describe-vpcs \
  --filters "Name=tag:Name,Values=eks-platform-prod-vpc" \
  --query "Vpcs[].{VpcId:VpcId,Cidr:CidrBlock,State:State}" \
  --output table

# Listar Subnets públicas e privadas
aws ec2 describe-subnets \
  --filters "Name=tag:Stack,Values=01-networking" \
  --query "Subnets[].{SubnetId:SubnetId,AZ:AvailabilityZone,Cidr:CidrBlock,Name:Tags[?Key=='Name']|[0].Value}" \
  --output table

# Listar NAT Gateways e EIPs
aws ec2 describe-nat-gateways \
  --query "NatGateways[].{Id:NatGatewayId,State:State,Subnet:SubnetId,PublicIp:NatGatewayAddresses[0].PublicIp}" \
  --output table

# Listar Internet Gateway e Route Tables
aws ec2 describe-internet-gateways --output table
aws ec2 describe-route-tables --filters "Name=tag:Stack,Values=01-networking" \
  --query "RouteTables[].{RouteTableId:RouteTableId,Name:Tags[?Key=='Name']|[0].Value}" \
  --output table
```

### 3.2. Stack `02-security-edge` (Route 53, ACM, WAFv2)

```bash
# Hosted Zone no Route 53
ZONE_ID=$(terraform -chdir=infra/02-security-edge output -raw route53_zone_id)
aws route53 list-hosted-zones --output table
aws route53 list-resource-record-sets --hosted-zone-id "$ZONE_ID" --output table

# Certificado ACM e status de validação DNS
CERT_ARN=$(terraform -chdir=infra/02-security-edge output -raw acm_certificate_arn)
aws acm describe-certificate \
  --certificate-arn "$CERT_ARN" \
  --query "Certificate.{Domain:DomainName,Status:Status,SANs:SubjectAlternativeNames}" \
  --output json

# WAFv2 Web ACL e configuração de logging
aws wafv2 list-web-acls --scope REGIONAL --output table
WAF_ARN=$(terraform -chdir=infra/02-security-edge output -raw wafv2_web_acl_arn)
aws wafv2 get-logging-configuration --resource-arn "$WAF_ARN"
```

### 3.3. Stack `03-eks-cluster` (EKS, Node Group, Access Entries, OIDC e ECR)

```bash
# Detalhes do cluster EKS
aws eks describe-cluster \
  --name eks-platform-prod \
  --query "cluster.{Name:name,Status:status,Version:version,Endpoint:endpoint}" \
  --output table

# Node groups e Access Entries
aws eks list-nodegroups --cluster-name eks-platform-prod
aws eks list-access-entries --cluster-name eks-platform-prod

# OIDC Provider no IAM
aws iam list-open-id-connect-providers

# Repositórios ECR
aws ecr describe-repositories \
  --query "repositories[].{Name:repositoryName,Uri:repositoryUri,Mutability:imageTagMutability}" \
  --output table
```

#### Testando `docker push` no ECR local do Floci

O Floci sobe um registry Docker real (`floci-aws-ecr-registry`) por trás do endpoint do ECR. Você pode testar o envio de uma imagem para o repositório `site-portifolio`:

```bash
ECR_URL=$(terraform -chdir=infra/03-eks-cluster output -json ecr_repository_urls | jq -r '.site_portifolio')
echo "ECR URL: $ECR_URL"

# Autenticar no ECR local
aws ecr get-login-password --region us-east-1 \
  | docker login --username AWS --password-stdin "${ECR_URL%/*}"

# Exemplo: enviar uma imagem de teste (ou fazer build de apps/site-portifolio)
docker pull alpine:3.21
docker tag alpine:3.21 "${ECR_URL}:test-1"
docker push "${ECR_URL}:test-1"

# Conferir imagens armazenadas no ECR do Floci
aws ecr list-images --repository-name site-portifolio --output table
```

### 3.4. Stack `04-eks-addons` (EKS Add-ons, SQS, EventBridge, IRSA e Helm)

```bash
# EKS Managed Add-ons instalados
aws eks list-addons --cluster-name eks-platform-prod
aws eks describe-addon --cluster-name eks-platform-prod --addon-name vpc-cni --query "addon.{Name:addonName,Version:addonVersion,Status:status}"
aws eks describe-addon --cluster-name eks-platform-prod --addon-name aws-ebs-csi-driver --query "addon.{Name:addonName,Version:addonVersion,Status:status}"
aws eks describe-addon --cluster-name eks-platform-prod --addon-name amazon-cloudwatch-observability --query "addon.{Name:addonName,Version:addonVersion,Status:status}"

# Fila SQS de interrupção do Karpenter
aws sqs list-queues

# Regras do EventBridge que alimentam a fila do Karpenter
aws events list-rules --name-prefix eks-platform-prod-karpenter --output table

# Roles IRSA criadas
aws iam list-roles \
  --query "Roles[?contains(RoleName, 'eks-platform-prod')].RoleName" \
  --output table

# Releases Helm no cluster Kubernetes
helm list -A
```

---

## 4. Como Verificar a Observabilidade

### 4.1. Métricas de CPU e Memória no Cluster (`metrics-server`)

Como o k3s local do Floci já executa o `metrics-server`, você pode consultar o consumo de recursos diretamente via `kubectl`:

```bash
kubectl top nodes
kubectl top pods -A
```

### 4.2. Métricas de Infraestrutura (`prometheus-node-exporter`)

O `prometheus-node-exporter` está rodando no namespace `monitoring`. Para inspecionar as métricas no formato Prometheus diretamente no navegador ou via `curl`:

```bash
# Abrir port-forward para o service do node-exporter
kubectl -n monitoring port-forward svc/prometheus-node-exporter 9100:9100
```

Em outro terminal:

```bash
curl -s http://localhost:9100/metrics | grep -E '^node_(cpu|memory|filesystem)' | head -n 25
```

> **Integração com Prometheus local:** se você já tiver um Prometheus rodando na sua máquina, basta apontar um `scrape_config` para `localhost:9100` (enquanto o `port-forward` estiver ativo) ou usar o service `prometheus-node-exporter.monitoring.svc.cluster.local:9100` dentro do cluster.

### 4.3. Logs no CloudWatch Logs (Floci)

Verifique os Log Groups criados pelas stacks `02-security-edge` (WAF) e `03-eks-cluster` (control plane do EKS):

```bash
aws logs describe-log-groups \
  --query "logGroups[].{Name:logGroupName,RetentionDays:retentionInDays}" \
  --output table
```

Você também pode acompanhar os logs do próprio container do EKS no Docker:

```bash
docker logs -f floci-aws-eks-eks-platform-prod --tail 50
```

### 4.4. Stack `05-observability` (IAM do Grafana, AMP e AMG)

Verifique a IAM Role e a policy de leitura do CloudWatch provisionadas para o Amazon Managed Grafana:

```bash
aws iam get-role --role-name eks-platform-prod-amg-role --query "Role.{Name:RoleName,Arn:Arn}"
aws iam list-role-policies --role-name eks-platform-prod-amg-role
```

> **Sobre AMP e AMG no Floci 2.6.0:** os recursos `aws_prometheus_workspace`, `aws_prometheus_scraper` e `aws_grafana_workspace` ficam desabilitados por padrão em `infra/05-observability/terraform.tfvars` (`amp.enabled = false` e `amg.enabled = false`), pois o Floci 2.6.0 ainda não implementa `amp:DescribeLoggingConfiguration`, `amp:CreateScraper` nem o serviço `grafana`. Quando for provisionar na **AWS real**, basta alterar ambos para `true` no `terraform.tfvars`.

---

## 5. Testando um Workload Real no Cluster EKS do Floci

Você pode aplicar os manifests já existentes no repositório (como `k8s/sample-app` ou `k8s/site-portifolio`) diretamente no cluster EKS do Floci:

```bash
# Exemplo com o sample-app
kubectl apply -f k8s/sample-app/
kubectl get deploy,svc,pdb,ingress -o wide
kubectl get pods -l app.kubernetes.io/name=sample-app

# Exemplo com o site-portifolio (via Kustomize)
kubectl apply -k k8s/site-portifolio/
kubectl -n site-portifolio get all
```

Para acessar a aplicação localmente via `port-forward` (sem precisar de um ALB real da AWS):

```bash
kubectl -n site-portifolio port-forward svc/site-portifolio 8080:80
# Acesse http://localhost:8080 no navegador ou via curl:
curl -I http://localhost:8080
```

---

## 6. Reaplicando ou Destruindo a Infraestrutura

### Reaplicar (ordem crescente de dependência)

```bash
for stack in 01-networking 02-security-edge 03-eks-cluster 04-eks-addons 05-observability; do
  echo "=== Aplicando $stack ==="
  (cd "infra/$stack" && terraform init -input=false && terraform apply -auto-approve -var-file="terraform.tfvars")
done
```

### Destruir tudo (ordem reversa de dependência)

```bash
for stack in 05-observability 04-eks-addons 03-eks-cluster 02-security-edge 01-networking; do
  echo "=== Destruindo $stack ==="
  (cd "infra/$stack" && terraform destroy -auto-approve -var-file="terraform.tfvars")
done
```

> **Nota:** o estado do Floci em container sem `--persist` é efêmero. Se você reiniciar ou recriar o container do Floci sem volume persistente, será necessário recriar o bucket `eks-platform-terraform-state` (`aws s3 mb s3://eks-platform-terraform-state`) antes de rodar o Terraform novamente.
