# Convenções de Código — ZOMBIES (Godot 4.7.2 / GDScript)

Regras rígidas para manter o código saudável e AI-friendly. Qualquer script
que viole estas regras não é aceito em review.

## 1. Tipagem estática obrigatória

- Toda variável, parâmetro e retorno de função pública deve ser tipado:
  `var x: float`, `func fazer(a: int) -> bool`.
- Evite `Variant` em APIs públicas quando um tipo concreto basta. `Variant`
  é permitido apenas onde a polymorfismo é genuíno (ex.: payloads de evento).

## 2. Tamanho e modularidade

- **Máximo de 300–400 linhas por script.** Scripts maiores são divididos em
  sub-sistemas.
- **Um sistema = um script principal + contratos de dados.**
- Cada sistema possui seu próprio teste GUT isolado em `test/unit/`.

## 3. Dados fora do código

- Tabelas (itens, armas, doenças, receitas, profissões, eventos de colapso)
  vivem em `data/tables/` (JSON/Resources), carregadas via `ResourceLoader`.
- **Nenhum valor mágico hardcoded em lógica.** Configure via `@export`.

## 4. Separação Model/View (obrigatória)

- **Simulação (Model):** `src/systems/`, `src/world/`, `src/core/`. Roda em
  passos fixos, determinística. **Nunca referencia câmera, UI ou áudio.**
- **Apresentação (View):** `src/presentation/`, `src/player/camera|ui`. Ouve
  eventos, nunca modifica o Model diretamente — apenas envia comandos.

## 5. Comunicação entre sistemas

- **Sem imports diretos entre sistemas.** Comunicação via:
  - **EventBus** (`src/core/event_bus/`) para eventos.
  - **CommandBus** (`src/core/config/`) para intenções do jogador.
- Um sistema só conhece o contrato do evento/canal, não a implementação alheia.

## 6. Nomeação

| Padrão | Uso |
|---|---|
| `sistema_*` / pasta `systems/*` | Sistemas de simulação |
| `comp_*` / pasta `components/*` | Componentes attacháveis |
| `view_*` / pasta `presentation/*` | Apresentação |
| `data_*` / pasta `data/*` | Tabelas e dados |
| `evt_*` | Eventos |

## 7. Classes e autoloads

- Sistemas e singletons de fundamento (EventBus, CommandBus, UuidManager) são
  `class_name` (Resource), instanciáveis e testáveis.
- Game singletons que precisam ser Nodes globais são registrados como autoload
  apenas quando o sistema que os consome existe.

## 8. Testes (GUT 9.7.1)

- Testes em `test/unit/test_<sistema>.gd`, extending `res://addons/gut/test.gd`.
- **Teste-first:** cada sistema vem com seu teste isolado.
- **Determinístico:** semeie RNGs; os testes sempre reproduzem o mesmo cenário.
- **CI obrigatório:** nenhuma tarefa é "pronta" sem o pipeline GUT passando
  (`.github/workflows/godot-tests.yml`).

## 9. Git

- Cada tarefa atômica = um commit com mensagem clara.
- Nunca misturar sistemas em um único commit.
- Ramo por fase (atual: `arena/5fc18468-zombies`).

## 10. APIs do Godot

- **Não inventar APIs.** Consultar a documentação oficial do **Godot 4.7.2**
  antes de usar qualquer API. Em dúvida, confirmar — não adivinhar.
