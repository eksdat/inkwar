---
name: inkwar-entrega
description: Fluxo para implementar e entregar qualquer funcionalidade, correção ou ajuste no InkWar (Godot). Use sempre que for mudar código, dados, cenas ou shaders do projeto. Garante inspeção antes, mudança incremental, verificação real e o relatório exigido pela diretriz.
---

# Entregar uma funcionalidade do InkWar

## 1. Entender antes de mexer
- Releia a seção de `docs/DIRETRIZ.md` ligada ao pedido e o trecho de `CLAUDE.md` sobre o assunto.
- Leia os arquivos que serão tocados. Anote o que já existe para **não reconstruir**.
- Se o desenho não for óbvio (sistema novo, mudança de arquitetura ou de rede), peça um plano ao agente `godot-architect` antes de codar.

## 2. Plano curto
Escreva em 3 a 6 passos pequenos, cada um verificável. Diga o que vai ficar de fora.

## 3. Implementar em passos
- GDScript tipado, sinais para desacoplar, dados configuráveis em Resources quando fizer sentido.
- Mudou rede, dano, placar ou tinta? O servidor continua decidindo. Valide o remetente em todo `any_peer`.
- Depois de cada passo: `GODOT=... tools/verify.sh --quick`.

## 4. Verificar de verdade
- `GODOT=... tools/verify.sh` completo. Tudo precisa dar `[OK]`.
- Mudança visual ou de interface: gere capturas (`-- --autotest --dur=20 --map=N --shots=PASTA` ou `--script res://tools/shots.gd -- --out=PASTA`) e **abra as imagens**.
- Mudança de rede: o teste de rede do `verify.sh` precisa mostrar o mesmo placar nos 3 processos.
- Funcionalidade relevante: chame o agente `independent-verifier` passando apenas o pedido, as afirmações e os arquivos alterados.
- Peça revisão especializada quando couber: `netcode-integrity` (rede), `balance-analyst` (números), `ux-heuristics` (telas).

## 5. Relatório (em português)
- **Objetivo**
- **Arquivos envolvidos**
- **Abordagem técnica**
- **Dependências**
- **Implementação**
- **Testes realizados**: comando e resultado real, colados da saída
- **Limitações que restam**, incluindo o que **não** foi testado (GPU real, mouse e controle físicos, internet real, 12 humanos)

Nunca escreva "funciona" sem um teste que mostre isso. Separe "funcional" de "acabado com qualidade profissional".
