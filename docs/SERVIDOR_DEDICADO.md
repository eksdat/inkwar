# Servidor dedicado, segurança e telemetria

## Como a rede funciona agora (0.3.2)
- Cada jogador move o próprio boneco no computador dele (resposta imediata), mas **o servidor confere tudo** antes de repassar:
  - **Movimento:** cada pacote ganha um "orçamento de distância" pelo tempo que passou. Correr mais rápido que o nado na própria tinta (o mais rápido do jogo), subir rápido demais ou sair do mapa é recusado: o servidor devolve o jogador para a última posição aceita.
  - **Tiros:** o servidor refaz dano, raio de tinta, time e alcance a partir da arma do jogador, limita a cadência (balde de fichas) e confere se o tiro saiu de perto do boneco. A bomba tem intervalo mínimo.
  - **Atraso:** tiros de clientes andam metade do ping (até 120 ms) ao chegar no servidor, para o acerto bater com o que o atirador viu.
- Os clientes não falam direto entre si (`server_relay` desligado): tudo passa pelo servidor.
- Correção importante desta versão: antes, o id do jogador viajava num número de 32 bits e perdia precisão; o servidor não achava o atirador e **ignorava os tiros de quem entrava na sala** (só os tiros de quem criou a sala e dos bots contavam). Agora os tiros e a tinta usam o número da vaga do jogador.
- Teste de trapaça: `--cheat-test` num cliente faz ele correr 3x e mandar tiro com dano 999 em dobro. Resultado medido: correções de movimento e tiros recusados aparecem na telemetria, e o dano falso é trocado pelo da arma.

## Telemetria
O servidor grava uma linha JSON por partida em `user://telemetry/partidas.jsonl` (no servidor dedicado também imprime no console): versão, mapa, duração, pessoas e bots, quem saiu no meio, porcentagem por time, vencedor, armas usadas, correções de movimento, tiros aceitos e recusados, ping médio. **Sem nomes, IPs nem contas.**

## Servidor em contêiner (Docker)
Arquivos em `server/`. Na pasta do projeto:
```
docker build -f server/Dockerfile -t inkwar-server .
docker run -d -p 24680:24680/udp --name sala1 inkwar-server
```
Três salas numa máquina: `docker compose -f server/docker-compose.yml up -d --build` (portas UDP 24680, 24681 e 24682).
Uma sala de 12 jogadores usa cerca de um núcleo de CPU; uma máquina Linux pequena (2 núcleos, 2 GB) aguenta 2 salas.
**Não testado aqui:** o ambiente de desenvolvimento não alcança o Docker Hub. O comando que o contêiner roda é o mesmo do teste de rede (`--headless -- --server`), que passa.

## Próximos passos da escala
1. **Contas e fila de partidas com Nakama** (servidor livre; cliente oficial para Godot 4): login por dispositivo, fila por região, e um módulo no Nakama que entrega o endereço de uma sala livre.
2. **Hospedagem sob demanda** (ex.: Edgegap) quando passar de algumas salas fixas.
3. **Previsão completa no servidor** (addon netfox) só se a trapaça de movimento virar problema: hoje o movimento é do cliente, conferido pelo servidor, o que já responde na hora.
