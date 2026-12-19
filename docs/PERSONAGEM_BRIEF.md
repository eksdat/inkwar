# Personagem do InkWar — briefing para o Blender (Fase B)

Objetivo: trocar o corpo genérico (pacote Quaternius) por um personagem próprio, reconhecível pela silhueta, sem lembrar Inkling/Octoling nem nenhum personagem existente.

## Ideia
Os **Matizes**: jovens de Porto Matiz que andam com um tanque de tinta nas costas e viram uma gota de tinta quando nadam (a gota já está no jogo: `scripts/swim_form.gd`). A ligação visual entre as duas formas: **o cabelo é feito de tinta** (mechas grossas e brilhantes na cor do time, com pontas que pingam), e os **olhos grandes** são os mesmos da gota.

## Silhueta e proporções
- 5,5 cabeças de altura (cabeça grande, mãos e pés grandes); 1,30 m no jogo.
- Cabelo-assinatura com volume para cima ou para os lados (6 estilos), lido de longe em contraluz.
- Ombros estreitos, pernas compridas, tênis grandes com sola grossa (a sola recebe a cor do time).
- Tanque nas costas como parte da silhueta (já existe: vidro, tinta e metal).

## Roupa (só visual)
Streetwear de cais: moletom, camiseta larga, bermuda cargo, jaqueta corta-vento, calça de treino. Faixa do time nas mangas/peito (máscara vermelha no COLOR do vértice, como hoje).

## Especificação técnica (para entrar no jogo sem refazer código)
- **Esqueleto:** o mesmo do Universal Base Characters (65 ossos, nomes estilo Unreal: `pelvis`, `spine_01..03`, `neck_01`, `Head`, `hand_r`…) para reaproveitar as 43 animações já usadas.
- Até 25 mil triângulos, até 3 materiais, texturas de até 2K. Exportar `.glb` com as animações em faixas NLA, como faz `tools/blender/build_matiz.py`.
- Malhas separadas: corpo, cada cabelo, cada roupa (o jogo liga e desliga), olhos, tanque.
- Máscaras no COLOR: vermelho = faixa do time na roupa.
- Entregar: `matiz_f.glb` e `matiz_m.glb` com os mesmos nomes de malha de hoje (`Top_Tee`, `Top_Hoodie`, `Bottom_Pants`, `Bottom_Shorts`, `Shoes`, `Hair_*`), aí basta trocar os arquivos em `assets/characters/`.

## Pronto quando
Uma captura do jogo, de longe e de perto, não lembra nenhum pacote livre e se reconhece só pela sombra.
