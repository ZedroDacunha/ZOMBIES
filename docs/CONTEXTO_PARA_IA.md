# ZOMBIES — Documento de contexto para continuidade por outra IA

**Atualizado em:** 31/12/2026  
**Projeto:** ZOMBIES  
**Repositório:** https://github.com/ZedroDacunha/ZOMBIES  
**Branch principal:** `main`  
**Commit atual confirmado:** `df6276e5bf9d9aecfaaa99e5df2388a7c3488821`  
**Última entrega relevante:** PR #56 — correção de espessura das paredes, requadros, embutimento das esquadrias e fechamento do oitão.  
**Estado da entrega:** PR mesclado; testes Godot/GUT e publicação Web pós-merge aprovados.

> **Instrução prioritária para qualquer IA que assumir o projeto:** leia este documento inteiro antes de editar. Confirme o estado atual do repositório e da `main`, pois commits e branches podem ter avançado depois da data deste arquivo. Não trate este documento como substituto da auditoria do código atual. Ao terminar sua própria sessão, atualize este mesmo documento acrescentando uma nova entrada em “Histórico de continuidade” e preenchendo o “Registro obrigatório da próxima IA”. Nunca apague os registros anteriores.

---

## 1. Papel esperado da IA

Atue como engenheiro sênior de Godot 4.x, com domínio de GDScript tipado, geometria 3D procedural, arquitetura desacoplada, testes GUT e pipeline GitHub Actions.

O objetivo do projeto é desenvolver um jogo de sobrevivência 3D chamado **ZOMBIES**. A casa térrea de teste é uma das áreas de trabalho atuais. O projeto usa escala métrica real: **1 unidade Godot = 1 metro**.

A cena de referência desta etapa é `scenes/house_test.tscn`, e o código da construção procedural fica principalmente em `src/world/buildings/procedural/`.

### Forma de trabalho esperada

1. Antes de editar, consulte `main`, os arquivos atuais, os testes e o histórico recente de PRs.
2. Faça alterações localizadas e tipadas em uma branch nova baseada na `main` atualizada.
3. Abra PR com resumo, escopo, riscos e testes executados.
4. Só faça merge depois de todas as verificações obrigatórias passarem. Se falharem, leia os logs, corrija a causa e rode a suíte completa novamente.
5. Depois do merge, confirme que `main` aponta para o commit esperado e que os workflows pós-merge concluíram.
6. Faça conferência visual no jogo publicado ou em build executável. **Não declare validação visual se apenas os testes headless passaram.**
7. No final, atualize este documento para a próxima IA, conforme a seção 10.

Não faça alterações amplas ou não relacionadas sem necessidade. Preserve comportamento existente, compatibilidade de cenas, colisões, persistência e interações.

---

## 2. Estado atual do repositório

- **Repositório:** `ZedroDacunha/ZOMBIES`
- **Branch de produção:** `main`
- **Commit `main` confirmado em 31/12/2026:** `df6276e5bf9d9aecfaaa99e5df2388a7c3488821`
- **PR #56:** https://github.com/ZedroDacunha/ZOMBIES/pull/56
- **Branch usada no PR #56:** `fix/house-masonry-reveals-and-window-embed` (já mesclada; não continuar trabalhando nela)
- **Jogo publicado:** https://zedrodacunha.github.io/ZOMBIES/

O PR #56 foi mesclado por *squash*. SHA do commit de merge: `df6276e5bf9d9aecfaaa99e5df2388a7c3488821`.

### Verificações pós-merge confirmadas

| Verificação | Execução | Resultado |
|---|---:|---|
| Godot testing na `main` | `52969742636` | **success** |
| Deploy Web / GitHub Pages na `main` | `52969742625` | **success** |
| GUT reportado pelo job `test` | `164002503138` | **295/295 testes** |
| Asserções GUT | execução `52969742636` | **3.212 asserções** |
| Smoke test da cena principal | mesmo workflow Godot | **success** |

O job Godot foi executado com **Godot 4.7.2 stable**, em modo headless, via GitHub Actions. O GUT reportou 295 testes aprovados, zero falhas e 3.212 asserções.

### Histórico recente de PRs relevantes

- **PR #56 — atual:** geometria métrica das paredes, requadros fechados, esquadrias embutidas, batente/guarnições e cobertura. Mesclado no commit indicado acima.
- **PR #55:** `fix/house-wall-corner-continuity`; adicionou sobreposição de 12 mm nos extremos de trechos de parede para fechar frestas de canto. O PR #56 refinou essa regra: a sobreposição fica somente nos extremos reais de parede, nunca nas bordas dos vãos.
- **PR #54:** aumentou a parede externa para 30 cm e reduziu o relevo da guarnição. O requisito posterior e mais recente do usuário voltou a estabelecer **20 cm** para paredes externas e muros; o PR #56 corrigiu o plano e os testes para 20 cm.
- PRs anteriores do projeto trataram de portas, controles mobile e câmera. Não reverter esses trabalhos incidentalmente.

---

## 3. Escopo e restrições do trabalho recente

O pedido mais recente foi corrigir a construção da casa térrea brasileira, sobretudo:

- espessura/camada interna e externa das paredes;
- fechamento sólido dos quatro lados internos dos vãos (*reveals/requadro/boneca*);
- embutimento de marcos, folhas, vidros, grades e chumbadores;
- batente e alisar da porta;
- rodapé junto à porta;
- topo da parede e encontro com laje/telhado, sem degraus nem elementos invadindo o interior.

### Sistemas que não deveriam ser alterados

O pedido explicitamente excluiu mudanças em:

- personagem;
- câmera;
- HUD;
- interação da porta (`E`);
- `anti_peek_system.gd`.

O PR #56 não modificou esses sistemas.

### Arquivos auditados antes da implementação

- `src/world/buildings/procedural/house_mesh_builder.gd`
- `src/world/buildings/procedural/house_plan.gd`
- `src/world/buildings/procedural/house_plan_builder.gd`
- `src/world/buildings/procedural/house_wall_geometry.gd`
- `src/world/buildings/procedural/house_roof_builder.gd`
- `src/world/buildings/procedural/house_exterior_detail_builder.gd`
- `test/unit/test_house_plan.gd`
- `test/unit/test_house_test_scene.gd`

`house_materials.gd` não existe no local auditado. Os materiais PBR são produzidos pelo sistema de superfícies (por exemplo, `HouseSurfaceFactory` / `house_surface_factory.gd`). `house_state.gd` e `house_system.gd` foram consultados no diagnóstico e não precisaram ser alterados para essa correção geométrica.

---

## 4. Diagnóstico que motivou o PR #56

A auditoria identificou estes problemas concretos:

1. **Espessura externa incompatível:** `HousePlan.outer_wall_thickness` estava em `0.30`, embora o requisito atual pedisse `0.20 m`.
2. **Janela demasiado profunda:** `_build_windows()` em `house_mesh_builder.gd` posicionava o marco em torno de 80% da espessura, deixando pouca alvenaria interna e expondo a lateral escura da esquadria.
3. **Grade/chumbadores sem limite interno suficientemente garantido:** `_build_window_security_grille()` calculava suportes com base no plano da grade; faltava limite explícito e teste para garantir que nenhum suporte atravessasse a face interna.
4. **Marco da porta com verga prolongada:** `_build_door_static_frame()` prolongava a verga 4,5 cm para cada lado do vão. O alisar tinha 8 mm de profundidade, abaixo do padrão desejado.
5. **Rodapé sem tratamento dedicado para a guarnição:** faltava construir/validar o rodapé interno separado, com interrupção no limite externo do alisar.
6. **Laje deslocada abaixo do topo da parede:** `_build_sealed_ceiling()` centralizava a laje em `floor_height + 0.03` com 18 cm de espessura, resultando em face inferior 6 cm abaixo do topo da parede.
7. **Oitão plano:** `_build_gable()` gerava um triângulo plano e usava `CULL_DISABLED`, em vez de um sólido fechado com profundidade real.

---

## 5. O que foi implementado no PR #56

### 5.1 Espessura métrica

- `HousePlan.outer_wall_thickness` mudou de `0.30` para **`0.20 m`**.
- Paredes internas continuam com **`0.15 m`**.
- Testes passaram a exigir 20 cm nas paredes externas/muros e 15 cm nas divisórias.
- A expectativa do teste da soleira foi atualizada para o recuo/profundidade correspondente à espessura externa de 20 cm: posição Z `3.15` e profundidade `0.50 m`.

### 5.2 Parede sólida com seis faces e materiais separados

Em `house_wall_geometry.gd`:

- `place_box_from_bounds()` recebeu um parâmetro opcional `face_materials`.
- Quando há UV métrico e seis materiais, gera seis superfícies independentes na mesma malha fechada.
- Foram adicionadas rotinas auxiliares para criar cada face com winding/normais definidos.
- A meta é evitar uma pele interna sobreposta e evitar depender de `CULL_DISABLED` para esconder faces invertidas.

Em `house_mesh_builder.gd`:

- há materiais separados para acabamento externo, acabamento interno, requadro e rodapé;
- `_wall_face_materials()` organiza os materiais das seis faces;
- `_build_wall_with_openings()` segmenta a parede em torno das portas e janelas;
- as faces dos quatro lados da abertura são produzidas como faces dos volumes de parede correspondentes;
- a sobreposição de canto de 12 mm, introduzida no PR #55, permanece só nos extremos reais dos trechos de parede, sem invadir os limites dos vãos.

### 5.3 Janela embutida

Em `_build_windows()`:

- marco da janela usa `n = -0.02 m` até `n = +0.06 m`, contido dentro da parede externa de 20 cm;
- isso deixa cerca de 8 cm entre o plano interno da esquadria e a face interna da alvenaria;
- trilhos foram posicionados em planos `n = -0.006` e `n = +0.034`;
- folha frontal foi centralizada em `n = +0.036` e traseira em `n = -0.004`, com sua espessura mantida dentro do intervalo da esquadria;
- peitoril continua predominantemente para o lado externo da parede.

### 5.4 Grade e chumbadores

Em `_build_window_security_grille()`:

- barras e travessas ficam fora da face externa;
- os chumbadores usam limites explícitos, começando em `n >= 0.05 m` ou no limite equivalente definido pela espessura da parede;
- a suíte nova verifica vértices de grade/suportes em todas as janelas testadas, impedindo que atravessem a face interna.

### 5.5 Porta, alisares e rodapé

Em `_build_door_static_frame()`:

- montantes e verga continuam atravessando a espessura inteira da parede, `[-0.10, +0.10] m`;
- a verga foi alinhada à largura exata do vão, sem prolongamento adicional;
- guarnições continuam com 6 cm de largura e passaram a ter 16 mm de profundidade, com deslocamento de 2 mm em relação à face de referência;
- a folha, o pivô, a colisão e a interação `E` foram preservados.

Rodapé interno:

- altura de 9 cm;
- projeção aproximada de 17 mm;
- segmentos interrompidos no limite externo do alisar, para não atravessar a guarnição.

### 5.6 Laje e oitão

- Face inferior da laje alinhada a `plan.floor_height`.
- Laje continua com 18 cm de espessura.
- O oitão foi convertido em prisma sólido de 20 cm de espessura, em vez de triângulo plano.
- Foi removida a dependência de `CULL_DISABLED` para esconder a geometria do oitão.

---

## 6. Arquivos modificados no PR #56

Somente estes seis arquivos foram modificados:

1. `src/world/buildings/procedural/house_mesh_builder.gd`
2. `src/world/buildings/procedural/house_wall_geometry.gd`
3. `src/world/buildings/procedural/house_plan.gd`
4. `src/world/buildings/procedural/house_roof_builder.gd`
5. `test/unit/test_house_plan.gd`
6. `test/unit/test_house_test_scene.gd`

Não foram alterados personagem, câmera, HUD, interação da porta, `anti_peek_system.gd`, estado/sistema da casa ou persistência.

---

## 7. Testes GUT e histórico de correções

Durante o desenvolvimento, as primeiras execuções falharam. Isso não foi ocultado: os logs foram consultados e as expectativas/testes foram corrigidos antes do merge.

Falhas intermediárias identificadas:

- teste de UV ainda assumia uma única superfície por malha;
- contagem mínima de vértices do oitão assumia a quantidade do antigo triângulo plano;
- teste da cena da casa ainda esperava soleira em Z `3.20` e profundidade `0.60 m`, valores ligados à espessura anterior de 30 cm.

Correções realizadas:

- iteração sobre todas as superfícies para contar UVs;
- contagem de vértices compatível com o prisma fechado;
- expectativa da soleira atualizada para Z `3.15` e profundidade `0.50 m`;
- testes geométricos adicionais para faces, janelas, grades, chumbadores, vãos, batente, guarnição, rodapé e cobertura.

**Resultado final real no commit mesclado:**

```text
Godot Engine 4.7.2 stable
Tests:         295
Passing Tests: 295
Failing Tests: 0
Assertions:    3212
```

Smoke test da cena principal: aprovado.  
Deploy Web pós-merge: aprovado.

Os workflows finais pós-merge foram:

- Godot testing: https://github.com/ZedroDacunha/ZOMBIES/actions/runs/52969742636
- Deploy Web: https://github.com/ZedroDacunha/ZOMBIES/actions/runs/52969742625

---

## 8. O que ainda NÃO foi comprovado visualmente

**A inspeção visual em navegador não foi concluída.** A ferramenta de navegador conectada retornou erro de ausência do contexto de navegador de origem. Portanto:

- não afirmar que os defeitos visuais foram eliminados 100% apenas porque os testes passaram;
- não afirmar que a casa foi aberta/inspecionada visualmente após o merge;
- a publicação Web foi confirmada pelo workflow, mas a imagem renderizada ainda precisa ser conferida por uma pessoa/IA com navegador ou build visual acessível.

### Checklist visual pendente

1. Olhar a janela por dentro e de lado: o requadro de alvenaria deve esconder as laterais escuras da esquadria.
2. Inspecionar a parede à esquerda da janela: não devem existir pontos pretos, barras ou suportes atravessando a face interna.
3. Testar a porta aberta e fechada: batente sem bloco escuro saltado; folha e interação preservadas; rodapé alinhado à guarnição.
4. Olhar o encontro parede–teto, especialmente acima da janela e da porta: sem escadinha, telha, ripa, oitão ou viga invadindo o interior abaixo da laje.
5. Conferir a fachada externa: espessura, grade, chumbadores e peitoril.

### Cobertura de testes que a próxima IA pode fortalecer

Antes de considerar a inspeção geométrica completamente encerrada, vale revisar se os testes automatizados cobrem também:

- ambas as águas do telhado (`RoofTilesLeft` **e** `RoofTilesRight`), não apenas a instância usada no teste principal;
- toda a geometria relevante de beiral, calha, telhas, rufos/oitões e underlay, com a região interna derivada do `HousePlan`, não apenas limites fixos;
- direção das normais de cada uma das seis faces em todos os eixos/orientações de parede, comparando com a normal externa esperada, e não apenas comparando a normal geométrica com a normal armazenada;
- os quatro lados de cada abertura de porta e janela em todas as paredes/orientações, não somente uma janela de fachada;
- vertices globais de todas as barras, travessas e suportes de grade.

Isso é uma oportunidade de reforço de cobertura; não invalida o resultado final aprovado do PR #56.

---

## 9. Próximos passos sugeridos

Ordem recomendada para a IA seguinte:

1. Atualizar o repositório local/remoto e confirmar se `main` ainda está no commit `df6276e...` ou se já existem novos commits.
2. Obter/abrir a cena `scenes/house_test.tscn` no editor Godot ou executar uma build visual acessível; fazer os cinco passos do checklist visual.
3. Registrar prints internos, laterais e externos como evidência de inspeção (não é necessário adicioná-los ao repositório sem autorização).
4. Se algo ainda estiver errado, reproduzir, localizar a peça exata e corrigir somente o sistema geométrico pertinente.
5. Fortalecer os testes de orientação das paredes e de ambas as águas do telhado, se ainda não estiverem cobertos.
6. Usar nova branch a partir da `main` atualizada, abrir PR, aguardar os checks, corrigir falhas e mesclar somente com tudo aprovado.
7. Depois do merge, verificar novamente workflows pós-merge e fazer inspeção visual real.
8. Atualizar este documento conforme a seção seguinte.

Não mude escala métrica, espessuras definidas pelo usuário ou interações existentes por preferência própria. Se o usuário mudar os requisitos, registre a mudança e atualize os testes correspondentes.

---

## 10. Obrigação da próxima IA: registrar o que fez para a IA seguinte

**Esta seção é uma regra de continuidade, não uma sugestão.** Toda IA que trabalhar no ZOMBIES deve deixar um registro útil para a IA que assumir depois dela.

Antes de encerrar uma sessão de trabalho:

1. Releia este documento para evitar contradizer decisões antigas.
2. Atualize os dados de estado: data, branch, SHA de `main`, PRs criados/mesclados e workflows relevantes.
3. Acrescente uma nova entrada no “Histórico de continuidade”, sem apagar as entradas anteriores.
4. Liste todos os arquivos alterados e explique o motivo de cada alteração.
5. Registre testes realmente executados, comandos/workflow IDs, quantidade de testes e asserções, resultados e falhas conhecidas.
6. Diga claramente o que foi validado visualmente e o que não foi. Não invente prints, inspeções ou resultados.
7. Liste problemas restantes, riscos, decisões pendentes e o próximo passo recomendado.
8. Se não puder editar o arquivo diretamente, forneça a atualização completa para o usuário salvar e declare que o documento não foi atualizado no repositório.

### Modelo obrigatório para a próxima entrada

Copie e preencha este bloco ao final do documento:

```markdown
### Sessão — AAAA-MM-DD — [objetivo da sessão]

**IA/agente:** [identificação opcional]  
**Branch:** `[branch]`  
**Commit inicial:** `[SHA]`  
**Commit final:** `[SHA]`  
**PR:** [número e URL, ou “não criado”]  
**Estado do merge:** [não iniciado / aberto / mesclado / bloqueado]

**O que foi feito:**
- [mudança concreta e por quê]
- [mudança concreta e por quê]

**Arquivos alterados:**
- `caminho/arquivo.gd` — [resumo]

**Testes e validações:**
- [nome do comando/workflow] — [resultado exato]
- [quantidade de testes e asserções]
- [falhas encontradas e como foram resolvidas]

**Validação visual:**
- [o que foi realmente aberto/observado]
- [o que não foi possível validar]
- [links/prints, se existirem]

**Restrições preservadas:**
- [personagem/câmera/HUD/interação/anti-peek, conforme escopo]

**Pendências e riscos conhecidos:**
- [item concreto]

**Próxima ação recomendada:**
- [uma próxima tarefa objetiva]
```

---

## 11. Histórico de continuidade

### Sessão — 2026-12-31 — correção de paredes, requadros e esquadrias (PR #56)

**Branch:** `fix/house-masonry-reveals-and-window-embed`  
**PR:** https://github.com/ZedroDacunha/ZOMBIES/pull/56  
**Commit final mesclado:** `df6276e5bf9d9aecfaaa99e5df2388a7c3488821`  
**Estado:** mesclado na `main` e publicado.

**O que foi feito:**

- Alterada a espessura externa de 30 cm para 20 cm, mantendo divisórias em 15 cm.
- Adicionada criação de seis superfícies por parede métrica para separar faces externa, interna e requadros.
- Ajustada a segmentação dos vãos para não aplicar a sobreposição de canto nos limites de portas/janelas.
- Embutido o marco da janela entre `n=-0.02 m` e `n=+0.06 m`; reposicionados trilhos, folhas de vidro e chumbadores.
- Alinhado o marco da porta à parede; removido prolongamento da verga e ajustada profundidade do alisar para 16 mm.
- Criado rodapé interno de 9 cm com interrupção antes da guarnição.
- Alinhada a face inferior da laje ao topo das paredes e convertido o oitão em prisma de 20 cm.
- Acrescentados testes GUT para espessura, seis faces, requadros, janela, grade/chumbadores, porta, rodapé e cobertura.

**Arquivos alterados:**

- `src/world/buildings/procedural/house_mesh_builder.gd`
- `src/world/buildings/procedural/house_wall_geometry.gd`
- `src/world/buildings/procedural/house_plan.gd`
- `src/world/buildings/procedural/house_roof_builder.gd`
- `test/unit/test_house_plan.gd`
- `test/unit/test_house_test_scene.gd`

**Testes:** Godot 4.7.2 stable; GUT 295/295; 3.212 asserções; smoke test da cena principal aprovado; Deploy Web pós-merge aprovado.

**Validação visual:** não concluída. Tentativa de usar o navegador conectado falhou porque não havia contexto de navegador de origem. É obrigatório realizar a inspeção no Godot ou build visual antes de afirmar que os defeitos desapareceram visualmente.

**Restrições preservadas:** personagem, câmera, HUD, interação da porta (`E`) e `anti_peek_system.gd` não foram alterados.

**Próxima ação:** abrir a casa no Godot e executar o checklist visual da seção 8; fortalecer testes para ambas as águas do telhado e para as normais de todas as orientações de parede.

---

## 12. Instrução curta para copiar ao iniciar uma nova IA

> Leia primeiro este documento inteiro. Depois confira o estado real da `main` e os arquivos atuais antes de editar. Continue o trabalho sem repetir tarefas já mescladas. Preserve os limites de escopo registrados. Trabalhe com branch + PR + GUT/CI; corrija toda falha antes de mesclar. Não alegue validação visual sem abrir o jogo. **Antes de terminar, atualize o documento de contexto com o que você fez, arquivos, commits/PRs, testes, validação visual, pendências e a próxima ação para a IA seguinte.**
