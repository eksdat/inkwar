# InkWar — protótipo jogável em Godot 4.7 (v0.3.2)

Jogo de tiro de tinta em terceira pessoa: **3 equipes de 4 jogadores** disputam quem pinta mais chão em 2 a 4 minutos.
Ao final aparecem a equipe vencedora, o **MVP** e o **Indicado por mérito**.

Este é um **protótipo vertical** feito para testar o jogo com pessoas de verdade.
Ainda não é um produto para lançar; a lista do que falta está no fim deste arquivo.

---

## 1. Como abrir

1. Baixe o **Godot 4.7.1 (ou outra 4.7.x), versão padrão, não a .NET** em <https://godotengine.org/download>.
2. Abra o Godot, clique em **Importar** e escolha o arquivo `project.godot` desta pasta.
3. Na primeira abertura o Godot leva alguns segundos importando fontes e ícones. Depois, aperte **F5** para jogar.

Não é preciso instalar plugins nem pacotes. Os personagens, as animações, as armas e os barcos do cais vêm de pacotes livres (CC0) já incluídos em `assets/`; o resto da arte, o som e a interface são gerados pelo código.

## 2. Controles

| Ação | Teclado e mouse | Controle (Xbox/PS) |
|---|---|---|
| Andar | W A S D ou setas | Analógico esquerdo |
| Câmera | Mouse | Analógico direito |
| Atirar | Botão esquerdo | Gatilho direito (RT/R2) |
| Bomba de tinta | Botão direito ou Q | Botão de ombro direito (RB/R1) |
| Nadar na tinta (e subir parede pintada) | Shift (segurar) | Gatilho esquerdo (LT/L2) |
| Pular | Espaço | A / ✕ |
| Mapa da partida | Tab (segurar) | Back / Share |
| Pausa | Esc | Start / Options |

Segurando Shift, você vira uma gota de tinta. Na tinta do seu time, nada bem mais rápido, enche o tanque depressa e some da vista dos outros times (em movimento, só aparecem ondinhas). Nadando contra uma parede pintada da sua cor, você sobe por ela. Na tinta dos outros ou no chão limpo, a gota fica lenta e à mostra.

Durante a partida não aparece porcentagem: os ícones do time que está na frente ficam maiores, e o time que ficou muito para trás recebe o aviso "Perigo!". A porcentagem de cada time aparece só no resultado.

## 3. Modos de jogo

### Sozinho, contra bots
No menu, escolha **Jogar**, depois o mapa, a duração e o nível dos bots. Os outros 11 lugares são preenchidos por bots.

### Online: criar uma sala
1. No menu, escolha **Online** e depois **Criar sala**. A porta padrão é **24680** (UDP).
2. A tela mostra os IPs locais do computador. Passe um deles para os amigos.
3. Quem criou a sala é o **líder**: escolhe mapa e duração e aperta **Começar partida**. Os lugares vazios viram bots.

### Online: entrar numa sala
Escolha **Online**, digite o IP e a porta de quem criou a sala e clique em **Entrar**. Todos precisam estar na mesma versão do jogo; quem estiver com outra é recusado com um aviso dizendo qual baixar.

### Pela internet (fora da sua rede)
- **Radmin VPN (Windows):** passo a passo em [`docs/JOGAR_COM_AMIGOS.md`](docs/JOGAR_COM_AMIGOS.md).
- **Tailscale ou ZeroTier** também servem: criam uma rede privada e mostram um IP para usar no jogo.
- **Alternativa:** abra (encaminhe) a porta **UDP 24680** no roteador de quem cria a sala e passe o IP público.

### Discord
Com o Discord aberto, o perfil mostra **Jogando InkWar** com o estado (menu, sala, partida, resultado), o mapa, o time e o tempo de partida. É opcional e pode ser desligado em Opções. Configuração do Application ID e das imagens: [`docs/DISCORD_RICH_PRESENCE.md`](docs/DISCORD_RICH_PRESENCE.md).

### Servidor dedicado (sem tela)
Segurança, telemetria e contêiner Docker: [`docs/SERVIDOR_DEDICADO.md`](docs/SERVIDOR_DEDICADO.md).

Útil para deixar uma sala sempre ligada num PC ou num servidor Linux:

```
godot --headless --path /caminho/para/inkwar-godot -- --server --port=24680
```

O primeiro jogador que entra vira o líder da sala.

## 4. Opções de linha de comando (para testes)

Tudo vai depois de `--`:

| Opção | O que faz |
|---|---|
| `--server [--port=N]` | servidor dedicado |
| `--join=IP:PORTA [--name=Nome]` | entra direto numa sala |
| `--autostart=N` | se você for o líder, a partida começa quando houver N jogadores |
| `--autotest [--dur=40] [--map=0..2] [--shots=PASTA]` | partida solo automática; com `--shots`, salva capturas de tela |
| `--bot` | o seu jogador passa a ser controlado por um bot, e o jogo fecha depois do resultado |
| `--review=PASTA [--map=1]` | joga 30 s com bots e salva as 7 capturas padrão de direção de arte (precisa de tela, não use `--headless`) |
| `--menushot=PASTA` | salva uma captura de cada tela do menu e fecha |
| `--presence-tour` | passa por todos os estados do Rich Presence e fecha (use com `tools/fake_discord.py`) |

Exemplo de teste em rede na mesma máquina, com um servidor e dois clientes-robô:

```
godot --headless --path . -- --server --port=24690
godot --headless --path . -- --join=127.0.0.1:24690 --name=Ana --bot --autostart=2 --dur=25
godot --headless --path . -- --join=127.0.0.1:24690 --name=Beto --bot
```

Os três processos devem imprimir a mesma pontuação no fim. Se imprimirem, a tinta está sincronizada.

### Verificação automática completa
O script `tools/verify.sh` faz tudo de uma vez: importa o projeto, joga uma partida automática em cada mapa e roda o teste de rede comparando o placar dos três processos. Ele termina com `RESULTADO: tudo passou.` ou lista o que falhou.

```
GODOT=/caminho/para/godot tools/verify.sh           # completo (cerca de 2 minutos)
GODOT=/caminho/para/godot tools/verify.sh --quick   # importação + 1 mapa
```

No Windows, rode pelo Git Bash.

### Testes unitários
As regras que não dependem de cena (MVP, Mérito, experiência, orçamento das armas, tanques, nomes) têm testes em `test/unit/`, escritos com o GUT 9.7.1 (licença MIT, em `addons/gut/`). O `verify.sh` já os roda; para rodar só eles:

```
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -ginclude_subdirs -gexit
```

## 4.1 Controle de versão e integração contínua

O projeto é um repositório Git. Arquivos grandes de arte e áudio (`.blend`, `.glb`, `.png`, `.wav`, `.ogg` e outros) vão para o **Git LFS**, então instale o Git LFS antes de clonar (<https://git-lfs.com>).

Cada envio para o GitHub roda `tools/verify.sh` automaticamente (`.github/workflows/verify.yml`). Se algo falhar, os registros ficam anexados à execução.

Para publicar no GitHub pela primeira vez:
1. Crie um repositório **vazio e privado** no GitHub (sem README nem licença).
2. Na pasta do projeto: `git remote add origin https://github.com/SEU_USUARIO/inkwar.git` e depois `git push -u origin main`.

## 5. Regras e decisões de design

- **Equipes:** Maré ▲ (azul), Brasa ■ (laranja) e Solar ● (amarelo). Cada cor também tem um **símbolo**. Há ainda um **padrão opcional na tinta** para daltonismo (Opções).
- **10 armas** em 4 papéis: longo alcance, pintor, curto alcance e apoio. Todas têm a **mesma soma de atributos (16 pontos)**. Nenhuma é melhor; elas são diferentes.
- **Modificações (mods)** trocam um atributo por outro, sem somar poder.
- **Tanques de tinta** (níveis 1 a 5) são liberados nos níveis de conta 1, 2, 4, 6 e 8. Um tanque maior pesa e deixa você **mais lento**, então não há vantagem paga nem vantagem por tempo de jogo. Os bots de todos os times sorteiam os tanques do mesmo conjunto, para nenhum time sair na frente.
- **MVP** = pintura + 120 por respingo + 60 por assistência.
- **Mérito** = 90 por assistência + 120 por defesa de aliado + 0,6 × área reconquistada do adversário. O MVP não pode receber o Mérito. Assim o prêmio vai para quem jogou pelo time.
- **Para todos os públicos:** ninguém "morre", o jogador é *respingado* e volta à base. Não há sangue, compras dentro do jogo, caixas de recompensa nem chat de texto livre. Os nomes passam por um filtro de caracteres.
- **Heurísticas de Nielsen** que guiaram a interface: estado sempre visível (tempo, porcentagens, tanque, bomba, contagem para voltar); linguagem do jogador (português simples); desfazer e restaurar no editor de personagem; consistência de cores e símbolos; prevenção de erros (nome validado, confirmação para sair da partida); reconhecimento em vez de memória (dicas de controle na tela); atalhos (teclas 1–0 no arsenal); visual limpo; mensagens de erro claras na conexão; tela de Ajuda.

## 6. Estrutura do projeto

```
project.godot        configuração, autoloads, camadas de física
autoload/
  game_data.gd       armas, mapas, tanques, aparência, controles (InputMap), fórmulas
  save.gd            perfil, arsenal, XP e opções em user://inkwar_save.json
  sfx.gd             efeitos sonoros gerados por código
  net.gd             sala online: criar/entrar, times, líder, início da partida
scenes/main.tscn     cena inicial
scenes/main.gd       fluxo menu → partida → resultado, opções de linha de comando
scripts/
  match.gd           partida: fases, tiros, dano, pintura, placar, resultados (autoridade do servidor)
  player.gd          personagem: movimento, pulo, armas, bomba, sincronização
  bot_brain.gd       inteligência dos bots (pintar, recarregar, lutar)
  camera_rig.gd      câmera de ombro com colisão (SpringArm3D) e mira
  projectiles.gd     tiros, balões e bombas
  paint_layer.gd     textura de tinta 1024×1024 e grade de posse do chão
  arena.gd           monta o mapa em 3D (chão, paredes, obstáculos, bases, mar, céu)
  arena_geo.gd       geometria dos mapas (formato, obstáculos, bases)
  character_visual.gd personagem 3D montado por código
  fx.gd              partículas de respingo
shaders/             chão pintado, água, barreira das bases, minimapa, vinheta
ui/                  menu, editor de personagem, arsenal, HUD, tela de resultado, tema
fonts/               Baloo 2 e Nunito (licença OFL, arquivos incluídos)
tools/shots.gd       ferramenta de desenvolvimento: captura as telas do menu
tools/verify.sh      verificação automática (importação, testes, 3 mapas, rede)
scripts/scoring.gd   regras de MVP, Mérito e experiência (sem cena; testadas em test/unit)
test/unit/           testes unitários (GUT)
addons/gut/          GUT 9.7.1, o complemento de testes (licença MIT)
.github/workflows/   integração contínua no GitHub
docs/DIRETRIZ.md     diretriz mestre de desenvolvimento do InkWar
CLAUDE.md            regras do projeto para o Claude Code
.claude/agents/      6 agentes especializados (auditoria, arquitetura, rede, balanceamento, UX, verificação)
.claude/skills/      fluxo "inkwar-entrega" para cada funcionalidade
```

### Quem decide o quê na rede
- **Cada jogador humano** controla o próprio movimento e a decisão de atirar. Envia a posição 30 vezes por segundo, e os outros interpolam.
- **O servidor** decide acertos, dano, respingos, renascimento, a tinta no chão, o placar, o relógio e o resultado. Os bots rodam no servidor.
- A tinta é enviada em lotes confiáveis. Por isso todos veem o mesmo chão e a mesma porcentagem.
- Se alguém cai da partida, um bot assume o lugar dessa pessoa até o fim.

## 7. Como exportar

1. No Godot: **Editor → Gerenciar modelos de exportação → Baixar e instalar**.
2. **Projeto → Exportar → Adicionar…** e escolha Windows, Linux ou macOS.
3. Clique em **Exportar projeto**. O resultado é um executável que roda sem o Godot instalado.

O projeto usa o renderizador *Forward+*. Para PCs muito fracos, troque para *Compatibility* em
**Projeto → Configurações → Renderização → Renderizador**.

## 8. O que foi testado e o que não foi

**Testado:**
- partidas automáticas completas nos 3 mapas, sem erros de script;
- teste de rede na mesma máquina, com servidor dedicado e 2 clientes, chegando à mesma pontuação nos três;
- capturas de todas as telas.

**Não testado:**
- placa de vídeo real com Forward+ (os testes usaram OpenGL por software);
- mouse e controle físicos;
- partidas pela internet com latência real;
- partidas com 12 humanos.

## 8.1 Arte da versão 0.2.0 (de onde vem cada coisa)

| Parte | Origem | Licença |
|---|---|---|
| Corpos, cabelos e esqueleto dos personagens | Quaternius, Universal Base Characters | CC0 |
| Animações (andar, correr, pular, mirar, atirar, agachar, rolar, dançar) | Quaternius, Universal Animation Library | CC0 |
| Roupas, tanque de tinta nas costas e máscaras de faixa do time | geradas no Blender por `tools/blender/build_matiz.py` a partir dos corpos acima | do projeto |
| Armas de tiro | Kenney, Blaster Kit (recoloridas na cor do time por shader) | CC0 |
| Rolo, trincha e balde | `tools/blender/build_tools.py` | do projeto |
| Barcos, botes e bandeiras do cais | Kenney, Pirate Kit | CC0 |
| Fonte dos títulos | Titan One | SIL OFL 1.1 |
| Rich Presence do Discord | Discord Rich Presence (pure GDScript), SlayHorizon, em `addons/discord_rich_presence/` | MIT |

Os corpos de base são genéricos. Um personagem com cara própria do InkWar (rosto, proporções, roupas modeladas à mão) precisa ser feito no Blender por um artista; os scripts em `tools/blender/` mostram como os arquivos `.glb` atuais foram montados e servem de ponto de partida.

Os três mapas usam o formato com alturas (`scripts/levels/`): **Praça das Fontes** (calçadão em ondas, fonte de três andares no meio, canteiros, banca de jornal, terraços de granito), **Orla do Cais** (contêineres, rampas, barcos) e **Jardim Suspenso** (terraços de grama, pontes de madeira, cercas vivas). Cada time tem um corredor do meio e dois flancos, com paredes que dá para escalar pintando.

A tinta escorre pelas paredes: tiro que bate numa parede escorre para baixo, e tinta que cai perto da borda de um bloco escorre pela lateral. Quando o escorrido chega ao chão, deixa uma poça. Tiros que batem no chão espirram para a frente, na direção em que vieram.

## 9. O que falta para lançar

| Área | O que precisa |
|---|---|
| Arte | personagem próprio modelado por artista (os atuais usam corpos genéricos CC0), efeitos de tinta mais ricos (ondas, brilho de tinta fresca), mapas testados com pessoas |
| Som | música, efeitos gravados e mixagem |
| Jogo | playtests com crianças e adultos, balanceamento das armas por dados, tutorial interativo |
| Rede | servidor com autoridade também sobre o movimento (antitrapaça), previsão no cliente, compensação de latência, servidores dedicados na nuvem, matchmaking, reconexão |
| Plataformas | controles de toque para celular, otimização para máquinas fracas, testes no Steam Deck |
| Acessibilidade | remapear teclas, tamanho de texto, legendas para sons, leitor de tela nos menus, mais idiomas |
| Jurídico | revisão por advogado de propriedade intelectual: o jogo se inspira no gênero de tiro de tinta e não usa nomes, personagens ou arte da Nintendo, mas existe ao menos uma patente da Nintendo ligada ao Splatoon 3 (mapa da partida); vale checar antes de lançar |
| Jurídico (Brasil) | consultar o nome "InkWar" no INPI; classificação indicativa (autoclassificação ClassInd/IARC); ECA Digital (Lei 15.211/2025) se menores puderem jogar, mantendo o jogo sem caixas de recompensa; LGPD se coletar dados; termos de uso e política de privacidade |

---
Fontes Nunito e Titan One: SIL Open Font License 1.1 (veja `fonts/`). Pacotes de arte CC0: veja a seção 8.1 e os arquivos `LICENSE_*` em `assets/`.
