# Baseline Congelado — ZOMBIES

Documento oficial de baseline do projeto. Decisões travadas em 2026-12-28/29.
Qualquer mudança neste arquivo requer justificativa técnica registrada em commit.

## 1. Engine e ferramenta de testes

| Item | Definição |
|---|---|
| **Engine** | **Godot 4.7.2** (stable) |
| **Linguagem** | GDScript 4.x, tipagem estática obrigatória |
| **Testes** | **GUT 9.7.1** (plugin em `addons/gut`) |
| **CI** | GitHub Actions — `.github/workflows/godot-tests.yml` (`croconut/godot-tester@v5.2`) |

### Justificativa da versão

- A versão mais recente do Godot é **4.8-stable**, mas o GUT mais recente (9.7.1) tem
  suporte oficial documentado apenas até **Godot 4.7.x** — não há release oficial do
  GUT para 4.8.
- O pipeline de testes automatizado é o pilar da governança de desenvolvimento por IA
  ("sem teste passando, não é pronto"). A combinação escolhida é a **mais recente com
  suporte oficial**: Godot 4.7.2 + GUT 9.7.1.
- Se o GUT lançar suporte a 4.8 posteriormente, o upgrade é de uma linha (version bump).

### Validação

CI validado (run de push, 2026-12-29):

```
Godot version:  4.7.2
GUT version:  9.7.1
Tests  4 | Passing 4 | Asserts 5
Passrate:  1
Success:  true
```

## 2. Cidade / cenário

| Item | Definição |
|---|---|
| **Cidade protótipo** | **Ponta Porã (MS)**, Brasil |
| **Fronteira** | **Pedro Juan Caballero** (Paraguai) — conurbação binacional |
| **Dados de mapa** | OpenStreetMap (Overpass API) → GeoJSON → chunks |

### Contexto real do cenário (base para o pipeline de assets e IA)

- **Conurbação binacional**: ~220 mil habitantes somando os dois lados; **fronteira
  seca de ~11 km** sem barreiras físicas.
- **Avenida Internacional**: eixo central da integração; fiscalização policial/aduaneira
  apenas em pontos específicos. **Será o cenário do primeiro quarteirão (Fase 2).**
- **Comércio de fronteira**: lojas de importados, casas de câmbio, comércio popular de
  vestuário (~40% da oferta), galpões.
- **Redes nacionais**: Gazin, Daron, Magazine Luiza, Boticário, Farmácias Pague Menos.
- **Serviços**: postos de combustível, agências bancárias, hotéis, postos de saúde/
  hospitais, delegacias, escolas, igrejas.
- **Comércio de bairro**: mercados, açougues, padarias, bares, oficinas mecânicas.
- **Identidade cultural**: tereré, herança da erva-mate ("Princesinha dos Ervais"),
  portunhol e guarani no cotidiano — elementos diegéticos para NPCs e ambientação.
- **A linha internacional** é elemento de jogo: postos de fiscalização, aduana,
  passagem de veículos — relevante para IA de NPCs e colapso de infraestrutura.

## 3. Hardware e plataformas

| Item | Definição |
|---|---|
| **Plataforma inicial** | **PC primeiro** |
| **Target final** | Todas as plataformas (PC, mobile, console — ordem futura) |
| **GPU mínima (PC)** | GTX 1660 class |
| **RAM mínima** | 16 GB |
| **VRAM mínima** | 6 GB |
| **Meta de FPS** | 30 FPS estáveis (60 FPS em cenários leves) |
| **Renderer (PC)** | Forward+ |

### Strategy de plataformas

- PC primeiro, com a arquitetura de rendering mantendo um **ponto de abstração**
  (configuração por plataforma) para o futuro mobile/console não exigir reescrever o
  pipeline — apenas trocar a configuração de renderer e os orçamentos de VRAM.

## 4. Stack de desenvolvimento

- **Repositório**: GitHub (`ZedroDacunha/ZOMBIES`)
- **CI**: GitHub Actions, workflow roda GUT em todo push/PR
- **Branch ativa**: `arena/5fc18468-zombies` (desenvolvimento por IA)
- **Documentos**: `docs/PLAN.md` (planejamento mestre), `docs/BASELINE.md` (este arquivo)
