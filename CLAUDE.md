# InkWar — instruções para o Claude

Responda sempre em **português do Brasil**. A diretriz completa do projeto está em `docs/DIRETRIZ.md`. Leia essa diretriz antes de planejar qualquer funcionalidade nova.

O plano aprovado (versão 0.2, de 18/12/2026) é o documento "InkWar — Plano de produção e Vertical Slice 0.2": https://claude.ai/artifact/QZth7L61Wik1jDyco8LxKf . A ordem de trabalho vem da Fase 0 desse plano. Medidas do personagem: cápsula de 1,30 m de altura e 0,35 m de raio (`GameData.PLAYER_H` e `GameData.PLAYER_R`), referência única para arte e jogo.

## O que é
Jogo de tiro de tinta em terceira pessoa, para PC, feito em **Godot 4.7 com GDScript tipado**. São 3 equipes de 4 jogadores disputando território. Universo, nomes, arte e marca são **100% originais**: não use nomes, personagens, sons nem elementos visuais da Nintendo/Splatoon.

## Regras de trabalho (resumo da diretriz)
1. **Preserve o projeto.** Nada de reconstruir do zero. Mudanças pequenas e incrementais.
2. **Inspecione antes de mudar.** Leia os arquivos envolvidos e o README.
3. **Evidência antes de afirmar.** Só diga que algo funciona depois de rodar o teste e ler a saída. "Deve funcionar" não vale.
4. **Funcional não é o mesmo que acabado.** Diga sempre o que ainda falta para ficar profissional.
5. **Servidor manda.** Dano, placar, posse de território e resultado são decididos pelo servidor. Nunca confie em valores que vêm do cliente.
6. **Justiça.** Progressão não pode dar vantagem em partida ranqueada. Armas e mods trocam atributos, não somam poder.
7. **Para todos os públicos.** Sem sangue, sem caixas de recompensa, sem chat livre por padrão (ECA Digital, Lei 15.211/2025).

## Relatório obrigatório por funcionalidade
Toda entrega termina com estes itens:
- **Objetivo**
- **Arquivos envolvidos**
- **Abordagem técnica**
- **Dependências**
- **Implementação** (o que mudou)
- **Testes realizados**, com o comando e o resultado real
- **Limitações que restam**

## Verificação (rode antes de dizer que terminou)
```bash
GODOT=/caminho/para/godot tools/verify.sh          # completo: importação, 3 mapas, rede
GODOT=/caminho/para/godot tools/verify.sh --quick  # rápido: importação + 1 mapa
```
- Para ver o jogo, gere capturas com `-- --autotest --dur=20 --map=N --shots=PASTA` e **olhe as imagens**.
- O que esses testes não cobrem (GPU real, mouse e controle físicos, internet real) deve ser dito como "não testado".

## Mapa do código
| Pasta/arquivo | Papel |
|---|---|
| `autoload/game_data.gd` | Dados: armas, mapas, tanques, aparência, controles. **Candidato a virar Resources (.tres).** |
| `autoload/net.gd` | Sala online, líder, início de partida (ENet). |
| `autoload/save.gd`, `sfx.gd` | Perfil/opções em JSON; sons gerados por código. |
| `scripts/match.gd` | Partida: fases, acertos, dano, tinta, placar, resultados (autoridade do servidor). |
| `scripts/player.gd` | Movimento, armas, sincronização de estado. Hoje mistura lógica e visual. |
| `scripts/bot_brain.gd` | IA dos bots. |
| `scripts/paint_layer.gd` | Textura de tinta + grade de posse do chão. |
| `scripts/arena*.gd` | Geração procedural dos 3 mapas. |
| `scripts/character_visual.gd` | Personagem montado por código (provisório até ter modelos .glb). |
| `ui/*` | Menus, HUD, resultado. A interface é construída em código. |
| `scripts/scoring.gd` | Regras de MVP, Mérito e XP, sem cena. Testadas em `test/unit/test_scoring.gd`. |
| `test/unit/` | Testes unitários (GUT 9.7.1 em `addons/gut/`). Toda regra nova sem cena ganha teste aqui. |
| `tools/verify.sh` | Verificação automática (importação, testes, 3 mapas, rede). Roda também no GitHub a cada envio. |

## Agentes do projeto (`.claude/agents/`)
Delegue a eles quando a tarefa pedir uma visão especializada ou independente:
- `inkwar-auditor`: auditoria técnica somente leitura (estado atual, riscos, lacunas).
- `godot-architect`: desenho de sistemas (Resources, cenas reutilizáveis, sinais, separar lógica de visual).
- `netcode-integrity`: revisão de autoridade do servidor, RPCs e antitrapaça.
- `balance-analyst`: balanceamento de armas, tanques e mapas com números e simulações.
- `ux-heuristics`: avaliação das telas pelas 10 heurísticas de Nielsen e acessibilidade.
- `independent-verifier`: confere, sem ter visto o trabalho, se o que foi dito funciona.

Use `independent-verifier` no fim de toda funcionalidade relevante. Quem fez o trabalho não deve ser quem dá a nota final.

## Convenções de código
- GDScript **tipado** (`var x: int`, `-> void`), `class_name` em sistemas reutilizáveis.
- Sinais para comunicação entre sistemas; evite um script chamando outro diretamente quando um sinal resolve.
- Nomes em inglês no código; textos para o jogador em português (preparar para tradução depois).
- Camadas de física: 1 mundo, 2 jogadores, 3–5 barreiras das equipes.
- RPCs: `@rpc("authority", ...)` para o que o servidor manda; `any_peer` **sempre** valida `multiplayer.get_remote_sender_id()`.

## Plano
O que fazer e em que ordem: `docs/ROADMAP.md`. Leia antes de começar qualquer tarefa.
