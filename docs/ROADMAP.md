# InkWar — o que falta e em que ordem (revisão de 19/12/2026, versão 0.3.0)

Objetivo: um jogo de tinta para 3 times que dê vontade de jogar mais que o Splatoon, sem usar nada da Nintendo.
Regra de ouro desta lista: **primeiro a sensação de jogo, depois a arte, depois a escala.** Arte bonita em cima de movimento sem graça não segura ninguém.

## 1. Diagnóstico honesto (por que ainda não parece Splatoon)

| Área | Como está | O que falta | Peso |
|---|---|---|---|
| Mecânica central | "Deslizar" com Shift: o boneco afunda um pouco e corre | Forma de nado de verdade (o personagem vira uma forma de tinta própria do InkWar), sumir dentro da própria tinta, ondulação na superfície, nadar parede acima, salto de esquiva e super-salto até um colega | crítico |
| Arsenal | 10 armas principais e uma bomba igual para todos | Sub-arma por arma (bomba, sensor, muro), especial carregado pintando (barra que enche) e 3–5 especiais | crítico |
| Tinta | Cor chapada com um pouco de relevo, escorrido nas paredes | Tinta com volume e brilho molhado, forma de respingo desenhada (textura), gotas no ar, rastro do nado, tinta fresca brilhando | alto |
| Personagem | Corpo genérico de pacote livre com roupas geradas | Personagem próprio (silhueta marcante, cabeça grande, cabelo-assinatura), forma de nado, animações exageradas (recuo, pulo, vitória) | alto |
| Mapas | Blocos com material procedural, enfeites soltos | Kit modular feito no Blender (escadas, grades, curvas, toldos), luz e cor por mapa, objetos que contam história | alto |
| Som | Efeitos gerados por código, sem música | Música por mapa, sons de tinta (splash, nado, carga), voz curta dos personagens, mixagem | alto |
| Rede | Anfitrião manda em tudo, sem previsão no cliente | Previsão do movimento no cliente e compensação de atraso; servidor dedicado; fila de partidas | alto para escala |
| Conteúdo | Só guerra de território, 3 mapas | Modos com objetivo, mapas novos, rotação de mapas, temporadas, eventos de 3 times | médio |
| Interface | Menu e HUD de rua, resultado com barra | Saguão (hub) em 3D, animações de tela, tutorial jogável, tela de carregamento com dicas | médio |

## 2. O que já é vantagem do InkWar

- 3 times de 4 como modo principal (no Splatoon isso só existe em evento).
- PC, partida contra bots, Discord, servidor dedicado e testes automáticos desde já.
- Identidade brasileira (Porto Matiz, calçadão, nomes dos times) que pode virar marca.

## 3. Passos, em ordem

### Fase A — sensação de jogo (fazer agora, 3–5 sessões)
1. ✅ **Forma de nado** (0.3.1: gota com olhos, some parada na própria tinta, ondinhas, respingo ao mergulhar; falta o salto de esquiva) — o personagem vira uma mancha de tinta com olhos (design original), fica quase invisível parado na própria cor, mostra ondulação ao se mover, sobe paredes pintadas, e tem um salto de esquiva ao sair da tinta.
2. **Super-salto**: no mapa (Tab), clicar num colega ou na base para voar até lá. Mostrar o ponto de pouso para os inimigos.
3. **Especial**: barra que enche pintando; 3 especiais iniciais (ex.: chuva de tinta numa área, armadura curta, jato longo).
4. **Sub-arma por arma** em vez da bomba única (bomba, sensor de tinta, muro de tinta).
5. **Tinta com volume**: textura de respingo desenhada (atlas), mapa de normal da tinta, brilho molhado que dura alguns segundos depois de pintar.
6. **Som**: pacote de efeitos livres (CC0) para tiro, splash, nado e especial; música de fundo livre por mapa.
Pronto quando: um teste com 4 amigos diz que nadar é divertido sozinho, sem objetivo.

### Fase B — arte própria (paralelo, no Blender)
1. ✅ (0.3.2) Briefing do personagem em docs/PERSONAGEM_BRIEF.md (falta a arte: 3 vistas e modelo, no Blender).
2. Modelo base com rig compatível com as animações atuais (esqueleto de 65 ossos do pacote Quaternius) para reaproveitar tudo.
3. Kit modular de cenário: começou em 0.3.2 com o acabamento modelado dos blocos (quinas e réguas de aço nos contêineres, moldura nos caixotes, beiral de pedra, postes nos deques). Faltam escada, grade, toldo, poste e banco.
4. Refazer os 3 mapas com o kit, um por vez, mantendo o traçado que já foi testado.
Pronto quando: uma captura do jogo não lembra nenhum pacote livre.

### Fase C — escala (antes de abrir para muita gente)
1. ✅ (0.3.2) **Servidor confere movimento e tiros**, compensação de atraso dos tiros, clientes só falam com o servidor. Previsão completa com netfox fica para quando a trapaça de movimento virar problema.
2. ✅ (0.3.2) **Servidor dedicado em Docker** (`server/`, ver docs/SERVIDOR_DEDICADO.md). Imagem não testada aqui.
3. **Contas, amigos e fila de partidas** com Nakama (servidor livre, tem cliente oficial para Godot 4).
4. Hospedagem sob demanda (ex.: Edgegap) quando houver jogadores.
5. ✅ (0.3.2) Antitrapaça básico: movimento, cadência, dano e origem dos tiros conferidos pelo servidor.
6. ✅ (0.3.2) Telemetria por partida em JSON (sem dados pessoais).
Pronto quando: 3 salas de 12 pessoas rodam ao mesmo tempo num servidor, com ping de 100 ms jogável.

### Fase D — conteúdo e retenção
Modos com objetivo (zona de 3 times, carga), temporadas de 3 meses com cosméticos (sem vantagem), eventos de 3 times com tema, ranqueada depois de 1.000 jogadores ativos.

## 4. Como manter o projeto escalável
- Armas, mapas e especiais como **Resources (.tres)**: criar conteúdo novo sem mexer em código.
- Mapas em arquivo de dados (hoje são listas em `scripts/levels/`); depois, um editor simples dentro do Godot.
- Lógica separada do visual: o servidor dedicado não carrega modelos nem shaders.
- Toda funcionalidade nova entra com teste automático e passa no `tools/verify.sh`.
- Versão do jogo no `project.godot` sobe a cada mudança de rede (o jogo recusa versão diferente).

## 5. Como gastar menos tokens trabalhando com o Claude
1. **Trabalhar direto nesta pasta** (`C:\dev\inkwar`), sem mandar zip de ida e volta.
2. **Um objetivo por pedido**, com "pronto quando…". Ex.: "Fase A, item 1: forma de nado. Pronto quando nadar for 2x mais rápido e o boneco sumir parado."
3. **Uma conversa nova por item da fase**. Abrir com: "Leia CLAUDE.md e docs/ROADMAP.md e faça o item X." Conversa longa acumula histórico e fica cara.
4. **Pedir relatório curto** (5 linhas) e só as capturas do que mudou, não as 7 padrão.
5. Durante o trabalho, `tools/verify.sh --quick`; o completo só na entrega.
6. **Mandar referência pronta** (print, vídeo, link) em vez de pedir pesquisa ampla.
7. Para trabalho de código longo, usar o Claude Code no terminal, dentro desta pasta: ele lê só os arquivos de que precisa e roda o Godot no seu Windows, com placa de vídeo de verdade.
