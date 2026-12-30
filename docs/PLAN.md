# Planejamento Mestre — ZOMBIES

**Jogo:** Sobrevivência urbana fotorrealista, escala real 1:1, inspiração sistêmica em
*Project Zomboid*, ambientado em **Ponta Porã (MS)** e sua fronteira com o Paraguai.

**Stack:** Godot 4.7.2, GDScript tipado, GUT 9.7.1, CI via GitHub Actions.
**Desenvolvimento:** 100% por IA — portanto o planejamento é modular, desacoplado,
dividido em tarefas atômicas com contratos de dados e critérios de teste.

Baseline oficial em [`BASELINE.md`](BASELINE.md).

---

## 1. Resumo Executivo e Visão de Escopo

### Pilares do jogo

1. **Mundo real em escala 1:1, zero telas de carregamento** — cidade baseada em
   traçado real (OpenStreetMap), todos os edifícios com interiores 100% exploráveis.
2. **Imersão total, HUD mínimo** — câmera 1ª/3ª pessoa alternável; tudo diegético
   (relógio, munição, fome, dor, pânico comunicados pelo corpo e ambiente).
3. **IA sensorial de zumbis** — visão/audição/olfato combinados, hordas em massa,
   sprinters, LOD de IA escalonado.
4. **Sobrevivência ultrarrealista sem cortes** — fisiologia, medicina por parte do
   corpo, termorregulação, psicologia, higiene/doenças.
5. **Mecânicas estilo Project Zomboid** — RPG de habilidades, inventário com física,
   armas ultrarrealistas, construção/ofícios, veículos detalhados, sobrevivência
   rural/urbana, NPCs.
6. **Single-Player primeiro, Multiplayer-Ready desde o Dia 1** — arquitetura
   server-authoritative, simulação desacoplada da apresentação.

### Público-alvo
Jogadores hardcore de sobrevivência/realismo (PZ, DayZ, 7 Days to Die) que valorizam
imersão e sistematicidade mais que ação arcade.

### Fantasia principal
Viver o colapso social de uma cidade fronteiriça brasileira real, do cotidiano do
Dia 0 ao pânico e degradação gradual, com liberdade total de exploração e sobrevivência
em primeira/terceira pessoa.

### Honestidade técnica — os 4 grandes desafios e mitigações

| Desafio | Realidade técnica | Mitigação adotada |
|---|---|---|
| **Fotorrealismo + cidade 1:1 no Godot** | Renderizar 10k+ edifícios com PBR e interiores é inviável sem otimização extrema. | Forward+ + iluminação pré-bakada para interiores, MultiMesh para repetições, impostors para hordas e prédios distantes, orçamento de VRAM por chunk. |
| **100% dos prédios enteráveis sem loading** | Interiores únicos artesanais para cidade real são volume de trabalho impossível. | **Geração modular determinística por seed + kits de partes**: cada tipologia tem regras de composição (sala/quarto/banheiro/cozinha) montadas de módulos pre-modelados — interiores únicos, coerentes e reproduzíveis. |
| **Hordas de zumbis com IA sensorial** | Simulação física de milhares de agentes esmaga a CPU. | AI LOD em 3 camadas: física completa (próximos), estado estatístico (médio-distância), "massa de fumaça" (distantes). Hordas como entidades de grupo com aglomeração, não milhares de agentes independentes. |
| **Desenvolvimento 100% por IA** | IA degrada qualidade em código complexo, alucina APIs e quebra modularidade sem governança. | Sistemas atômicos com contratos de dados explícitos, testes automatizados via GUT, regras de governança (seção 9), vertical slice por fase. |

### Escopo de lançamento (viável)
Um bairro completo (não a cidade inteira) no 1º release; a cidade completa como
expansão final. O planejamento já prepara a escalabilidade.

---

## 2. Arquitetura Técnica no Godot 4 (AI-Friendly)

### 2.1 Padrão: ECS-híbrido + Sistemas de Sobrevivência (Model/View separados)

- **Entidade = Node** (Zumbi, Veículo, Player, Porta). Composição via **scripts de
  comportamento aninhados** (componentes são scripts attacháveis), sem herança profunda.
- **Sistema = scripts auônomos** que operam sobre grupos de entidades via barramento
  de eventos, **sem conhecimento da apresentação**.
- **Separação obrigatória:**
  - **Simulação (Model):** estado do mundo, fisiologia, IA, física de itens, colapso.
    Roda em passos fixos, determinística, **sem referência a câmera/UI/áudio**.
  - **Apresentação (View):** câmera, animação, áudio, UI diegética, efeitos. Ouve
    eventos do Model; nunca modifica o Model diretamente — apenas envia
    **intenções/comandos**.
- **Barramento de eventos (EventBus):** singleton com canais tipados: `world`, `player`,
  `zombie`, `inventory`, `weather`, `economy`, `npc`. Sistemas se comunicam via
  eventos, **nunca importando scripts de outros sistemas**. A IA programa contra
  contratos de evento, não implementações alheias.

### 2.2 Estrutura de pastas

```
ZOMBIES/
├── project.godot
├── .github/workflows/godot-tests.yml   # CI de testes GUT
├── docs/                               # PLAN.md + BASELINE.md
├── default_env.tres
├── test/
│   └── unit/                          # Testes GUT isolados
├── src/
│   ├── core/                          # Fundações (nunca dependem do jogo)
│   │   ├── event_bus/                 # EventBus + canais tipados
│   │   ├── uuid/                      # Gestor de UUIDs persistentes
│   │   ├── save/                      # Persistência (chunks, inventário, mundo)
│   │   ├── utils/                     # Matemática, mapa de calor, RNG determinístico
│   │   └── config/                    # Tabelas de dados (JSON/Resource)
│   ├── world/
│   │   ├── chunk/                     # Gerenciador de chunks, streaming, culling
│   │   ├── city/                      # Dados OSM, traçado, geração de ruas
│   │   ├── buildings/                 # Tipologias, geração de interiores, portas
│   │   ├── persistence/               # Estado por chunk (JSON/SQLite)
│   │   └── hlod/                      # Impostors, LOD de prédios
│   ├── player/
│   │   ├── character/                 # Player body, animação, layers
│   │   ├── camera/                    # Rig 1ª/3ª pessoa + anti-peek
│   │   ├── input/                     # Comandos/intenções
│   │   └── ui/                        # HUD diegético
│   ├── systems/                       # SISTEMAS DE SIMULAÇÃO (Model)
│   │   ├── physiology/                # fome, sede, sono, peso, calorias
│   │   ├── thermoregulation/          # clima, roupas, suor
│   │   ├── medicine/                  # ferimentos, infecção, tratamento
│   │   ├── hygiene/                   # sujeira, doenças
│   │   ├── psychology/                # pânico, estresse, moral
│   │   ├── skills/                    # progressão de habilidades
│   │   ├── inventory/                 # peso/volume, containers aninhados
│   │   ├── combat/                    # armas de fogo, corpo a corpo
│   │   ├── vehicles/                  # peça por peça, combustível
│   │   ├── construction/              # barricadas, ofícios
│   │   ├── food/                      # agricultura, culinária, foraging
│   │   ├── zombies/                   # IA sensorial, hordas, AI LOD
│   │   ├── npc/                       # sobreviventes, grupos
│   │   └── collapse/                  # energia, água, gás, sinal, deterioração
│   ├── components/                    # Componentes attacháveis
│   │   ├── health/  damage/  inventory_slot/  door/  window/
│   │   ├── zombie_senses/  vehicle_part/  crop/  barricade/
│   └── presentation/
│       ├── render/                    # pós-processamento, LUTs
│       ├── audio/                     # áudio espacial, propagação
│       └── effects/                   # sangue, fumaça, partículas
├── assets/
│   ├── models/  materials/  textures/  audio/  environments/
│   └── kits/                          # Kits modulares de interiores/exteriores
├── data/
│   ├── tables/                        # JSON: itens, armas, profissões, doenças...
│   ├── city/                          # GeoJSON/OSM de Ponta Porã
│   └── config/
└── tools/                             # Scripts de pipeline (conversão OSM, bake)
```

### 2.3 Convenções rígidas de GDScript

- **Tipagem estática obrigatória** em toda API pública (`var x: float`, parâmetros e
  retornos tipados).
- **Um sistema = um script principal + contratos de dados**; nenhum script acima de
  ~300–400 linhas. Se exceder, dividir em sub-sistemas.
- **`@export` para tudo que é configuração de cena/data** (tabelas, taxas, durações).
  Nenhum valor mágico hardcoded em lógica.
- **Dados em Resources/JSON**, não em código. Tabelas de itens, armas, profissões,
  doenças, eventos de colapso vivem em `data/tables/` via `ResourceLoader`.
- **Nomeação:** `sistema_` (sistemas), `comp_` (componentes), `view_` (apresentação),
  `data_` (tabelas), `evt_` (eventos).
- **Contratos explícitos:** cada sistema publica uma interface de eventos (canais do
  EventBus) e recebe comandos via CommandBus.

### 2.4 Estratégia de testes automatizáveis

- **GUT** (já configurado e rodando em CI) para testes unitários e de integração.
- **Cada sistema tem um cenário de teste isolado** (`test/unit/test_<sistema>.gd`) que
  instancia o sistema, injeta entradas via EventBus e verifica saídas/estados.
- **Testes determinísticos:** RNG do mundo é seedado; testes sempre reproduzem o mesmo
  cenário.
- **Critérios de aceite de cada fase viram testes automatizados** — "pronto quando o
  teste X passa" é executável, não subjetivo.
- **CI obrigatório:** nenhuma tarefa de IA é considerada pronta sem o pipeline GUT
  passando.

---

## 3. Pipeline de Cidade Real e Interiores sem Loading

### 3.1 Dados de mapa real → Godot

1. **Fonte:** OpenStreetMap (ruas, blocos, nomes, usos de solo) via **Overpass API**,
   download regional. Exporta para **GeoJSON**.
2. **Conversão (tools/):** script (fora do jogo) converte GeoJSON → Godot:
   - Ruas → splines com largura real.
   - Blocos de edifícios → polígonos com tipologia estimada (altura por uso de solo).
   - Elevação (opcional, DEM) → altura do terreno.
3. **Chunk grid:** cidade dividida em **chunks de 256 m × 256 m** (ajustáveis ao
   hardware-alvo). Cada chunk é unidade de streaming, persistência e LOD.

### 3.2 Estratégia de interiores 100% exploráveis

**Abordagem: kits modulares + geração determinística por seed (a única via viável).**

- **Tipologias brasileiras (tabelas de dados):** `casa_murada`, `sobradinho`,
  `predio_baixo`, `predio_alto`, `loja_comercial`, `farmacia`, `padaria`, `mercado`,
  `oficina`, `posto_saude`, `delegacia`, `galpão`, `loja_importado`, `posto_gas`,
  `agencia_banco`, `hotel`.
- **Cada tipologia define:**
  - Fachada padrão (muros, portão de ferro, calçada irregular, fiação aérea —
    elementos visuais fronteiriços).
  - **Regras de composição de interior:** quantos cômodos, disposição
    (sala/cozinha/banheiro/quartos), posição de portas/janetas/escadas.
  - **Kit de partes modulares:** paredes, pisos, portas, janelas, escadas, móveis são
    assets reutilizáveis montados de forma diferente por seed.
- **Geração determinística:** seed = `hash(chunk_id, building_id)`. O mesmo seed sempre
  produz o mesmo interior — essencial para persistência e multiplayer (todos os
  clientes geram o mesmo interior).
- **Porta de entrada ↔ interior:** cada edifício tem **porta de entrada única com ID**.
  Ao entrar, o sistema carrega o interior (o switch de chunk faz a transição suave).
  Interiores são Nodes independentes montados sob o chunk ativo.
- **Interiores únicos, não aleatórios absurdos:** regras de composição garantem
  coerência (farmácia tem balcão, casa tem quartos). Variação vem da disposição,
  móveis e detalhes, não da geometria randômica.

### 3.3 Streaming, culling e otimização

- **Streaming por distância/setor:** chunks dentro de um raio (ex.: 150–250 m) ativos;
  além disso, só simulados/renderizados. Buffer de carregamento/descarregamento.
- **Culling:**
  - **Occlusion culling** para interiores fechados (ativos por visibilidade, não só
    distância).
  - **Occlusion culling de exteriores** via bake de portal/HLOD.
  - **Frustum culling** nativo + **culling de cômodos não visíveis** (cômodo só
    renderiza se a câmera está em um cômodo visível dele).
- **HLOD / Impostors:** prédios distantes → impostors (quads com textura composta);
  hordas distantes → impostors animados ou "massa de fumaça".
- **Instanciação (MultiMesh):** portas, janelas, muros, postes, fiação, grades — toda
  repetição geométrica vira MultiMesh.
- **Pool de entidades:** zumbis, NPCs, veículos são pools (reutilização de Nodes), não
  criação/destruição.
- **Orçamento de memória/VRAM:** cada chunk tem limite de assets carregados; textures
  streamadas por mip-level. Meta de FPS (30 estável no hardware-alvo).

### 3.4 Persistência de alterações do jogador

- **Cada chunk tem um arquivo de estado** (JSON ou SQLite) com **UUID → estado**.
- **Alterações persistidas:** portas quebradas, barricadas, itens removidos, sangue,
  cadáveres, janelas quebradas, incêndios, construções, saques.
- **Ao recarregar um chunk**, o sistema aplica o estado persistido sobre a geração
  determinística base. A geração base nunca muda; só o estado acumulado.
- **UUIDs globais** para itens, zumbis, veículos, portas, edifícios — essencial para
  multiplayer e persistência.

---

## 4. Câmera 1ª/3ª Pessoa (com Limitação Anti-Peek) e UX/HUD Diegético

### 4.1 Rig de câmera e alternância

- **Rig de câmera único** (`CameraRig`): contém *eye* (olhos/cabeça) e *camera node*.
  - **1ª pessoa:** câmera no ponto dos olhos, com cabeça/braços visíveis (mãos, arma).
  - **3ª pessoa:** câmera atrás do corpo, com corpo visível.
- **Transição:** alternância por botão, com lerp suave de posição/rotação. Animações e
  armas funcionam em ambas as perspectivas (rig usa os mesmos bonecos/arma, só muda
  o ponto de visão).

### 4.2 Limitação anti-peek (3ª pessoa)

**Problema:** em 3ª pessoa, a câmera atrás do corpo pode ver zumbis/NPCs/veículos que
o personagem não vê (ao virar uma esquina).

**Solução técnica:**

1. **Raio de visão do personagem:** em 3ª pessoa, para cada entidade visível, raycast
   da cabeça/olhos do personagem até a entidade.
2. **Se o raio for bloqueado** por obstáculo (parede, porta, canto), a entidade **não
   é renderizada** (ou é "mascarada" — escurecida/desfocada, sem revelar detalhes).
3. **Restrição adicional de campo de visão:** entidade só revelada se dentro do
   **ângulo de visão do personagem** (ex.: ±90° da direção da cabeça).
4. **Exceções:** entidades muito próximas (< 2–3 m) podem ser visíveis mesmo com raio
   bloqueado, para não parecer teletransporte; configurado por teste.
5. **Resultado:** a 3ª pessoa nunca revela o que a 1ª não veria, preservando imersão e
   anti-trapaça.

**Decisão de implementação (Fase 1):** `AntiPeekSystem` calcula o FOV horizontal no plano XZ por produto escalar entre a direção do olhar e a direção até a entidade; a oclusão usa raycast 3D dos olhos (altura global do jogador + `eye_height`) até a posição global do alvo. A consulta exclui o RID do jogador e o RID do próprio alvo, usa máscara de colisão 3D configurável e só restringe entidades em terceira pessoa. A exceção de proximidade é aplicada depois do FOV e antes do raycast. A API da cena recebe um `Node3D` ativo e retorna elegibilidade de visibilidade. Cada sistema de entidade (zumbis/NPCs) deverá consumir esse retorno antes de exibir a entidade; esses consumidores ainda não existem nesta etapa do projeto.


### 4.3 Tabela de representações diegéticas (HUD mínimo)

**Na tela, apenas:** indicador mínimo de **Vida** e **Estamina** (barra discreta no
canto), e **botão/atalho de inventário**. Tudo o resto é diegético.

| Sistema / Status | Representação diegética (sem HUD) |
|---|---|
| **Hora** | Relógio de pulso ou celular no pulso/bolso; app de mapa no celular. |
| **Munição** | Verificação diegética: olhar o carregador, conferir câmara, contar balas. |
| **Fome** | Estômago roendo (sons, postura, gemidos), busca compulsiva por comida, ações lentas. |
| **Sede** | Boca seca, linguagem corporal, busca obsessiva por água, embaçamento visual extremo. |
| **Sono/fadiga** | Cabeça pesada, movimentos lentos, olhos pesando, visão turva. |
| **Estamina** | Respiração ofegante, postura curvada, tremor nas mãos ao correr muito. |
| **Calor/frio** | Suores, respiração rápida (calor); tremor, gotas, respiração visível (frio). Roupas molhadas visíveis. |
| **Dor** | Gemidos, postura defensiva, movimentos lentos, suor de dor, visível no corpo. |
| **Pânico/estresse** | Tremor de mira/câmera, respiração acelerada, visão estreitada, sudorese, erros de ação. |
| **Doenças** | Febre (tremores, rubor), intoxicação (vômito, tontura), resfriado (tosse). |
| **Ferimento/sangramento** | Sangue visível no corpo/roupas, manchas, postura de proteção, sangramento no chão. |
| **Higiene** | Sujeira visível no corpo/roupas, mau odor (NPCs e zumbi-audição/olfato), aumento de infecção. |
| **Navegação** | Mapa físico (papiro/folha) ou app do celular (enquanto bateria + sinal existirem). |
| **Moral/alívio** | Expressões faciais, postura relaxada, ações mais ágeis após eventos positivos. |

---

## 5. Matriz Completa dos Sistemas de Jogo

Para cada sistema: **objetivo, entradas/saídas, dependências, estrutura de dados,
riscos.**

### 5.1 Fisiologia
- **Objetivo:** fome, sede, sono, estamina, peso, calorias, macronutrientes (proteina,
  carboidrato, gordura), peso corporal (massa magra/gorda), hidratação.
- **Entradas/Saídas:** entrada = consumo de alimentos/água, sono, esforço; saída =
  status (fome/sede/sono/estamina/peso) + eventos ao cruzar limites.
- **Dependências:** Inventário, Alimentação (calorias/macros), Psicologia, Medicina.
- **Estrutura de dados:** `StatusData` (Resource/JSON): fome, sede, sono, estamina,
  peso_corporal, massa_magra, gordura, hidratação, calorias.
- **Risco:** muitos status interdependentes → validação e testes de interação; balanceamento.

### 5.2 Medicina e Ferimentos
- **Objetivo:** ferimentos por parte do corpo (cabeça, pescoço, torso, braços, mãos,
  virilha, pernas, pés) com tipos (arranhão, corte, laceração, mordida, sangramento
  ativo, projétil alojado, caco de vidro, fratura, luxação, queimadura); tratamento
  (suturas, talas, ataduras, desinfecção, medicamentos).
- **Entradas/Saídas:** entrada = dano por zona/tipo; saída = ferimento com sangramento,
  infecção, dor; cura via tratamento.
- **Dependências:** Fisiologia (dor, exaustão), Higiene (infecção em feridas sujas),
  Psicologia, Inventário (medicamentos/materiais).
- **Estrutura de dados:** `WoundData` (por parte do corpo): tipo, profundidade,
  sangramento, infecção_bacteriana, infecção_zumbi, tratamento aplicado.
- **Risco:** complexidade alta (muitas combinações); restringir a conjunto testável por fase.

### 5.3 Termorregulação e Clima
- **Objetivo:** temperatura corporal, sensação térmica, camadas de roupas (isolamento,
  impermeabilidade, dano/furos), suor, roupas molhadas/secagem, chuva tropical, vento, sol.
- **Entradas/Saídas:** entrada = clima (temp, umidade, vento, chuva), roupas equipadas;
  saída = temperatura corporal, sensação térmica, suação, molhamento.
- **Dependências:** Fisiologia, Higiene, Clima (sistema global).
- **Estrutura de dados:** `ClimateData` (global), `ClothingLayer` (por item):
  isolamento, impermeabilidade, dano.
- **Risco:** dados climáticos realistas do Brasil (MS: calor úmido, chuvas tropicais,
  frio de seca); balanceamento de conforto.

### 5.4 Higiene e Doenças
- **Objetivo:** sujeira corporal/roupas, mau odor, risco de infecção em feridas sujas,
  doenças (resfriado, intoxicação alimentar, febre).
- **Entradas/Saídas:** entrada = sujeira acumulada, alimentos, ferimentos; saída =
  nível de sujeira, doença ativa, aumento de infecção.
- **Dependências:** Medicina (infecção), Fisiologia, Termorregulação (roupas molhadas),
  IA zumbi (olfato detecta sujeira/sangue).
- **Estrutura de dados:** `HygieneData`: sujeira_corpo, sujeira_roupas, odor;
  `DiseaseData`: tipo, severidade, duração.
- **Risco:** muitos interactions; tabela de doenças em JSON para balanceamento.

### 5.5 Psicologia / Saúde Mental
- **Objetivo:** pânico, estresse, tédio, depressão, alívio/moral, privação de sono —
  impactando mira, velocidade de ações, tremores, tomada de decisão.
- **Entradas/Saídas:** entrada = eventos (combate, ferimentos, solidão, descanso,
  sucesso); saída = níveis de pânico/estresse/moral + modifiers de desempenho.
- **Dependências:** Fisiologia (sono), Medicina (dor), Câmera (tremor), Combate (mirar).
- **Estrutura de dados:** `MentalState`: panico, estresse, tedio, depressao, moral,
  modifiers (mira, velocidade, tremor).
- **Risco:** balanceamento subjetivo; usar tabelas e testes.

### 5.6 Zumbis / Sentidos / AI LOD
- **Objetivo:** zumbis lentos (isolados e hordas) e sprinters; visão, audição, olfato
  combinados; AI LOD.
- **Entradas/Saídas:** entrada = som (passos, voz, tiros, portas), visão (luz, clima,
  camuflagem), olfato (sangue, cadáveres, comida, vento); saída = percepção, decisão
  (perseguir/migrar/pressionar barreiras).
- **Dependências:** Clima (chuva/neblina), Iluminação, Construção (barricadas),
  Audiologia (propagação).
- **Estrutura de dados:** `ZombieSenses` (visão/audição/olfato), `HordeState` (grupo,
  posição, migração), `AIMode` (Física/Estatístico/Massa).
- **AI LOD:**
  - **Física completa** (próximos): caça por sentidos, navegação, pressão em barreiras.
  - **Estatístico** (médio-distância): estado simplificado, movimento a fontes de
    som/interesse.
  - **Massa** (distantes): horda como entidade de grupo com vetor de migração/
    aglomeração, sem agentes individuais.
- **Risco:** maior risco de performance; estratificação de LOD obrigatória, não opcional.

### 5.7 Combate e Armas de Fogo
- **Objetivo:** armas ultrarrealistas: carregadores independentes, municiação bala por
  bala, câmara, verificação diegética, modos de disparo, desgaste, sujeira,
  travamento/panes, limpeza/manutenção; balística e recuo; distribuição autêntica no
  Brasil (delegacias, segurança privada, caça/esporte, improvisadas).
- **Entradas/Saídas:** entrada = intenção de disparar/recarregar/verificar; saída =
  disparo, recuo, pane, munição restante, dano.
- **Dependências:** Inventário (munição), Fisiologia/Psicologia (tremor/recuo),
  Audiologia (som atrai zumbis).
- **Estrutura de dados:** `WeaponData`: tipo, dano, recuo, modo, desgaste, munição
  (carregador, câmara); `AmmoData`.
- **Risco:** física de munição e panes complexa; começar com armas simples e estender.

### 5.8 Combate Corpo a Corpo
- **Objetivo:** peso, alcance, inércia, consumo de estamina, empurrão, derrubada,
  pisão, dano por zona, quebra/reparo de armas improvisadas.
- **Entradas/Saídas:** entrada = ataque com arma/obra; saída = dano por zona, empurrão,
  derrubada, stamina gasta.
- **Dependências:** Fisiologia (estamina), Medicina (dano por zona), Inventário
  (armas improvisadas).
- **Estrutura de dados:** `MeleeWeaponData`: peso, alcance, dano por zona, durabilidade.
- **Risco:** colisão e animação em 3D; manter mecânica testável.

### 5.9 Veículos
- **Objetivo:** mecânica peça por peça (motor, bateria, alternador, radiador, pneus,
  freios, lataria, vidros, tanque), combustível, óleo, ignição/ligação direta, física
  em 1ª/3ª, barulho atraindo hordas, danos transferidos ao corpo, armazenamento real
  no porta-malas.
- **Entradas/Saídas:** entrada = ligar, dirigir, colisão, reparar; saída = estado das
  peças, velocidade, consumo, dano ao jogador, barulho.
- **Dependências:** Fisiologia (dano por colisão), Zumbis (barulho atrai),
  Inventário (porta-malas como container), Ofícios (reparo).
- **Estrutura de dados:** `VehicleData`: peças (integrity, combustível...),
  armazenamento (containers).
- **Risco:** física e sombra de veículos pesados; começar com um veículo e expandir.

### 5.10 Construção e Ofícios
- **Objetivo:** barricadas em portas/janetas, carpintaria, alvenaria, serralheria/
  metalurgia, elétrica (geradores, circuitos), encanamento (coletores de chuva, pias,
  caixas d'água), costura/alfaiataria.
- **Entradas/Saídas:** entrada = materiais, ferramentas, local; saída = estrutura
  construída/reparada (persistente), habilidades de ofício.
- **Dependências:** Inventário (materiais/ferramentas), Skills (ofício),
  Persistência (estruturas no chunk), Zumbis (barricadas atraem/protegem).
- **Estrutura de dados:** `BuildingActionData` (tipo, materiais, integridade),
  `CraftingRecipe` (JSON).
- **Risco:** volume de assets e regras; modularizar por ofício.

### 5.11 Agricultura / Culinária / Foraging
- **Objetivo:** hortas (solo, água, sol, pragas), caça, pesca, coleta, culinária
  detalhada (ingredientes, preparo, tempo, queima, fogão a gás/elétrico/fogueira,
  intoxicação), conservação.
- **Entradas/Saídas:** entrada = sementes, água, ingredientes, fogo; saída = alimentos
  produzidos/preparados, intoxicação, deterioração.
- **Dependências:** Fisiologia (nutrição), Higiene (intoxicação), Inventário,
  Ofícios (culinária/agricultura).
- **Estrutura de dados:** `CropData`, `RecipeData` (JSON), `FoodItemData` (nutrição,
  deterioração, precisa de energia).
- **Risco:** muitas combinações; restringir a conjunto por fase.

### 5.12 NPCs Sobreviventes
- **Objetivo:** população ativa no Dia 0 (fuga, pânico, trancar casas, saquear,
  dirigir); depois sobreviventes independentes/grupos com necessidades, confiança/
  hostilidade, trocas, combate.
- **Entradas/Saídas:** entrada = presença do jogador, eventos, necessidades; saída =
  comportamento (neutro, hostil, comércio, fuga), relação com jogador.
- **Dependências:** Zumbis (fuga), Inventário (comércio), Psicologia (reação),
  Colapso (sobrevivência).
- **Estrutura de dados:** `NPCState`: necessidades, confiança, grupo, hostilidade,
  inventário.
- **Risco:** IA complexa; começar com comportamentos simples e evoluir.

### 5.13 Colapso Pós-Dia 0
- **Objetivo:** transição da cidade ativa para o colapso: desligamento progressivo de
  energia, água, gás, rede de celular/internet; deterioração de comida (sensível a
  geladeira/freezer); desgaste de equipamentos/armas/veículos.
- **Entradas/Saídas:** entrada = progressão de dias, eventos; saída = estados de
  infraestrutura (energia/água/gás/sinal por região), deterioração.
- **Dependências:** Todos os sistemas (afetam disponibilidade), Ofícios (reparo de
  infraestrutura), Persistência.
- **Estrutura de dados:** `InfrastructureState` (por chunk/região): energia, água, gás,
  sinal; `DeteriorationState` (comida, equipamentos).
- **Risco:** cronograma de colapso e balanceamento; manter em JSON.

### 5.14 Personagem e Habilidades
- **Objetivo:** criação de personagem (profissões, traços positivos/negativos com
  saldo de pontos, aparência, roupas iniciais), progressão orgânica por prática,
  multiplicadores via livros/revistas/manuais/TV/rádio.
- **Entradas/Saídas:** entrada = uso de habilidades, leitura/visualização de mídia;
  saída = progressão, modificadores.
- **Dependências:** Todos os sistemas (habilidades afetam desempenho), Inventário
  (livros), Colapso (TV/rádio só no Dia 0 com energia/sinal).
- **Estrutura de dados:** `CharacterData` (profissão, traços, aparência),
  `SkillData` (nível, progressão, multiplicadores).
- **Risco:** árvore de habilidades ampla; modularizar por habilidade.

### 5.15 Inventário
- **Objetivo:** peso + volume, recipientes aninhados (bolsos, mochilas, sacolas,
  porta-malas), tempo físico para vasculhar/equipar/transferir.
- **Entradas/Saídas:** entrada = ações (equipar, transferir, vasculhar); saída = itens
  equipados/armazenados, peso/volume, tempos.
- **Dependências:** Fisiologia (peso), Combate (armas), Alimentação (comida),
  Veículos (porta-malas), Construção (materiais).
- **Estrutura de dados:** `InventoryData`: containers aninhados (peso, volume, slots),
  item data (peso, volume, tipo).
- **Risco:** gestão de containers aninhados e tempos; testes extensos.

---

## 6. Arquitetura Multiplayer-Ready

O que **já nasce preparado** no single-player, para o futuro co-op não exigir reescrita:

1. **Simulação desacoplada (Model/View):** simulação roda independente da apresentação.
   Em multiplayer, simulação será autoritativa no servidor; View será client-side.
   **Nenhum código de jogo precisa mudar** — só a camada de comandos/replicação.
2. **Comandos/intenções (CommandBus):** todas as ações do jogador (mover, atacar,
   equipar, construir) são enviadas como **comandos**, não chamadas diretas. Em
   multiplayer, comandos viram RPCs para o servidor. O single-player já usa o mesmo
   fluxo (comando → simulação), só localmente.
3. **UUIDs persistentes:** itens, zumbis, veículos, portas, edifícios já têm UUIDs.
   Permite replicação, persistência e reconciliação sem reescrita.
4. **Geração determinística por seed:** mundo (interiores, hordas base) gerado
   deterministicamente pelo seed. Clientes geram o mesmo mundo; o servidor só sincroniza
   o **estado diferencial** (alterações do jogador). Reduz tráfego e evita divergentes.
5. **Streaming independente de chunks:** cada jogador tem seu próprio buffer de chunks
   ativos. Em multiplayer, o servidor gerencia chunks por regiões de jogadores; a
   arquitetura de streaming já é por chunk, não global.
6. **Sincronização futura definida:**
   - **Relógio global do mundo:** servidor é a fonte de verdade (dia/noite, colapso).
     Clientes ajustam localmente.
   - **Clima:** servidor autoriza o clima global; clientes replicam.
   - **Hordas:** servidor simula hordas autoritativas; clientes recebem estado de
     hordas próximas (com AI LOD igual ao single-player).
   - **Energia/água/infraestrutura:** estado autoritativo no servidor, replicado por
     região.
   - **Inventários:** servidor autoritário para itens; clientes mostram o estado recebido.
7. **Previsão de migração:** separação `core/` (event bus, UUID, save, utils) é
   independente de jogo — o futuro servidor pode usar a mesma base, rodando a
   simulação sem a View.

---

## 7. Pipeline Visual Fotorrealista Viável

### 7.1 Renderizador e configuração
- **Forward+ renderer** (o mais adequado para PBR e pós-processamento no Godot 4).
- **Iluminação:**
  - **Bake de GI (lightmaps)** para interiores e fachadas (compensa a falta de RTGI
    global em larga escala).
  - Luz direta do sol (directional light) com **shadow masks** para exteriores; ciclo
    dia/noite dinâmico ajusta intensidade/cor.
  - Luz ambiente e luzes artificiais (internas, postes) com bake e probes.
- **Materiais PBR:** workflow **albedo + normal + roughness + metallic + AO**, texturas
  de alta resolução com mipmaps. Materiais para concreto sujo, tijolo, ferro enferrujado,
  asfalto, madeira, vidro.
- **Pós-processamento discreto:** bloom mínimo, vignette, depth of field (foco seletivo),
  adjust de cor/contraste, chuva/neblina via partículas e volumetrics leves.

### 7.2 Clima e ambiente
- **Ciclo dia/noite** com horário realista, posição do sol, cores de céu brasileiras.
- **Chuva tropical** (partículas + som no telhado, poças com reflexos), vento (afeta
  árvores, fiação, odor zumbi), neblina/sereno.
- **Sujeira/desgaste urbano:** texturas com sujeira, pó, graffiti, marcas de uso.

### 7.3 Áudio espacial
- **Áudio espacial 3D** para sons ambientais, passos, zumbis, motores, tiros.
- **Propagação por distância e oclusão acústica:** sons abafados por obstáculos,
  dentro/fora de edifícios, noite vs dia. Alimenta a IA zumbi (audição).

### 7.4 Aquisição/montagem de assets modulares (fluxo realista para quem depende de IA)

**Estratégia: kits modulares + asset packs + IA assistida.**

- **Kits modulares de ambiente:** asset packs de ambiente urbano (modular walls,
  portais, janelas, fachadas, muros, muretas, árvores, postes, fiação, sinalização) e
  montagem via regras de composição. Permite preencher a cidade sem modelar cada prédio.
- **Packs temáticos fronteiriços:** buscar/contratar packs com estética brasileira e
  fronteiriça (portões de ferro, casas muradas, fiação aérea, pontos de ônibus,
  farmácias, padarias, lojas de importados). Se não houver, montar um **kit base** e
  variationar por cor/textura/material.
- **Assets fotorrealistas:** bibliotecas de texturas PBR e modelos 3D; IA pode ajudar
  a gerar/adaptar texturas e variações, mas a validação visual é por screenshot.
- **Fluxo de pipeline:**
  1. Definir **kit base** (cada elemento modular com seus materiais).
  2. Importar no Godot com configuração de materials/textures.
  3. **Bake de iluminação** para kits e fachadas.
  4. Monte interiores via **regras de composição + seed**.
  5. **Otimização:** MultiMesh para repetições, LOD, impostors.
  6. **Validação:** screenshots comparativos + metas de FPS no hardware-alvo.
- **Importante:** o fluxo é **kit-driven, não arte-sanal-per-building**. A única via
  viável para cidade real + desenvolvimento por IA.

---

## 8. Roadmap Incremental em Fases

Cada fase tem **objetivo, o que entra, critérios de aceite ("pronto quando...") e
checklist de tarefas atômicas**. As tarefas são os pedidos à IA de programação — uma
por uma, com teste GUT ao final de cada grupo.

### Fase 0 — Fundação / Arquitetura
- **Objetivo:** espinha dorsal técnica para tudo que vem depois.
- **O que entra:** EventBus, UUID, CommandBus, separação Model/View, estrutura de
  pastas, convenções, sistema de persistência de chunks (sem conteúdo), pipeline de
  teste GUT (já existe).
- **Pronto quando:**
  - EventBus com canais tipados funciona e é testado.
  - UUIDs gerados e persistidos.
  - Um comando simples ("mover") passa por CommandBus → simulação → evento.
  - Estrutura de pastas pronta; CI de testes passando.
- **Checklist atômico:**
  1. Implementar EventBus + canais tipados.
  2. Implementar Gestor de UUIDs.
  3. Implementar CommandBus + exemplo de comando.
  4. Criar estrutura de pastas e convenções (documento).
  5. Criar sistema de persistência de chunks (estado vazio).
  6. Testes GUT para cada módulo.

### Fase 1 — Personagem + Câmera + HUD Diegético + 1 Casa Realista Enterável
- **Objetivo:** primeiro pedaço imersivo e jogável.
- **O que entra:** Player character (movimentação, animação), CameraRig 1ª/3ª com
  anti-peek, HUD diegético (vida/estamina/botão inventário), uma casa fronteiriça
  (fachada + interior) com porta, geração determinística de interior, persistência.
- **Pronto quando:**
  - Player move, alterna câmera, e a 3ª pessoa não revela o que a 1ª não ve (teste).
  - Vida/estamina aparecem discretamente; inventário abre.
  - Entrar na casa carrega o interior sem tela de carregamento; reabrir preserva alterações.
- **Checklist atômico:**
  1. Player character com movimento e animação.
  2. CameraRig 1ª/3ª com transição.
  3. Sistema anti-peek (raycast + ângulo) + teste.
  4. HUD diegético (vida/estamina/botão inventário).
  5. Modelo de casa fronteiriça (fachada).
  6. Interior determinístico por seed.
  7. Persistência de alterações da casa (UUIDs da planta, save/load automático
     no unload/reload, estados de portas/portão e volume interno/externo).

#### Conclusão da Fase 1 — Checklist 7 (persistência da casa)

- `BuildingPersistence` registra portas, janelas e portões usando os UUIDs
  determinísticos gerados pela planta; o método legado `register_element`
  permanece compatível para sistemas que ainda geram UUID localmente.
- O save da casa atualiza somente a entrada do edifício dentro do `ChunkState`
  existente, preservando as outras construções que compartilham o mesmo chunk.
- `HouseSystem.save_house` captura estado aberto/trancado de portas e portões;
  `unload_house` salva antes de remover a cena/cache. Ao recriar a casa, o estado
  é aplicado novamente aos nós correspondentes pelo UUID.
- O volume `HouseInteriorVolume` usa a âncora `area_interior` da planta e emite
  `WORLD/house_interior_entered` e `WORLD/house_interior_exited`; ele não pausa
  o mundo nem depende da câmera/HUD.
- A geometria base da casa continua determinística e é reconstruída localmente;
  apenas o estado diferencial é salvo. Janelas têm registro estável, mas a
  mecânica de quebrar/reparar vidro permanece para uma fase posterior.

#### Decisões de implementação — Checklist 4 (HUD diegético)

- `HudData` armazena vida e estamina normalizadas entre 0 e 1, além dos estados
  críticos; `HudSystem` lê `PlayerState` e fornece o snapshot à `HudView`.
- Os máximos de vida e estamina ficam em `PlayerState`; a HUD protege a normalização
  contra valores negativos, acima do máximo e máximos inválidos.
- A estamina já é consumida pelo movimento e recuperada quando o personagem para.
  Não foi criada corrida por Shift nem alterada a regra atual de movimento.
- `HudView` é um `CanvasLayer` independente. Barras, mira e instruções ignoram
  mouse; somente o botão e o painel do inventário recebem interação.
- `Tab` e `I` acionam `toggle_inventory`. Abrir libera o cursor e bloqueia o
  olhar por mouse; fechar recaptura o cursor e reativa a câmera. `Esc` fecha
  primeiro o inventário e, quando fechado, libera o cursor.
- O mundo não é pausado. A intenção de visibilidade mantém o evento legado
  `PLAYER/inventory_toggled` e também publica
  `INVENTORY/inventory_visibility_changed` para integração futura.
- O painel é apenas placeholder; `src/systems/inventory/` continua sem backend
  de itens, peso, volume ou recipientes.
- Na cena de teste, o jogador nasce fora do lote, alinhado com o portão frontal.
  `E` envia a intenção `interact` pelo CommandBus; o raycast valida alvo, direção
  e oclusão, enquanto o alcance é medido a partir do jogador (não da câmera em 3ª pessoa).
- Ícones de vida, estamina e mochila são desenhados por `HudIcon` em geometria
  vetorial, sem depender de glifos especiais ou da cobertura da fonte do sistema.

### Fase 2 — Um Quarteirão Real com Streaming
- **Objetivo:** escalar para um pedaço de cidade real com streaming.
- **O que entra:** dados OSM/GeoJSON de **Ponta Porã**, conversão para chunks, geração
  de ruas, vários tipos de edifícios, **Avenida Internacional como cenário principal**,
  streaming de chunks, culling/HLOD/impostors.
- **Pronto quando:**
  - Um quarteirão real (ruas, casas, prédios, comércio fronteiriço) renderiza e é
    explorado sem loading.
  - Chunks carregam/descarregam ao se mover, sem queda de FPS abaixo da meta.
  - Prédios distantes aparecem como impostors.
- **Checklist atômico:**
  1. Converter GeoJSON/OSM de Ponta Porã em dados de cidade.
  2. Implementar gerenciador de chunks + streaming.
  3. Gerar ruas e traçado.
  4. Implementar tipologias de edifícios (fachadas).
  5. Implementar streaming por distância.
  6. Otimização: MultiMesh, culling, impostors.
  7. Testes de desempenho (meta de FPS).

### Fase 3 — IA Sensorial + Combate/Armas + Fisiologia/Medicina
- **Objetivo:** núcleo da sobrevivência.
- **O que entra:** zumbis (lentos + sprinters), sentidos (visão/audição/olfato), AI LOD,
  armas de fogo, combate corpo a corpo, fisiologia (fome/sede/sono/estamina), medicina
  (ferimentos por parte do corpo), psicologia básica.
- **Pronto quando:**
  - Zumbis detectam o jogador por som/visão/olfato e atacam; horda simples age em grupo.
  - Armas de fogo têm carregador/câmara/recuo/panes; corpo a corpo funciona.
  - Fome/sede/sono afetam o jogador; ferimentos por zona tratam-se com itens.
- **Checklist atômico:**
  1. Zumbi básico (movimento, ataque).
  2. Sistema de sentidos (visão/audição/olfato).
  3. AI LOD (física/estatístico/massa).
  4. Horda (aglomeração, migração).
  5. Armas de fogo (carregador, câmara, recuo, panes).
  6. Combate corpo a corpo.
  7. Fisiologia (fome, sede, sono, estamina).
  8. Medicina (ferimentos por zona, tratamento).
  9. Psicologia básica (pânico/estresse).
  10. Testes GUT por sistema.

### Fase 4 — Bairro Completo + Colapso Dia 0 + Veículos
- **Objetivo:** bairro jogável completo, colapso da cidade e veículos.
- **O que entra:** mais tipologias (farmácia, padaria, mercado, oficina, posto,
  delegacia, prédios altos, lojas de importados, postos de combustível), sistema de
  colapso (energia/água/gás/sinal, deterioração), veículos detalhados, NPCs do Dia 0,
  inventário completo com containers aninhados.
- **Pronto quando:**
  - Bairro completo explorable (todos os tipos de edifício, interiores variados).
  - Colapso progredindo: energia/água/gás/sinal desligando, comida deteriorando.
  - Veículo dirigível, com danos, combustível, porta-malas, barulho atraindo zumbis.
  - NPCs do Dia 0 vivem, fogem, saqueam.
- **Checklist atômico:**
  1. Expandir tipologias de edifícios + interiores.
  2. Sistema de colapso (infraestrutura).
  3. Deterioração de comida (geladeira/freezer).
  4. Veículos (peças, combustível, ignição).
  5. Danos de colisão ao jogador.
  6. Inventário com containers aninhados.
  7. NPCs do Dia 0 (comportamento básico).
  8. Testes e ajuste de performance.

### Fase 5 — Ofícios/Construção/Rural/NPCs Avançados
- **Objetivo:** profundidade sistêmica completa.
- **O que entra:** ofícios (carpintaria, alvenaria, serralheria, elétrica, encanamento,
  costura), construção/barricadas, agricultura/hortas, caça/pesca/foraging, culinária,
  NPCs sobreviventes (necessidades, comércio, hostilidade), progressão de habilidades
  com livros/TV/rádio.
- **Pronto quando:**
  - Barricar portas/janetas funciona e persiste.
  - Ofícios permitem criar/reparar itens e infraestrutura.
  - Hortas produzem, culinária funciona (com intoxicação possível).
  - NPCs sobreviventes têm necessidades, negociam ou atacam.
- **Checklist atômico:**
  1. Sistema de construção (barricadas, estruturas).
  2. Ofícios (cada um modular).
  3. Agricultura (hortas, solo/água/sol).
  4. Caça/pesca/foraging.
  5. Culinária (preparo, queima, intoxicação).
  6. NPCs sobreviventes (necessidades, relação, comércio).
  7. Progressão de habilidades (prática + livros/TV/rádio).
  8. Testes por sistema.

### Fase 6 — Expansão para Cidade Inteira e Otimização
- **Objetivo:** escalar para a cidade completa (Ponta Porã + Pedro Juan Caballero) com
  performance estável.
- **O que entra:** geração de cidade completa, streaming em larga escala, otimização
  final, LODs, impostors de horda, balanceamento, progressão de colapso madura.
- **Pronto quando:**
  - Cidade completa (todos os chunks) explorable sem loading.
  - FPS estável na meta do hardware-alvo em cenários cheios.
  - Hordas grandes funcionam sem derreter a CPU.
  - Colapso completo e balanceado.
- **Checklist atômico:**
  1. Gerar cidade completa (chunks).
  2. Streaming em larga escala.
  3. Otimização de rendering (LOD, impostors, MultiMesh).
  4. Otimização de IA (hordas em massa).
  5. Balanceamento final.
  6. Testes de carga e desempenho.

### Fase 7 — Multiplayer Online (Co-op)
- **Objetivo:** co-op online aproveitando a arquitetura multiplayer-ready.
- **O que entra:** servidor autoritativo, replicação de comandos, sincronização de
  mundo/clima/hordas/inventário, streaming por jogador.
- **Pronto quando:**
  - Dois jogadores podem entrar no mesmo mundo, ver e interagir.
  - Simulação é autoritativa no servidor.
  - Hordas, clima, relógio e inventário sincronizados.
- **Checklist atômico:**
  1. Servidor autoritativo de simulação.
  2. Replicação de comandos.
  3. Sincronização de mundo (relógio, clima).
  4. Sincronização de hordas.
  5. Sincronização de inventário.
  6. Streaming de chunks por jogador.
  7. Testes de rede e desempenho.

---

## 9. Regras de Governança para Programar com IA

Regras fixas para manter o projeto saudável ao longo de meses de desenvolvimento por IA:

1. **Um módulo por pedido.** Nunca pedir a IA para implementar vários sistemas juntos.
   Cada tarefa atômica do roadmap é um pedido separado, com contexto explícito do
   contrato de dados.
2. **Tamanho máximo de script.** Scripts acima de ~300–400 linhas devem ser divididos.
   IA mantém melhor qualidade em módulos pequenos e focados.
3. **Contratos antes de código.** Antes de qualquer implementação, a IA deve declarar:
   entradas, saídas, eventos emitidos, dados de estrutura. Validar o contrato antes do código.
4. **Teste-first.** Cada sistema vem com seu teste GUT isolado antes ou junto da
   implementação. Sem teste passando, a tarefa não é "pronta".
5. **Git discipline.** Cada tarefa atômica = um commit com mensagem clara. Sem misturar
   sistemas no mesmo commit. Ramo por fase.
6. **Não inventar APIs.** A IA deve consultar a documentação oficial do Godot 4.7.2
   antes de usar qualquer API. Se houver dúvida, confirmar — não adivinhar.
7. **Nenhuma mecânica descoberta.** Se uma mecânica do escopo for complexa, ela
   permanece no roadmap na fase correta, com a arquitetura preparando o terreno —
   nunca removida silenciosamente.
8. **Dados fora do código.** Tabelas (itens, armas, doenças, receitas, profissões) em
   JSON/Resources, não hardcoded. Permite balanceamento e ajuste sem tocar em lógica.
9. **Validação visual por screenshot.** Para qualquer sistema visual (câmera, HUD,
   ambiente), exigir screenshot do jogo em execução, não apenas "o código compila".
10. **Revisão de dependências.** Nenhum script importa outro sistema diretamente — só
    via EventBus/CommandBus. IA deve seguir a camada (Simulation não toca View).
11. **Documentar decisões.** Decisões de arquitetura e trade-offs ficam registradas
    (neste PLAN + BASELINE) para que a IA de fases posteriores não reinvente o que já
    foi definido.
12. **Metas de performance como aceitação.** Fase só é aceita quando atinge a meta de
    FPS do hardware-alvo — não só quando "funciona".
