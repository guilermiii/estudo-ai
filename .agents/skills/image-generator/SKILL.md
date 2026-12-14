---
name: image-generator
description: >-
  Gera imagens estáticas modernas em estilo canvas, especialmente diagramas de
  engenharia, arquiteturas de sistemas e workflows ilustrados (sem elementos
  interativos). Use sempre que o usuário pedir para gerar uma imagem, diagrama
  visual, infográfico técnico ou workflow ilustrado estático.
---

# Image Generator (Canvas Moderno & Diagramas de Engenharia)

Runbook para criação de **imagens estáticas modernas** (PNG/SVG/WebP), sem interações, com estética limpa em estilo **canvas** — otimizada para **diagramas de engenharia, arquiteturas cloud/software e workflows ilustrados**.

---

## Princípios Obrigatórios

1. **Apenas imagens estáticas (zero interatividade):** entregue sempre arquivos de imagem estáticos (`.png`, `.webp` ou `.svg` estático). Nunca gere páginas web interativas, widgets clicáveis, animações ou scripts de interação.
2. **Estética Canvas Moderna:**
   - Fundo em estilo canvas técnico limpo (ex.: *dot grid* ou grade sutil em tema claro `#F8FAFC` ou escuro `#0F172A`, com alto contraste).
   - Cards/nós com cantos arredondados suaves, bordas finas, sombras sutis e espaçamento generoso (*whitespace*).
   - Paleta semântica coesa (máximo 3–4 cores de destaque para diferenciar camadas como Edge/Segurança, Compute, Dados e Observabilidade).
   - Tipografia moderna *sans-serif* (ex.: Inter, Geist, Plus Jakarta Sans) e *monospace* para nomes técnicos/endpoints, sempre com excelente legibilidade.
   - Conectores ortogonais ou curvas Bézier suaves com setas direcionais claras e rótulos curtos (sem cruzamentos confusos).
3. **Escolha do Método de Geração:**
   - **Workflows ilustrados, capas visuais, infográficos e diagramas conceituais modernos:** delegue ao subagente **`image-generator`** com um brief visual rico detalhando layout, estilo canvas, paleta, hierarquia e rótulos exatos em português/inglês conforme solicitado.
   - **Diagramas de engenharia com textos exatos e alta densidade técnica:** quando precisão tipográfica absoluta for crítica (muitos rótulos técnicos, portas, CIDRs, nomes de serviços), gere um **SVG estático em estilo canvas** (ou renderize via script Python/Node para PNG de alta resolução `@2x`), garantindo alinhamento perfeito e zero erro de escrita.

---

## Passo a Passo

### 1. Estruturar o Conteúdo Visual

Antes de gerar a imagem, defina com clareza:
- **Objetivo e público:** arquitetura técnica, pipeline CI/CD, fluxo de dados, topologia Kubernetes/AWS ou workflow ilustrado.
- **Orientação e proporção:**
  - `16:9` (paisagem, padrão para diagramas de arquitetura e workflows horizontais).
  - `4:5` ou `9:16` (apenas se o usuário pedir formato vertical/mobile).
- **Blocos e fluxo:** organize da esquerda para a direita (ou de cima para baixo) em no máximo 3–5 grupos lógicos (ex.: *Entrada/Borda* → *Processamento* → *Dados* → *Observabilidade*).
- **Rótulos concisos:** use títulos curtos nos nós e subtítulos breves com a tecnologia/papel (ex.: `ALB — Ingress Managed`).

### 2. Montar o Brief / Renderização em Estilo Canvas

Ao acionar o subagente **`image-generator`**, inclua explicitamente no brief:
- **Estilo:** *"Modern technical canvas aesthetic, clean dot-grid background, flat vector illustration with subtle depth, crisp rounded cards, thin borders, modern engineering diagram."*
- **Composição:** direção do fluxo, agrupamento por camadas/zonas, conectores limpos com setas, amplo respiro visual.
- **Paleta:** defina explicitamente se é tema claro (canvas branco/cinza-gelo) ou escuro (canvas *slate* escuro), com cores semânticas consistentes.
- **Texto exato:** liste literalmente os rótulos que devem aparecer na imagem, evitando frases longas.
- **Restrições negativas:** sem poluição visual, sem efeitos 3D datados, sem marcas d'água, sem sobreposição de setas sobre texto, imagem estática final.

*(Se optar por geração programática em SVG/PNG, salve o artefato estático diretamente no caminho solicitado pelo usuário — ex.: `docs/images/<nome>.png` — e, ao gerar SVG, converta para PNG de alta resolução quando o usuário pedir imagem raster).*

### 3. Revisão de Qualidade Visual

Inspecione a imagem gerada (usando `read_file` na imagem) e verifique:
- [ ] Imagem estática gerada no formato e caminho esperados.
- [ ] Estética moderna em estilo canvas (grid limpo, contraste, alinhamento e espaçamento).
- [ ] Todos os textos/rótulos estão legíveis e sem erros de ortografia.
- [ ] Fluxo de setas claro, sem cruzamentos caóticos ou elementos cortados nas bordas.

Se houver falhas de legibilidade, texto distorcido ou layout poluído, ajuste o brief/layout e gere uma nova versão antes de entregar.

### 4. Entrega

Retorne ao usuário o caminho clicável da imagem estática gerada e um breve resumo da estrutura visual aplicada.
