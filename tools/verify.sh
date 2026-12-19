#!/usr/bin/env bash
# InkWar — verificação automática (Linux, macOS ou Git Bash no Windows).
#
# Uso:
#   GODOT=/caminho/para/godot tools/verify.sh            # tudo
#   GODOT=... tools/verify.sh --quick                    # importação, testes unitários e 1 mapa
#   GODOT=... tools/verify.sh --no-net                   # sem o teste de rede
#
# O que verifica:
#   1. o projeto importa sem erro de script;
#   2. os testes unitários (GUT, em test/unit) passam;
#   3. uma partida solo automática termina em cada mapa, sem erros;
#   4. servidor dedicado + 2 clientes terminam com o MESMO placar (sincronização).
# Sai com código 0 se tudo passou; 1 se algo falhou.

set -u
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="${VERIFY_LOGS:-$(mktemp -d "${TMPDIR:-/tmp}/inkwar-verify.XXXXXX")}"
mkdir -p "$LOGS"
QUICK=0
NET=1
for a in "$@"; do
	case "$a" in
		--quick) QUICK=1 ;;
		--no-net) NET=0 ;;
	esac
done

if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
	echo "Godot não encontrado. Use: GODOT=/caminho/para/godot $0"
	exit 1
fi

FAILS=0
pass() { echo "  [OK]    $1"; }
fail() { echo "  [FALHA] $1"; FAILS=$((FAILS + 1)); }

# Linhas de erro que contam como falha (ignora um aviso conhecido e inofensivo do modo headless).
errors_in() { grep -E "SCRIPT ERROR|Parse Error|ERROR:" "$1" | grep -v "status < 0" ; }

run_godot() { # timeout_s log args...
	local t="$1" log="$2"; shift 2
	if command -v timeout >/dev/null 2>&1; then
		timeout "$t" "$GODOT" --headless --path "$ROOT" "$@" >"$log" 2>&1
	else
		"$GODOT" --headless --path "$ROOT" "$@" >"$log" 2>&1
	fi
}

echo "InkWar — verificação ($( "$GODOT" --version 2>/dev/null | head -1 ))"
echo "Logs em: $LOGS"

echo "1. Importação"
run_godot 300 "$LOGS/import.log" --import
if [ -n "$(errors_in "$LOGS/import.log")" ]; then
	fail "importação com erros (veja import.log)"
	errors_in "$LOGS/import.log" | head -5 | sed 's/^/          /'
else
	pass "projeto importa sem erros"
fi

echo "2. Testes unitários (GUT)"
run_godot 300 "$LOGS/unit.log" -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -ginclude_subdirs -gexit
UNIT_RC=$?
UNIT_SUM="$(grep -E "^(Tests|Passing Tests|Failing Tests)" "$LOGS/unit.log" | tr -s ' ' | tr '\n' ' ')"
if [ "$UNIT_RC" = 0 ] && grep -q "All tests passed" "$LOGS/unit.log"; then
	pass "testes unitários: $UNIT_SUM"
else
	fail "testes unitários falharam: $UNIT_SUM(veja unit.log)"
fi

echo "3. Partidas solo automáticas"
MAPS="0 1 2"
[ "$QUICK" = 1 ] && MAPS="0"
for m in $MAPS; do
	log="$LOGS/solo_$m.log"
	run_godot 180 "$log" -- --autotest --dur=12 --map="$m"
	line="$(grep "partida terminou" "$log")"
	if [ -z "$line" ]; then
		fail "mapa $m: a partida não terminou"
	elif [ -n "$(errors_in "$log")" ]; then
		fail "mapa $m: terminou, mas com erros"
		errors_in "$log" | head -3 | sed 's/^/          /'
	else
		pass "mapa $m: ${line#*: }"
	fi
done

if [ "$NET" = 1 ] && [ "$QUICK" = 0 ]; then
	echo "4. Rede: servidor dedicado + 2 clientes"
	PORT=$((24700 + RANDOM % 200))
	run_godot 150 "$LOGS/net_server.log" -- --server --port="$PORT" &
	SP=$!
	sleep 4
	run_godot 140 "$LOGS/net_ana.log" -- --join=127.0.0.1:"$PORT" --name=Ana --bot --autostart=2 --dur=20 &
	AP=$!
	sleep 1
	run_godot 140 "$LOGS/net_beto.log" -- --join=127.0.0.1:"$PORT" --name=Beto --bot &
	BP=$!
	wait "$AP" "$BP"
	sleep 1
	kill "$SP" 2>/dev/null
	wait "$SP" 2>/dev/null
	s="$(grep "Partida encerrada" "$LOGS/net_server.log" | grep -o "\[[0-9, ]*\]" | tail -1)"
	a="$(grep "partida terminou" "$LOGS/net_ana.log" | grep -o "\[[0-9, ]*\]" | tail -1)"
	b="$(grep "partida terminou" "$LOGS/net_beto.log" | grep -o "\[[0-9, ]*\]" | tail -1)"
	if [ -z "$s" ] || [ -z "$a" ] || [ -z "$b" ]; then
		fail "rede: alguém não terminou a partida (servidor='$s' Ana='$a' Beto='$b')"
	elif [ "$s" != "$a" ] || [ "$s" != "$b" ]; then
		fail "rede: placares diferentes (servidor=$s Ana=$a Beto=$b)"
	else
		pass "rede: os 3 terminaram com o mesmo placar $s"
	fi
	for f in net_server net_ana net_beto; do
		if [ -n "$(errors_in "$LOGS/$f.log")" ]; then
			fail "rede: erros em $f.log"
			errors_in "$LOGS/$f.log" | head -3 | sed 's/^/          /'
		fi
	done
fi

echo
if [ "$FAILS" = 0 ]; then
	echo "RESULTADO: tudo passou."
	exit 0
fi
echo "RESULTADO: $FAILS verificação(ões) falharam. Logs em $LOGS"
exit 1
