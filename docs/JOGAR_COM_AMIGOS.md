# Jogar com amigos pelo Radmin VPN

Enquanto o InkWar não tem instalador, cada pessoa abre o projeto no Godot e uma delas cria a sala.
O Radmin VPN coloca todos na mesma rede virtual, como se estivessem na mesma casa. Ele só funciona no Windows.

## O que cada pessoa precisa

1. **Godot 4.7.1, versão padrão** (não a .NET): <https://godotengine.org/download>. Outra 4.7.x também serve.
2. **Radmin VPN**: <https://www.radmin-vpn.com>.
3. **O projeto, na mesma versão de todo mundo.** No GitHub: botão **Code > Download ZIP**, ou `git clone` / `git pull`.
   A versão aparece na tela **Online** do jogo. Se alguém entrar com versão diferente, o jogo recusa e avisa qual baixar.

## Uma vez só, em cada computador

1. Descompacte o projeto numa pasta fácil, por exemplo `Documentos\InkWar`.
2. Abra o Godot, clique em **Importar**, escolha o `project.godot` dessa pasta e clique em **Importar e editar**.
   Na primeira vez ele leva alguns minutos importando os modelos. Espere a barra terminar.
3. Aperte **F5** para testar se o jogo abre.

## Montar a rede no Radmin

1. Quem vai criar a sala abre o Radmin e cria uma rede com nome e senha (menu **Rede > Criar rede**; com o Radmin em inglês, *Network > Create Network*).
2. Os amigos entram nessa rede (**Rede > Entrar na rede**, ou *Network > Join Network*) com o mesmo nome e a mesma senha.
3. Na janela do Radmin, cada um aparece com um IP ao lado do nome. Anote o IP de quem vai criar a sala.

## Jogar

**Quem cria a sala**
1. No Godot, aperte **F5**. No menu, **Online > Criar sala** (porta padrão: 24680).
2. Na primeira vez, o Windows pergunta se libera o Godot no firewall. Marque **redes privadas e públicas** e clique em **Permitir**.
3. Passe para os amigos o seu IP do Radmin (o mesmo que aparece na janela do Radmin e na tela do jogo).
4. Você é o líder: escolha mapa, duração e nível dos bots e aperte **Começar partida**. As vagas vazias ficam com bots.

**Quem entra**
1. No Godot, aperte **F5**. No menu, **Online**, digite o IP do Radmin de quem criou a sala, a porta 24680 e clique em **Entrar**.

## Se não conectar

- **"Não foi possível conectar"**: confira o IP (tem que ser o do Radmin, não o do Wi-Fi) e a porta, e se a sala já foi criada.
- **Firewall**: no computador de quem cria a sala, o Godot precisa estar liberado no Firewall do Windows. Se a janela de permissão não apareceu, abra *Firewall do Windows > Permitir um aplicativo* e marque o Godot nas duas colunas. A ajuda do próprio Radmin recomenda deixar a placa de rede do Radmin como **Rede privada**.
- **Antivírus**: alguns bloqueiam o Godot ou o Radmin. Libere os dois.
- **"A sala está na versão X e o seu jogo na Y"**: baixe de novo o projeto do repositório (ou `git pull`) e abra outra vez.
- **"A partida já começou"**: espere a partida acabar e entre de novo.
- Se o Radmin mostrar a conexão com um amigo como *Relay*, ela passa por um servidor intermediário e o atraso tende a ser maior.

## Limites desta fase

- Até 12 pessoas por sala.
- Quem cria a sala decide os acertos e a tinta. Se essa pessoa sair, a sala fecha.
- Não há reconexão: quem cair entra de novo quando a partida acabar.
