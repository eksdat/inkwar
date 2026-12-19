#!/usr/bin/env python3
"""Servidor falso do Discord para testar o Rich Presence sem o Discord de verdade (Linux e macOS).

Escuta no mesmo socket local que o Discord usa (discord-ipc-0), responde ao aperto de mão com
READY e grava cada mensagem recebida, uma por linha, em JSON.

Uso:
    python3 tools/fake_discord.py --log /tmp/presenca.jsonl [--socket /tmp/discord-ipc-0] [--drop-after 2]

--drop-after N: fecha a conexão depois da N-ésima atualização de presença (uma vez só), para
testar a queda do Discord no meio do jogo; o jogo deve reconectar sozinho.

Protocolo (o mesmo do Discord): cada mensagem é [opcode u32 LE][tamanho u32 LE][JSON].
op 0 aperto de mão, op 1 comando, op 2 fechar, op 3/4 ping/pong.
"""
import argparse
import json
import os
import socket
import struct
import time


def read_exact(conn, n):
    buf = b""
    while len(buf) < n:
        chunk = conn.recv(n - len(buf))
        if not chunk:
            return None
        buf += chunk
    return buf


def send(conn, op, body):
    data = json.dumps(body).encode()
    conn.sendall(struct.pack("<II", op, len(data)) + data)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--socket", default="/tmp/discord-ipc-0")
    ap.add_argument("--log", required=True)
    ap.add_argument("--drop-after", type=int, default=0)
    a = ap.parse_args()
    if os.path.exists(a.socket):
        os.remove(a.socket)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(a.socket)
    srv.listen(4)
    dropped = False
    sets = 0
    conn_n = 0
    with open(a.log, "a", buffering=1) as log:
        while True:
            conn, _ = srv.accept()
            conn_n += 1
            log.write(json.dumps({"t": time.time(), "event": "connect", "n": conn_n}) + "\n")
            while True:
                head = read_exact(conn, 8)
                if head is None:
                    log.write(json.dumps({"t": time.time(), "event": "closed_by_game", "n": conn_n}) + "\n")
                    break
                op, length = struct.unpack("<II", head)
                raw = read_exact(conn, length) if length else b""
                if raw is None:
                    break
                body = json.loads(raw.decode() or "{}")
                log.write(json.dumps({"t": time.time(), "op": op, "body": body, "n": conn_n}) + "\n")
                if op == 0:
                    send(conn, 1, {"cmd": "DISPATCH", "evt": "READY", "data": {"v": 1, "user": {"id": "1", "username": "teste"}}})
                elif op == 1 and body.get("cmd") == "SET_ACTIVITY":
                    sets += 1
                    send(conn, 1, {"cmd": "SET_ACTIVITY", "data": body.get("args", {}).get("activity"), "evt": None, "nonce": body.get("nonce")})
                    if a.drop_after and sets == a.drop_after and not dropped:
                        dropped = True
                        log.write(json.dumps({"t": time.time(), "event": "dropped_by_server", "n": conn_n}) + "\n")
                        conn.close()
                        break
                elif op == 3:
                    send(conn, 4, body)
                elif op == 2:
                    break
            try:
                conn.close()
            except OSError:
                pass


if __name__ == "__main__":
    main()
