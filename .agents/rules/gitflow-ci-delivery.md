---
trigger: always_on
description: "Obriga o fluxo GitFlow completo ao concluir qualquer alteração no repositório: branch feature/hotfix, Conventional Commits, push, Pull Request no GitHub, verificação obrigatória de CI e merge em develop/main somente se o CI passar."
---

# Regra de Entrega GitFlow com Gate de CI

Toda alteração realizada neste repositório (código, infraestrutura, manifestos, skills, rules ou documentação) deve ser entregue seguindo o fluxo **GitFlow + Pull Request + CI** descrito abaixo, salvo se o usuário solicitar explicitamente para manter as mudanças apenas localmente.

---

## 1. Fluxo Obrigatório de Entrega

1. **Nunca commitar diretamente em `main` ou `develop`:**
   - Crie uma branch `feature/<escopo-curto>` a partir de `develop` para novas funcionalidades, ajustes, skills, rules ou documentação.
   - Crie uma branch `hotfix/<escopo-curto>` a partir de `main` apenas para correções emergenciais em produção.
   - Use sempre nomenclatura em `kebab-case` e minúsculas.

2. **Commits Atômicos (Conventional Commits) e Higiene:**
   - Agrupe alterações por domínio lógico usando Conventional Commits (`feat`, `fix`, `docs`, `chore`, `refactor`, `ci`, `test`).
   - Antes de commitar, confirme que `.gitignore` bloqueia artefatos gerados e segredos (`.terraform/`, `*.tfstate*`, `tfplan`, `.env*`, `*.pem`, `*.key`, `node_modules/`).
   - Nunca faça `--force` push em `main` ou `develop`.

3. **Push e Pull Request no GitHub:**
   - Envie a branch para o remoto: `git push -u origin <branch>`.
   - Abra um Pull Request no GitHub (via `gh pr create` ou MCP GitHub `create_pull_request`) com título no padrão Conventional Commit e resumo das mudanças:
     - `feature/*` → `develop`
     - `develop` (ou `release/vX.Y.Z`) → `main`
     - `hotfix/*` → `main` (seguido de back-merge em `develop`)

4. **Verificação Obrigatória de CI antes do Merge:**
   - Acompanhe os checks/workflows do GitHub Actions no Pull Request antes de executar qualquer merge.
   - **Só faça merge na `main` se todos os checks do CI passarem** (ou quando nenhum check for acionado pelos filtros de path do workflow, após confirmação explícita do status do PR).
   - **Se o CI falhar:** **não** faça merge. Analise os logs da falha, corrija na branch do PR, faça novo commit + push e aguarde o CI ficar verde antes de mergear.

5. **Pós-Merge e Sincronização:**
   - Após o merge em `main`, sincronize a branch local (`git checkout main && git pull`), faça *back-merge* em `develop` quando necessário e crie tag anotada SemVer (`vX.Y.Z`) para releases.
   - Deixe o working tree limpo (`git status` sem pendências) ao finalizar a entrega.

---

## 2. Referência Complementar

Para detalhes operacionais de comandos Git, templates de commit e checklist completo, siga também a skill [github-workflow](../skills/github-workflow/SKILL.md).
