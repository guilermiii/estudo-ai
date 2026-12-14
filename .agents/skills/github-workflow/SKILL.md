---
name: github-workflow
description: >-
  Gerencia o fluxo Git/GitHub seguindo boas práticas de mercado para GitFlow
  (branches main, develop, feature/*, release/*, hotfix/*, Conventional Commits,
  higiene de .gitignore, revisão pré-commit, Pull Requests e tags SemVer).
  Use sempre que o usuário pedir para commitar, fazer push, abrir PR, criar
  branches ou organizar o fluxo GitFlow do repositório.
---

# GitHub Workflow (GitFlow Best Practices)

Runbook para padronizar versionamento, branches, commits, Pull Requests e releases no GitHub seguindo **GitFlow** e **Conventional Commits**.

---

## 1. Modelo de Branches (GitFlow)

| Branch | Origem | Merge Destino | Propósito |
| :--- | :--- | :--- | :--- |
| **`main`** | — | — | Código estável em produção. Toda entrega recebe tag SemVer (`vX.Y.Z`). **Nunca** fazer commit direto em produção (exceto bootstrap inicial). |
| **`develop`** | `main` | `main` (via `release/*`) | Branch de integração contínua para a próxima release. |
| **`feature/<escopo-curto>`** | `develop` | `develop` | Desenvolvimento de novas funcionalidades, stacks, skills, rules ou documentação. |
| **`release/<vX.Y.Z>`** | `develop` | `main` e `develop` | Preparação de release (bump de versão, changelog, ajustes finais sem novas features). |
| **`hotfix/<escopo-curto>`** | `main` | `main` e `develop` | Correção emergencial de bug em produção. |

- **Nomenclatura:** sempre `kebab-case`, minúsculas, descritiva (ex.: `feature/eks-platform-infra`, `hotfix/fix-waf-logging`).
- **Bootstrap:** se o repositório ainda não possuir `develop`, crie `develop` a partir de `main` e abra a `feature/*` a partir de `develop`.

---

## 2. Padrão de Commits (Conventional Commits)

Todo commit deve seguir o formato:

```text
<tipo>(<escopo>): <descrição imperativa e concisa>

[corpo opcional explicando o porquê da mudança]
```

Tipos aceitos:
- `feat`: nova funcionalidade, stack de infra, skill ou recurso
- `fix`: correção de bug
- `docs`: documentação, tutoriais, ADRs
- `chore`: manutenção, `.gitignore`, configurações, rules
- `refactor`: refatoração sem alterar comportamento
- `ci`: pipelines CI/CD e automações GitHub Actions
- `test`: testes automatizados

**Regras de Commit:**
1. **Commits atômicos e coesos:** agrupe arquivos por domínio lógico (ex.: rules/skills, docs/tutoriais, stacks Terraform, manifestos Kubernetes) em vez de um único commit genérico `"update"`.
2. **Proibido commitar artefatos gerados ou segredos:** verifique sempre `.gitignore` antes de `git add`. Nunca commite `.terraform/`, `*.tfstate*`, `tfplan`, `.env*`, chaves privadas (`*.pem`, `*.key`), `node_modules/` ou credenciais.
3. **Nunca force-push (`--force`) em `main` ou `develop`.** Em branches de feature pessoais, prefira `--force-with-lease` somente se estritamente necessário.

---

## 3. Passo a Passo de Execução

### Passo 1: Auditoria Pré-Commit
1. Verifique o estado do repositório:
   ```bash
   git status
   git branch -a
   git remote -v
   ```
2. Garanta que existe um `.gitignore` adequado (ignorando `.terraform/`, `*.tfstate*`, `*.tfplan`, `.env*`, `*.pem`, etc.) e que nenhum segredo ou binário indesejado está sendo rastreado.

### Passo 2: Posicionamento de Branch (GitFlow)
- Se já estiver em uma branch `feature/*`, `release/*` ou `hotfix/*` adequada, continue nela.
- Se estiver diretamente em `main` ou `develop` com novas alterações:
  1. Garanta que `develop` exista (crie `git branch develop` a partir de `main` se ainda não existir).
  2. Crie uma branch descritiva `feature/<nome>` a partir de `develop` (ou `hotfix/<nome>` a partir de `main` para correções críticas).

### Passo 3: Commits Atômicos (Conventional Commits)
1. Adicione arquivos por grupo lógico (`git add <caminhos>`).
2. Revise `git diff --cached --stat` antes de commitar.
3. Execute `git commit -m "<tipo>(<escopo>): <mensagem>"`.

### Passo 4: Push e Integração no GitHub
1. Faça push da branch atual com tracking upstream:
   ```bash
   git push -u origin <branch-atual>
   ```
2. Caso o repositório tenha `develop` recém-criada localmente, faça push dela também (`git push -u origin develop`).
3. **Integração via Pull Request (padrão GitFlow):**
   - Para integrar `feature/*` → `develop` (ou `release/*` / `hotfix/*` → `main`), abra um Pull Request no GitHub (via `gh pr create` ou MCP GitHub `create_pull_request`) com título Conventional Commit, resumo claro das mudanças e checklist de validação.
   - Se o usuário solicitar explicitamente atualizar `main` diretamente em repositório pessoal/estudo sem PR, integre via merge `--no-ff` preservando histórico GitFlow ou informe o PR criado para merge.

### Passo 5: Versionamento (Releases)
- Ao finalizar uma `release/vX.Y.Z` ou `hotfix/vX.Y.Z` em `main`:
  - Crie tag anotada SemVer: `git tag -a vX.Y.Z -m "Release vX.Y.Z"`
  - Envie a tag: `git push origin vX.Y.Z`
  - Faça *back-merge* de `main` para `develop`.

---

## 4. Checklist Final Antes de Reportar ao Usuário

- [ ] `.gitignore` protege `.terraform/`, estados, segredos e arquivos temporários.
- [ ] Commits seguem **Conventional Commits** e são atômicos.
- [ ] Branch segue nomenclatura **GitFlow** (`feature/*`, `develop`, `main`).
- [ ] `git status` limpo (`working tree clean`).
- [ ] `git push` concluído com sucesso no remoto `origin`.
