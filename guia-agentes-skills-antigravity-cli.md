# Guia Completo: Criando Agentes, Skills e Customizações no Antigravity CLI (`agy`)

Este guia ensina como criar **agentes customizados** no **Antigravity CLI (`agy`)**, aplicar **boas práticas para escrever Skills de alta qualidade** e dominar os demais recursos essenciais da plataforma (**Rules**, **Hooks**, **Plugins**, **Sandbox** e **gestão de sessões**).

---

## 1. Visão Geral: Quando usar cada tipo de customização?

Antes de criar um agente ou uma skill, escolha o mecanismo certo para o seu objetivo:

| Recurso | Onde fica | Carregamento | Quando usar |
| :--- | :--- | :--- | :--- |
| **Rules** | `AGENTS.md` / `GEMINI.md` | Sempre ativo no escopo do diretório (hierárquico) | Padrões de código, convenções do repositório, comandos de build/teste e restrições permanentes. |
| **Skills** | `.agents/skills/<nome>/SKILL.md` | Sob demanda (*Progressive Disclosure*) | Ensinar procedimentos passo a passo, *runbooks*, checklists e fluxos especializados ao agente. |
| **Custom Agents** | `.agents/agents/<nome>/agent.md` | Selecionável no `/agents` ou delegado via `invoke_subagent` | Criar personas especializadas com *system prompt*, modelo, ferramentas e permissões próprias. |
| **Hooks** | `.agents/hooks.json` | Eventos determinísticos do ciclo de vida | Rodar scripts antes/depois de ferramentas ou turnos (ex.: bloquear comandos perigosos, rodar linter). |
| **MCP Servers** | `mcp_config.json` | Integração de ferramentas externas | Conectar o agente a APIs e serviços externos (AWS, GitHub, Terraform, bancos de dados). |
| **Plugins** | `.agents/plugins/<nome>/plugin.json` | Pacote distribuível | Empacotar **Agents + Skills + Rules + Hooks + MCP** em uma única unidade compartilhável com o time. |

### Ordem de prioridade e precedência

Quando existem customizações com o mesmo nome em locais diferentes, a de maior prioridade vence (da maior para a menor):

1. **Workspace / Projeto** (`.agents/` ou `AGENTS.md` / `GEMINI.md` subindo do diretório atual até a raiz do repositório Git).
2. **Configurações declaradas no workspace** (`skills.json` / `plugins.json`).
3. **Configuração Global da máquina** (`~/.gemini/config/`).
4. **Customizações Built-in** (embutidas no Antigravity).
5. **Configurações declaradas globais**.

---

## 2. Criando Agentes Customizados no Antigravity CLI

No Antigravity CLI, agentes customizados são definidos em arquivos **Markdown (`.md`) com cabeçalho YAML (*frontmatter*)**. Eles podem atuar tanto como **agente principal** (selecionado no painel `/agents`) quanto como **subagente** (invocado em paralelo pelo agente principal via `invoke_subagent`).

### 2.1. Onde salvar seus agentes

| Escopo                  | Caminho aceito                                                                   | Quando escolher                                                                                  |
| :---------------------- | :------------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------- |
| **Workspace (Projeto)** | `.agents/agents/<nome>/agent.md` ou `.agents/agents/<nome>.md`                   | Agentes específicos de um repositório; podem ser versionados no Git e compartilhados com o time. |
| **Global (Máquina)**    | `~/.gemini/config/agents/<nome>/agent.md` ou `~/.gemini/config/agents/<nome>.md` | Agentes pessoais disponíveis em todos os seus projetos.                                          |
| **Plugin**              | `plugins/<plugin>/agents/`                                                       | Distribuição em pacote junto com skills, rules e MCPs.                                           |

> **Erro comum:** salvar o `agent.md` direto em `.agents/` ou `~/.gemini/config/` não funciona — o scanner procura especificamente dentro de `agents/`.

### 2.2. Estrutura do `agent.md` (Frontmatter YAML)

| Campo | Tipo | Padrão | Descrição |
| :--- | :--- | :--- | :--- |
| `name` | `string` | *(obrigatório)* | Identificador único (minúsculo, separado por hífens). |
| `description` | `string` | *(obrigatório)* | Explica ao planejador **o que o agente faz** e **quando delegar** tarefas para ele. |
| `tools` | `string[]` | `[]` | Lista explícita de ferramentas permitidas (ex.: `read_file`, `edit_file`, `write_file`, `run_command`). |
| `mainAgent` | `boolean` | `true` | Se `true`, aparece para seleção como agente principal no `/agents`. |
| `subagent` | `boolean` | `true` | Se `true`, pode ser invocado em background via `invoke_subagent`. |
| `model` | `string` | `inherit` | Camada de modelo: `inherit`, `flash` ou `pro`. |
| `commandExecutionPolicy` | `string` | `sandbox` | Política de execução de comandos: `off`, `auto`, `eager` ou `sandbox`. |
| `mcpServers` | `object[]` | `[]` | Servidores MCP dedicados para este agente. |
| `skills` / `plugins` | `string[]` | `[]` | Caminhos de skills (ex.: `skills/minha-skill`) ou plugins que o agente deve carregar. |

> **Atenção ao campo `tools`:** confira sempre a grafia exata dos nomes das ferramentas (como `read_file`, `edit_file`, `write_file`, `run_command`). Nomes inválidos ou inexistentes podem fazer o subagente travar durante a execução.

### 2.3. Exemplo prático: criando um agente revisor de segurança e IaC

Crie o diretório e o arquivo no seu workspace (ou em `~/.gemini/config/agents/` para uso global):

```bash
mkdir -p .agents/agents/security-reviewer
cat << 'EOF' > .agents/agents/security-reviewer/agent.md
---
name: security-reviewer
description: >-
  Especialista em revisão de segurança para código, Terraform e políticas IAM da AWS.
  Use para auditar PRs, módulos IaC ou arquivos de configuração em busca de vulnerabilidades,
  permissões excessivas e segredos expostos. Não use para refatoração geral de código.
tools:
  - read_file
  - run_command
mainAgent: true
subagent: true
model: pro
commandExecutionPolicy: sandbox
---

# System Prompt

Você é um engenheiro de AppSec e Cloud Security rigoroso. Seu foco é identificar riscos reais com precisão, sem gerar ruído com falsos positivos.

## Diretrizes de Auditoria

1. **Princípio do menor privilégio**: sinalize políticas IAM com `"Action": "*"` ou `"Resource": "*"` sem justificativa.
2. **Segredos e credenciais**: verifique chaves hardcoded, tokens, arquivos `.env` versionados e strings de conexão.
3. **Exposição de rede**: verifique Security Groups com `0.0.0.0/0`, buckets S3 públicos e ausência de criptografia em repouso/trânsito.
4. **Evidência concreta**: para cada achado, informe:
   - Severidade (`Crítica`, `Alta`, `Média`, `Baixa`)
   - Arquivo e linhas afetadas
   - Cenário de impacto
   - Correção exata sugerida

## Restrições

- Nunca modifique arquivos diretamente; apenas audite e proponha correções.
EOF
```

### 2.4. Agentes Built-in e Isolamento de Workspace

Além dos agentes customizados, o Antigravity traz subagentes nativos prontos:
- **`research`**: otimizado para leitura e exploração do codebase em sandbox *read-only*.
- **`browser`**: automação e inspeção de páginas web (no CLI, invoque via `/browser`).
- **`self`**: clone do agente principal, herdando as mesmas ferramentas e instruções.

Quando subagentes são disparados em paralelo, eles começam com **janela de contexto limpa** (não herdam o histórico do agente pai) e podem usar 3 modos de workspace:
- `inherit`: compartilha o mesmo diretório de trabalho do agente pai (ideal para leitores e verificadores).
- `branch`: cria uma *worktree* / clone Git isolado (ideal para edição paralela sem conflito).
- `share`: workspace isolado compartilhando armazenamento do repositório.

### 2.5. Gerenciando agentes no CLI (`/agents` e atalhos)

Digite `/agents` no terminal do `agy` para abrir o **Agent Manager**:

- **`↑` / `↓` e `Enter`**: seleciona um agente customizado em *Available Agents* ou abre o **Detail View** de um subagente em execução para ver pensamentos, chamadas de ferramentas e logs em tempo real.
- **`Esc`**: fecha o painel e aplica a troca de agente *(nota: trocar de agente no meio de uma conversa faz **fork** automático da sessão para preservar o histórico)*.
- **`K`**: encerra imediatamente (`Kill`) um subagente em execução (`running`).
- **`A` / `D`**: aprova ou nega solicitações de ferramentas pendentes diretamente na lista.
- **`Alt + J`**: *teleporta* direto para o próximo subagente que aguarda sua aprovação.
- **`Ctrl + K`**: aprovação rápida (*fast-path*) inline da ação pendente exibida acima do prompt.
- **Mensagem direta para subagente**: comece o prompt com `@` seguido do nome do subagente (ex.: `@research:API-Researcher Verifique também os testes`).

---

## 3. Boas Práticas para Criar uma Boa Skill (`SKILL.md`)

Skills seguem o padrão aberto [Agent Skills](https://agentskills.io) e funcionam como **manuais operacionais modulares** carregados sob demanda (*Progressive Disclosure*):

1. **Descoberta**: em todo turno, o agente vê apenas `name` e `description` das skills disponíveis.
2. **Ativação**: se a skill for relevante para o pedido (ou chamada via `/<nome-da-skill>`), o agente lê o `SKILL.md` completo.
3. **Execução**: o agente segue o protocolo e só abre arquivos extras em `references/` se realmente precisar.

### 3.1. Estrutura recomendada de diretórios

```text
.agents/skills/<nome-da-skill>/   # (ou ~/.gemini/config/skills/<nome-da-skill>/)
├── SKILL.md          # Obrigatório: frontmatter YAML + instruções concisas
├── references/       # Opcional: documentação extensa, tabelas, schemas (1 nível de profundidade)
├── scripts/          # Opcional: scripts executáveis que encapsulam comandos repetitivos
├── examples/         # Opcional: exemplos de entrada/saída de referência
└── resources/        # Opcional: templates e arquivos estáticos
```

### 3.2. Limites técnicos e orçamento de tokens (conheça para não ser truncado!)

| Limite | Valor | O que acontece se ultrapassar |
| :--- | :--- | :--- |
| **Leitura única de arquivo** | `800` linhas ou `45 KiB` (`46.080` bytes) | Exige múltiplas leituras e partes finais correm risco de serem ignoradas. |
| **Corpo pré-carregado** | `24 KB` (`24.000` bytes) | O corpo Markdown é truncado pelo final; a validação de plugins emite alerta. |
| **Orçamento agregado de customizações** | `20.000` tokens | Compartilhado entre **todas** as skills, subagentes, workflows e MCP tools (separado dos `20.000` tokens das *rules*). Se estourar, os itens maiores perdem a `description` e viram apenas nome! |
| **Padrão recomendado** | `name` ≤ 64 chars · `description` ≤ 1.024 chars · corpo < 500 linhas | Garante portabilidade e leitura confiável em uma única passada. |

### 3.3. Os 7 mandamentos de uma excelente Skill

1. **Responsabilidade única (*Single Purpose*)**
   - Em vez de uma skill genérica `devops-helper`, crie skills focadas: `terraform-plan-review`, `eks-incident-triage`, `prisma-migrations`. Skills focadas ativam com muito mais precisão.
2. **Escreva a `description` em terceira pessoa com gatilhos claros**
   - A `description` é o **único texto** que o agente lê para decidir se ativa a skill. Diga claramente **o que faz** e **quando ativar**.
   - *Ruim:* `"Ajuda com migrações de banco."`
   - *Bom:* `"Cria, valida e aplica migrações de schema PostgreSQL com Prisma. Use ao adicionar tabelas, alterar colunas ou revisar scripts de migration."`
3. **Adicione *Negative Triggers* (gatilhos negativos)**
   - Quando sua biblioteca de skills cresce, palavras parecidas causam ativações erradas (*over-triggering*). Inclua uma frase curta no final da `description` dizendo quando **não** usar — e aponte a skill correta:
     > `"Não use para consultas SQL ad-hoc, seed de dados ou debug de queries ORM (use a skill database-query)."`
4. **Aplique *Progressive Disclosure* de verdade**
   - Mantenha o `SKILL.md` enxuto (< 300–500 linhas). Jogue tabelas longas, specs de API e exemplos extensos para `references/` e linke-os com uma frase explicando **quando** o agente deve abrir cada arquivo.
5. **Trate scripts como caixas-pretas**
   - Em vez de colar 80 linhas de Bash dentro do `SKILL.md`, coloque o script em `scripts/validar.sh` e instrua o agente a rodar `./scripts/validar.sh --help` primeiro, sem precisar ler o código-fonte inteiro do script.
6. **Inclua árvores de decisão e etapas de validação**
   - Diga explicitamente como o agente confirma se o procedimento funcionou (ex.: rodar `terraform validate`, conferir `exit code 0`, checar se o arquivo de saída existe).
7. **Elimine obviedades**
   - Não ensine o modelo a programar em Python, usar Git básico ou escrever código limpo. Foque 100% no que é **específico** do seu projeto, arquitetura, convenções e armadilhas conhecidas.

### 3.4. Template pronto de uma boa Skill

```markdown
---
name: terraform-module-review
description: >-
  Audita módulos Terraform quanto a segurança, convenções de nomenclatura,
  outputs obrigatórios e validação com terraform validate e tflint.
  Use ao revisar PRs de infraestrutura ou criar novos módulos em infra/.
  Não use para aplicar mudanças em produção ou debugar state lock
  (use a skill terraform-state-ops).
---

# Revisão de Módulos Terraform

## Quando consultar referências

- Padrões de tags obrigatórias da organização: leia [tagging-standards.md](./references/tagging-standards.md).
- Regras de segurança IAM/S3/VPC: leia [security-checklist.md](./references/security-checklist.md).

## Fluxo de execução

1. **Verifique a estrutura mínima do módulo**: confirme a existência de `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf` e `README.md`.
2. **Execute o validador local** (sem ler o código do script; rode `--help` se precisar de flags):
   ```bash
   ./scripts/check-module.sh <caminho-do-modulo>
   ```
3. **Árvore de decisão**:
   - Se o módulo cria recursos IAM → leia `references/security-checklist.md` e verifique *least privilege*.
   - Se o módulo apenas compõe outros módulos internos → valide apenas pinning de versão e propagação de tags.
4. **Validação obrigatória antes de responder**:
   - Confirme que `terraform fmt -check -recursive` e `terraform validate` retornam código `0`.
   - Reporte achados agrupados por severidade (`Bloqueante`, `Recomendado`, `Opcional`).
```

---

## 4. Outras Coisas Essenciais no Antigravity CLI

### 4.1. Rules (`AGENTS.md` e `GEMINI.md`)

Regras definem o **contexto permanente** do repositório: arquitetura, comandos oficiais de teste/build, convenções de commit e proibições.
- Coloque `AGENTS.md` (ou `GEMINI.md`) na raiz do projeto — e opcionalmente em subpastas específicas (ex.: `frontend/AGENTS.md`, `infra/AGENTS.md`).
- O Antigravity carrega as regras hierarquicamente do diretório atual até a raiz do Git e faz **deduplicação automática**.
- **Limites**: cada arquivo de regra é limitado a `24 KB` (`24.000` bytes); todas as regras ativas compartilham um orçamento dedicado de `20.000` tokens (acima disso, viram ponteiros de arquivo lidos sob demanda).

**Dica de ouro:** use `AGENTS.md` para **o que vale sempre** (curto e direto) e **Skills** para **procedimentos sob demanda** (passo a passo).

### 4.2. Lifecycle Hooks (`hooks.json`)

Hooks executam scripts determinísticos em momentos exatos do loop do agente — perfeitos para *guardrails* de segurança e automação local que não devem depender da "boa vontade" do LLM.

Configure em `.agents/hooks.json` (ou no diretório raiz de um plugin):

| Evento | Quando dispara | Uso típico |
| :--- | :--- | :--- |
| `SessionStart` | Uma vez ao iniciar a sessão | Injetar contexto inicial de ambiente. |
| `PreToolUse` | Antes de executar uma ferramenta (`matcher` por nome, ex.: `run_command`) | Bloquear comandos perigosos (`decision: "deny"`), exigir confirmação (`"force_ask"`) ou reescrever argumentos (`overwrite`). |
| `PostToolUse` | Após uma ferramenta terminar | Rodar linter/formatter automático ou redigir segredos da saída (`overwriteResult`). |
| `PreInvocation` | Antes de cada chamada ao modelo *(atenção: use `invocationNum == 0` para rodar 1x por turno)* | Injetar lembretes ou barrar prompts inválidos. |
| `PostInvocation` | Após retorno das ferramentas | Inspecionar estado e forçar continuação (`force_continue`). |
| `Stop` | Quando o agente tenta encerrar o turno | Impedir parada prematura se testes ainda não passaram (`decision: "continue"` — cheque `continuationActive` para evitar loop infinito). |

**Exemplo de `.agents/hooks.json` com bloqueio de comandos destrutivos:**

```json
{
  "safety-guard": {
    "PreToolUse": [
      {
        "matcher": "run_command",
        "hooks": [
          {
            "type": "command",
            "command": "./scripts/block-dangerous-commands.sh",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

> **Contrato importante:** hooks recebem JSON em **camelCase** no `stdin` e devem responder JSON estrito no `stdout` (ex.: `{"decision": "deny", "reason": "Comando bloqueado pela política local."}`). Hooks de usuário/workspace são **fail-open** em caso de erro de script; para bloquear uma chamada, saia com código `0` e imprima `"decision": "deny"`.

### 4.3. Plugins (`plugin.json`)

Quando seu time precisa compartilhar um conjunto completo de **agentes + skills + rules + hooks + MCP servers**, empacote tudo em um **Plugin**:

```text
.agents/plugins/cloud-platform-kit/
├── plugin.json         # Manifesto obrigatório (name, author, repository...)
├── mcp_config.json     # Opcional: servidores MCP do pacote
├── hooks.json          # Opcional: hooks (deve ficar na raiz do plugin!)
├── agents/             # Opcional: agentes customizados
│   └── cloud-auditor/
│       └── agent.md
├── rules/              # Opcional: regras (recomenda-se rules/AGENTS.md)
│   └── AGENTS.md
└── skills/             # Opcional: skills do pacote
    └── terraform-review/
        └── SKILL.md
```

Plugins descobertos são habilitados por padrão (a menos que declarem `"disabled": true` em `plugin.json`) e podem ser ligados/desligados via `agy plugin enable` / `agy plugin disable`.

### 4.4. Permissões e Terminal Sandbox (`settings.json`)

Configure em `~/.gemini/antigravity-cli/settings.json` o nível de autonomia adequado ao risco do seu ambiente:

```json
{
  "toolPermission": "proceed-in-sandbox",
  "enableTerminalSandbox": true
}
```

- **`request-review`** *(padrão)*: pede confirmação antes de escrita, comandos shell ou chamadas de rede fora do modo `auto`.
- **`proceed-in-sandbox`**: executa autonomamente comandos contidos dentro do *terminal sandbox* e pede revisão para o que precisa sair dele.
- **`strict`**: sempre solicita aprovação explícita para qualquer operação que não seja leitura (sobrepõe o modo `auto`).

### 4.5. Fluxo de Trabalho e Comandos Essenciais do CLI (`agy`)

1. **Estabeleça *Verification Loops***: dê sempre ao agente uma forma local de provar que acertou (testes unitários, `npm run build`, `terraform validate`, linters).
2. **Explore → Planeje → Execute**: em tarefas complexas, peça primeiro para o agente explorar o código e gerar um plano (`/plan`), aprove o plano e só então autorize a edição.
3. **Enriqueça o contexto com `@` e `Ctrl + V`**: digite `@` para autocompletar caminhos exatos de arquivos/diretórios; cole prints de tela com `Ctrl + V` ao debugar bugs visuais.
4. **Gerencie a sessão ativamente**:
   - `Esc`: interrompe imediatamente o turno atual se o agente seguir pelo caminho errado.
   - `/rewind` (ou `/undo`): volta o histórico da conversa para um ponto estável anterior.
   - `/compact`: resume turnos antigos entre marcos importantes para manter a janela de contexto leve.
   - `/fork` e `/resume`: cria uma ramificação da conversa para testar uma ideia arriscada sem sujar a thread principal.
   - `/tasks`: monitora ou encerra processos em background.
   - `/diff` e `/context`: inspeciona mudanças feitas e o consumo atual do contexto.
   - `/learn`: registra aprendizados e correções para sessões futuras.
   - `/goal` e `/teamwork`: para metas longas com verificação rigorosa ou equipes multi-agente.
5. **Automação em scripts e CI/CD (modo *headless* `-p`)**:
   ```bash
   agy -p "Revise o git diff atual e gere uma mensagem de commit no padrão Conventional Commits"
   ```

---

## 5. Checklist Rápido de Qualidade

Antes de commitar suas customizações em `.agents/`:

- [ ] **Rules (`AGENTS.md`)** concisas, apenas com convenções permanentes do projeto (< 24 KB).
- [ ] **Skills (`SKILL.md`)** focadas em um único fluxo, com `description` em 3ª pessoa e **negative triggers** explícitos.
- [ ] Conteúdo extenso da skill movido para `references/` e comandos complexos encapsulados em `scripts/`.
- [ ] **Agentes (`agent.md`)** posicionados dentro de `.agents/agents/<nome>/agent.md`, com nomes exatos no campo `tools` e `commandExecutionPolicy` adequado.
- [ ] **Hooks (`hooks.json`)** rápidos, idempotentes e retornando JSON válido em camelCase no `stdout`.
- [ ] **Sandbox e permissões** configurados em `~/.gemini/antigravity-cli/settings.json` de acordo com o risco do ambiente.

---

## 6. Referências Oficiais

- [Antigravity Agent Skills](https://antigravity.google/docs/skills)
- [Antigravity Custom Subagents](https://antigravity.google/docs/subagents)
- [Antigravity CLI — `/agents` Command](https://antigravity.google/docs/cli/commands/agents)
- [Antigravity CLI — Best Practices](https://antigravity.google/docs/cli/best-practices)
- [Antigravity Rules](https://antigravity.google/docs/rules)
- [Antigravity Hooks](https://antigravity.google/docs/hooks)
- [Antigravity Plugins](https://antigravity.google/docs/plugins)
- [Antigravity Permissions & Sandbox](https://antigravity.google/docs/sandbox)
