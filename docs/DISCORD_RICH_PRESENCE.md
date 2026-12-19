# Discord Rich Presence no InkWar

Com o Discord aberto no computador, o perfil do jogador mostra **Jogando InkWar** e o que ele está fazendo: menu, configurações, sala, partida ou resultado, com mapa, time, número de jogadores e o tempo de partida.
A integração é opcional. Sem o Discord, sem internet ou com a opção desligada, o jogo funciona igual.

## 1. Biblioteca escolhida

**Discord Rich Presence (pure GDScript)**, de SlayHorizon, versão 1.1 (commit `a4c30b4`, setembro de 2026), licença MIT.
Repositório: <https://github.com/SlayHorizon/discord-rich-presence-godot>. Está copiada em `addons/discord_rich_presence/`.

Por que esta:

| Opção | Situação | Decisão |
|---|---|---|
| Discord Rich Presence (pure GDScript), SlayHorizon | Um script GDScript, sem DLL; fala o protocolo local do Discord (pipe no Windows, socket via `nc` no macOS e Linux); exige Godot 4.4+ fora do Windows | **escolhida** |
| discord-rpc-godot (vaporvee) | GDExtension com bibliotecas nativas por plataforma; usa o Discord Game SDK, que o Discord descontinuou em boa parte | descartada: binários grandes e SDK descontinuado |
| Discord Social SDK para Godot (thiagola92 e outros) | Wrapper do SDK novo do Discord; cada desenvolvedor precisa baixar o SDK no portal do Discord | descartada por enquanto: mais pesado do que o Rich Presence precisa |
| Next Discord RPC | Projeto arquivado | descartada |

**Compatibilidade com Godot 4.7.1:** o addon pede Godot 4.4 ou mais novo. Conferido aqui: importa sem erro no 4.7.1, e o jogo rodou os estados todos falando com um Discord simulado (seção 6).
Não foi testado com o Discord de verdade nem no Windows, porque o ambiente de desenvolvimento é Linux sem Discord.

**Funções da biblioteca usadas** (todas existem no script, conferido no código): `app_id`, `set_activity(dicionário)`, `clear_activity()` e os sinais `presence_connected` e `presence_disconnected`.
Para apagar a presença na hora de fechar o jogo, o módulo chama o `_process()` do próprio addon uma vez, que é onde ele envia a presença pedida.

## 2. Instalação

Já vem instalado no projeto. Para instalar em outro projeto ou atualizar:

1. Baixe o repositório acima e copie a pasta `addons/discord_rich_presence/` para o `addons/` do projeto.
2. Não há plugin para ativar: é uma classe de script comum.
3. No macOS e no Linux, o sistema precisa ter o `nc` (netcat com suporte a socket, o `-U`). No macOS ele já vem; no Linux, pacote `netcat-openbsd`. No Windows não precisa de nada.

O módulo do InkWar é `autoload/discord_presence.gd`, registrado como autoload `Presence` em Projeto > Configurações do Projeto > Globais (Autoload).
É o único arquivo que conhece o addon. Para tirar a integração inteira: remova o autoload `Presence` e a pasta do addon.

## 3. Application ID

O jogo já vem com o ID da aplicação InkWar: `1583675452265078846`.

Para usar outra aplicação:
1. Em <https://discord.com/developers/applications>, abra a aplicação, vá em **General Information** e clique em **Copy** embaixo de **Application ID**.
2. No Godot, abra **Projeto > Configurações do Projeto**, ligue **Configurações avançadas**, procure `inkwar/discord/application_id` e cole o número.
   Se a configuração não existir, o jogo usa o ID padrão escrito em `autoload/discord_presence.gd`.

O nome que aparece no Discord ("Jogando **InkWar**") é o campo **Name** em General Information. A **Public Key** não é usada pelo Rich Presence e não vai no jogo.

## 4. Imagens (Art Assets)

As quatro imagens prontas, em 1024 × 1024, estão em `tools/discord_assets/`. O Discord recomenda esse tamanho; aceita PNG, JPEG e WebP e até 300 imagens por aplicação.

1. No Developer Portal, abra a aplicação InkWar.
2. No menu da esquerda, abra **Rich Presence > Art Assets**.
3. Em **Rich Presence Assets**, clique em **Add Image(s)** e envie os quatro arquivos.
4. Confira o nome (a chave) de cada um. Tem que ser exatamente:

| Chave | Arquivo | Onde aparece |
|---|---|---|
| `main_menu` | `main_menu.png` | imagem grande no menu e nas configurações |
| `inkwar_banner` | `inkwar_banner.png` | imagem grande na sala, na partida e no resultado |
| `inkwar_icon` | `inkwar_icon.png` | imagem pequena no menu, na sala e nas partidas contra bots |
| `ranked` | `ranked.png` | imagem pequena nas partidas online |

5. Clique em **Save Changes**. As imagens às vezes demoram alguns minutos para aparecer no portal e no Discord.

As imagens podem ser refeitas com `python3 tools/discord_assets/make_assets.py FONTE.ttf CAPTURA_MAPA.png CAPTURA_MENU.png tools/discord_assets`.

## 5. O que aparece em cada estado

| Estado | Linha 1 (details) | Linha 2 (state) | Jogadores | Tempo | Imagem grande / pequena |
|---|---|---|---|---|---|
| Menu | "No menu principal" (ou "Montando o visual", "Escolhendo a arma", "Vendo como jogar", "Preparando uma partida contra bots", "Procurando uma sala") | | | | `main_menu` / `inkwar_icon` |
| Configurações | "Nas configurações" | | | | `main_menu` / `inkwar_icon` |
| Sala | "Na sala: Orla do Cais" | "3 de 12 jogadores" | 3 de 12 | | `inkwar_banner` / `inkwar_icon` |
| Partida começando | "Começando: Orla do Cais" | "Equipe Brasa ■" | online: pessoas de 12 | | `inkwar_banner` / `ranked` ou `inkwar_icon` |
| Partida | "Partida: Orla do Cais" | "Equipe Brasa ■" (solo: "…, com 11 bots") | online: pessoas de 12 | tempo decorrido | `inkwar_banner` / `ranked` ou `inkwar_icon` |
| Fim do tempo | "Fim de partida: Orla do Cais" | igual à partida | | | igual |
| Resultado | "Resultado: Orla do Cais" | "Vitória da Brasa ■, seu time em 2º" | | | `inkwar_banner` / `ranked` ou `inkwar_icon` |

O módulo lê o estado do jogo uma vez por segundo e só envia quando algo muda, com no mínimo 2,5 s entre envios, porque o Discord limita a frequência de atualizações.

## 6. Privacidade

Vai para o Discord: as frases da tabela acima, nome do mapa, nome do time, quantidade de jogadores, o horário de início da partida, as chaves das imagens e um identificador aleatório da sala (para o Discord agrupar quem está na mesma sala).
O protocolo do Discord também manda o número do processo do jogo no computador (`pid`), exigido por ele.

Nunca vai: IP, porta, nome do jogador ou de outros jogadores, dados da conta, endereço da sala.

O jogador pode desligar em **Opções > Discord > Mostrar no Discord o que estou jogando**. Desligando, a presença some na hora.

## 7. Comportamento sem Discord e com falhas

- Discord fechado: nada acontece. O addon procura o Discord de novo a cada 20 s.
- O Discord fecha ou cai durante o jogo: o jogo segue; quando o Discord volta, a presença volta sozinha.
- Addon ausente, Application ID vazio ou inválido: o módulo se desliga e avisa no console uma vez.
- Servidor dedicado e testes sem tela (`--headless`): desligado.
- Ao fechar o jogo (botão **Sair do jogo** ou o X da janela), o módulo apaga a presença antes de sair.
- Nada disso trava o jogo: o módulo lê o estado uma vez por segundo e o addon só lê o canal quando há dados.

**Limitação conhecida (macOS e Linux):** lá o canal passa pelo `nc`. Se o Discord fechar a conexão, o `nc` só percebe na próxima vez que o jogo enviar algo, então a reconexão pode levar mais que 20 s. No Windows o jogo percebe direto.

## 8. Como testar

Sem o Discord de verdade (Linux ou macOS), com o Discord simulado:

```
python3 tools/fake_discord.py --log /tmp/presenca.jsonl &
godot --path . -- --presence-tour --name=Teste
```

O `--presence-tour` passa por menu, configurações, opção do Discord desligada e ligada, personagem, partida solo, resultado, sala, partida online e resultado, e fecha o jogo.
O arquivo `/tmp/presenca.jsonl` recebe cada mensagem que o Discord receberia. Com `--drop-after 2`, o servidor simulado derruba a conexão no meio, para testar a reconexão.

Com o Discord de verdade (Windows): abra o Discord, rode o jogo e veja o seu perfil. Em **Configurações do Discord > Privacidade de atividade**, a opção de compartilhar atividade precisa estar ligada.
