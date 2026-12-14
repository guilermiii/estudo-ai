---
trigger: model_decision
description: "Convenções de nomenclatura, organização de arquivos (*.tf), variáveis estruturadas com tfvars, recursos e outputs em Terraform. Aplique sempre ao criar, editar ou revisar código Terraform."
---

# Convenções de Nomenclatura Terraform

Baseado em [Terraform Best Practices — Naming Conventions](https://www.terraform-best-practices.com/naming), adaptado com os padrões específicos deste projeto.

---

## 1. Convenções Gerais

> **Nota:** Recursos nos provedores de nuvem possuem restrições próprias de nomenclatura (por exemplo, camelCase ou proibição de hífens). As regras abaixo aplicam-se aos **identificadores Terraform**.

1. Use `_` (**underscore**) em vez de `-` (**hífen**) em todos os identificadores Terraform (nomes de `resource`, `data`, `variable`, `local`, `output`, `module`).
2. Prefira sempre **letras minúsculas e números** (mesmo que UTF-8 seja suportado).

---

## 2. Nomenclatura de Arquivos (`*.tf` e `*.tfvars`)

Ao criar arquivos `.tf` de recursos, organize-os por domínio usando o padrão `<dominio>.tf` e `<dominio>.<sub-recurso>.tf` (com hífen no sub-recurso):

- **Arquivo principal do domínio:** `vpc.tf`, `eks.tf`, `rds.tf`
- **Sub-recursos do domínio:** `vpc.public-subnets.tf`, `vpc.private-route-table.tf`, `vpc.nat-gateway.tf`
- **Arquivos auxiliares padrão:** `variables.tf`, `outputs.tf`, `providers.tf`, `versions.tf`, `locals.tf`
- **Arquivos de valores:** `terraform.tfvars` ou `<ambiente>.tfvars` (ex.: `dev.tfvars`, `prod.tfvars`)

---

## 3. Recursos (`resource`) e Data Sources (`data`)

1. **Não repita o tipo do recurso no nome** (nem parcial, nem totalmente):

```hcl
# Correto
resource "aws_route_table" "public" {}

# Incorreto
resource "aws_route_table" "public_route_table" {}
resource "aws_route_table" "public_aws_route_table" {}
```

2. **Use `this`** quando não houver um nome mais descritivo/geral ou quando o módulo criar apenas um único recurso daquele tipo (ex.: um único `aws_nat_gateway` usa `this`; múltiplos `aws_route_table` usam nomes descritivos como `public`, `private`, `database`).
3. **Sempre use substantivos no singular** para nomes de `resource` e `data`.
4. **Use `-` (hífen) dentro de valores de argumentos** e em locais expostos a humanos (ex.: nomes DNS, identificadores RDS, tags `Name`).
5. **Posicione `count` / `for_each` como o primeiro argumento** no topo do bloco, separado por uma linha em branco dos demais argumentos.
6. **Posicione `tags`** (quando suportado) como o último argumento real, seguido por `depends_on` e `lifecycle` (quando necessários), todos separados por uma única linha em branco.
7. **Prefira expressões booleanas em `count` / `for_each`** em vez de `length(...)` ou outras expressões indiretas.

### Exemplo de `resource`

```hcl
resource "aws_nat_gateway" "this" {
  count = var.vpc.create_nat_gateway ? 1 : 0

  allocation_id = aws_eip.this[0].id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "${var.project.name}-nat-gateway"
  }

  depends_on = [aws_internet_gateway.this]

  lifecycle {
    create_before_destroy = true
  }
}
```

---

## 4. Variáveis (`variable`) e `*.tfvars`

1. **Evite variáveis standalone:** sempre que possível, agrupe configurações relacionadas em variáveis estruturadas com atributos (`object({...})` ou `map(object({...}))`), em vez de declarar múltiplas variáveis soltas.
2. **Use `*.tfvars` e não `default`:** não defina `default` dentro dos blocos `variable`. Todos os valores concretos devem ser fornecidos explicitamente via arquivos `*.tfvars` (ex.: `terraform.tfvars`, `dev.tfvars`, `prod.tfvars`).
3. **Sempre inclua `description`** em todas as variáveis, mesmo quando parecer óbvio. Reaproveite nomenclaturas e descrições da seção *Argument Reference* da documentação oficial do provider quando aplicável.
4. **Ordem das chaves no bloco `variable`:** `description`, `type`, `nullable` (quando aplicável), `validation` (quando necessário).
5. **Use plural** no nome de variáveis ou atributos cujo tipo seja `list(...)`, `set(...)` ou `map(...)`.
6. **Evite duplas negações:** prefira nomes positivos (ex.: `encryption_enabled` em vez de `encryption_disabled`).
7. **Defina `nullable = false`** para variáveis que nunca devem receber `null`.
8. **Use `tomap(...)`** quando precisar garantir que `{}` seja tratado explicitamente como `map` e não `object`.
9. **Validações (`validation`):** use com critério, considerando limitações de versão (em versões anteriores ao Terraform 1.9 não é possível referenciar outras variáveis ou fazer lookups dentro de `validation`).

### Exemplo de `variables.tf` e `terraform.tfvars`

```hcl
# variables.tf
variable "vpc" {
  description = "Configurações de rede da VPC e suas subnets"
  type = object({
    name               = string
    cidr_block         = string
    enable_dns_support = bool
    create_nat_gateway = bool
    public_subnets     = list(string)
    private_subnets    = list(string)
  })
  nullable = false
}
```

```hcl
# terraform.tfvars
vpc = {
  name               = "app-prod-vpc"
  cidr_block         = "10.0.0.0/16"
  enable_dns_support = true
  create_nat_gateway = true
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets    = ["10.0.10.0/24", "10.0.20.0/24"]
}
```

---

## 5. Outputs (`output`)

Torne os outputs consistentes e autoexplicativos fora do escopo do módulo:

1. **Estrutura recomendada:** `{name}_{type}_{attribute}`
   - `{name}`: nome do `resource` ou `data` (ex.: `private` para `data "aws_subnet" "private"`).
   - `{type}`: tipo do `resource` ou `data` **sem** o prefixo do provider (ex.: `subnet`, `vpc_endpoint_policy`).
   - `{attribute}`: atributo retornado pelo output (ex.: `id`, `arn`, `endpoint`).
2. **Omita o prefixo `this`** quando o output combinar valores interpolados ou múltiplos recursos do mesmo tipo (ex.: `security_group_id` em vez de `this_security_group_id`).
3. **Use plural** quando o valor retornado for uma lista (ex.: `rds_cluster_instance_endpoints`).
4. **Sempre inclua `description`** em todos os outputs.
5. **Evite `sensitive = true`** a menos que você controle integralmente o uso desse output em todos os módulos consumidores.
6. **Prefira `try()`** em vez do padrão legado `element(concat(...))`.

### Exemplos de `outputs.tf`

```hcl
output "security_group_id" {
  description = "ID do security group"
  value       = try(aws_security_group.this[0].id, aws_security_group.name_prefix[0].id, "")
}

output "rds_cluster_instance_endpoints" {
  description = "Lista de todos os endpoints das instâncias do cluster RDS"
  value       = aws_rds_cluster_instance.this[*].endpoint
}
```
