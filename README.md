# 🥓 Bacon Kart — Alpha 0.1

Kart arcade para Roblox com adversários de IA de verdade. Feito com **Rojo + Luau**, sem VehicleSeat. A física é um controlador arcade próprio.

## O que já tem (escopo Alpha 0.1 do documento)

| Item | Status |
|---|---|
| Pista **Candy Kingdom** (procedural): estrada, bordas de bengala, ponte de biscoito, rio e cachoeira de calda, túnel de chocolate, castelo, pirulitos, montanhas de doce, boost pads e poças de caramelo | ✅ |
| 8 pilotos por corrida (1 a 8 jogadores, IA completa as vagas) | ✅ |
| 3 voltas, contagem regressiva, checkpoints em ordem, classificação ao vivo | ✅ |
| 2 karts iniciais: **Crispy** (Balanced) e **Sizzle** (Speed). Swirl (Drift) e Brick (Heavy) estão bloqueados | ✅ |
| Drift com 3 níveis de turbo (faíscas azul, laranja e roxa) | ✅ |
| 4 itens: Foguete, Casca Escorregadia, Turbo e Escudo (sorteio depende da posição) | ✅ |
| IA em 3 camadas: navegação, decisões (máquina de estados) e dificuldade adaptativa | ✅ |
| 5 personalidades: Agressivo, Estratégico, Defensivo, Imprevisível e Profissional | ✅ |
| Câmera em 3ª pessoa com FOV dinâmico | ✅ |
| Controles para PC, celular (botões na tela) e controle | ✅ |
| HUD: posição, volta, tempo, velocímetro, item, medidor de drift, minimapa e classificação | ✅ |
| Resultado com moedas, DataStore (moedas, vitórias, kart escolhido) | ✅ |
| Anti-exploit: velocidade máxima, checkpoints em ordem, rate limit e recompensas só no servidor | ✅ |

## Como abrir no Roblox Studio

1. Instale o [Rojo](https://rojo.space) (pelo VS Code: extensão **Rojo**, ou `aftman install` nesta pasta).
2. No Studio, instale o plugin do Rojo.
3. Na pasta do projeto, rode `rojo serve`.
4. No Studio, abra uma Baseplate, clique em **Rojo → Connect** e depois em **Play**.
   - Para gerar um arquivo direto: `rojo build -o BaconKart.rbxl`.
5. Para salvar dados no Studio: **Game Settings → Security → Enable Studio Access to API Services**.

> A Baseplate padrão fica na mesma altura da pista, então o jogo só a esconde (não apaga).

## Controles

| | PC | Controle | Celular |
|---|---|---|---|
| Acelerar | W / ↑ | RT | GO |
| Frear / Ré | S / ↓ | LT | ■ |
| Direção | A / D | Analógico | ◀ ▶ |
| Drift | Shift | RB / B | DRIFT |
| Item | Espaço / E | A / X | ITEM |

## Estrutura

```
src/
├── shared/                (ReplicatedStorage.Shared)
│   ├── Config/            GameConfig, KartConfig, ItemConfig, AIConfig
│   └── Modules/           KartPhysics, TrackDefinition, MathUtils, RaceTypes
├── server/                (ServerScriptService.Server)
│   ├── Main.server.luau
│   └── Services/          MapBuilder, RaceService, KartService, AIService,
│                          ItemService, DataService, AntiExploitService
└── client/                (StarterPlayerScripts.Client)
    ├── ClientMain.client.luau
    └── InputController, KartController, CameraController, RaceUIController
```

Remotes (em `ReplicatedStorage.Remotes`): `RaceState`, `KartEvent`, `ItemRemote` e `PlayerAction`.

## Como ajustar

- **Velocidade e curvas dos karts:** `src/shared/Config/KartConfig.luau`
- **Voltas, tempos e moedas:** `src/shared/Config/GameConfig.luau`
- **Itens e chances de sorteio:** `src/shared/Config/ItemConfig.luau`
- **Dificuldade e personalidades da IA:** `src/shared/Config/AIConfig.luau`
- **Traçado da pista:** pontos `RAW` em `src/shared/Modules/TrackDefinition.luau` (o mapa, os checkpoints, a IA e o minimapa se ajustam sozinhos)

## Próximos passos (plano do documento)

- Testar no Studio e ajustar a física (dirigir é a prioridade 1).
- Gerar modelos 3D melhores (castelo, karts, pirulitos) com Blender, Meshy ou `/generate_mesh`.
- Etapa 4: matchmaking e lobby social.
- Etapa 5: garagem completa, missões, loja, gamepasses e migração para ProfileStore.
- Etapa 6: Neon City, Jungle Rush, Frozen Peak e os outros 4 itens.

## Limitações conhecidas do Alpha

- Faíscas e fogo do turbo do kart de um jogador só aparecem para ele mesmo. Os efeitos da IA aparecem para todos.
- O DataStore é simples (sem session locking). Migrar para ProfileStore antes de lançar.
- `StreamingEnabled` está desligado para simplificar o Alpha.
