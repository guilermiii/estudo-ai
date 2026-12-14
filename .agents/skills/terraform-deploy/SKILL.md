---
name: terraform-deploy
description: >-
  Executa o deploy automatizado de múltiplas stacks Terraform seguindo o fluxo
  fmt -> validate -> plan (exibindo o plano completo) -> apply com auto-approve.
  Use sempre que o usuário pedir para fazer deploy de stacks Terraform, seja de
  uma stack específica (ex.: networking) ou de todas as stacks do projeto,
  ignorando sempre a stack de remote backend.
---

# Terraform Deploy (Multi-Stack)

Runbook para validação, planejamento e deploy de uma ou múltiplas stacks Terraform neste repositório.

## Regras Obrigatórias

1. **Exclusão permanente do Remote Backend:** **SEMPRE ignore** qualquer stack de remote backend caso exista (ex.: diretórios contendo `remote-backend`, `remote_backend`, `tf-backend`, `tfstate` ou `backend`). Nunca execute `plan` ou `apply` sobre ela; apenas registre no resumo final que ela foi ignorada.
2. **Parametrização de Stack:**
   - **Com parâmetro** (ex.: `stack=networking` ou o usuário pediu deploy da stack `networking`): execute o pipeline **somente** na stack informada (desde que não seja a stack de remote backend).
   - **Sem parâmetro:** descubra e execute o pipeline em **todas** as stacks Terraform elegíveis do repositório (excluindo `remote-backend` e diretórios de módulos reutilizáveis como `modules/`).
3. **Ordem de Execução (Multi-Stack):** ao fazer deploy de todas as stacks, execute `networking` primeiro (caso exista), seguida pelas demais stacks em ordem de dependência ou alfabética.
4. **Arquivos `.tfvars`:** caso o usuário informe um ambiente (ex.: `dev`, `prod`) ou exista `<ambiente>.tfvars` / `terraform.tfvars` na stack, passe `-var-file=<arquivo>.tfvars` no `plan`.

---

## Passo a Passo

### 1. Descobrir e Filtrar as Stacks Alvo

Identifique os diretórios de stack que contêm arquivos `*.tf` (ex.: em `stacks/*`, `infra/*`, `terraform/*` ou subdiretórios na raiz):

- **Ignore sempre:**
  - Qualquer diretório de remote backend (`*remote-backend*`, `*remote_backend*`, `*backend*`, `*tfstate*`).
  - Diretórios internos do Terraform (`.terraform/`) e bibliotecas de módulos (`modules/`).
- Se o usuário parametrizou uma stack (ex.: `networking`):
  - Localize o diretório correspondente (ex.: `stacks/networking` ou `networking/`).
  - Se o diretório não existir, informe o erro e interrompa a execução.
  - Se o parâmetro apontar para a stack de remote backend, recuse a execução explicando que ela é sempre ignorada por política da skill.
- Se nenhuma stack foi parametrizada:
  - Liste todas as stacks elegíveis descobertas e ordene colocando `networking` primeiro (se existir).

### 2. Executar o Pipeline em Cada Stack Selecionada

Para cada stack alvo, execute os comandos **estritamente nesta ordem** dentro do diretório da stack (interrompa imediatamente em caso de erro):

1. **Formatação (`terraform fmt`):**
   ```bash
   terraform fmt -recursive
   ```
2. **Inicialização (`terraform init` — pré-requisito do `validate`):**
   ```bash
   terraform init -input=false
   ```
3. **Validação (`terraform validate`):**
   ```bash
   terraform validate
   ```
4. **Planejamento (`terraform plan`) e Impressão do Plano:**
   ```bash
   # Sem var-file específico:
   terraform plan -input=false -no-color -out=tfplan

   # Ou com var-file (quando aplicável):
   terraform plan -input=false -no-color -var-file="<ambiente>.tfvars" -out=tfplan
   ```
   - **Obrigatório:** exiba (printe) na resposta o resultado completo do `terraform plan` gerado para a stack antes de reportar o resultado do `apply`, destacando os recursos a serem criados, alterados ou destruídos.
5. **Aplicação (`terraform apply` com `-auto-approve`):**
   ```bash
   terraform apply -input=false -auto-approve tfplan
   ```
   - Após o `apply`, remova o arquivo temporário `tfplan`:
     ```bash
     rm -f tfplan
     ```

### 3. Tratamento de Erros (Fail-Fast)

- Se `terraform fmt`, `terraform init`, `terraform validate` ou `terraform plan` falhar em qualquer stack:
  - **Não** execute o `terraform apply` dessa stack.
  - Em deploys multi-stack, interrompa a execução das stacks subsequentes para evitar falhas em cascata.
  - Reporte o erro exato e a stack onde ocorreu.

### 4. Relatório Final

Ao concluir, apresente:
1. O **plan completo** de cada stack executada.
2. Uma tabela resumo com o status final de todas as stacks encontradas:

| Stack | Status | Observação |
| :--- | :--- | :--- |
| `remote-backend` | Ignorada | Excluída automaticamente por política da skill |
| `networking` | Aplicada | `X to add, Y to change, Z to destroy` |
| `<outra-stack>` | Aplicada / Falhou | Detalhes relevantes |
