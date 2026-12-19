# InkWar — servidor dedicado (sem tela) em contêiner.
# Construir (na pasta do projeto):  docker build -f server/Dockerfile -t inkwar-server .
# Rodar uma sala:                     docker run -d -p 24680:24680/udp --name sala1 inkwar-server
FROM debian:bookworm-slim

ARG GODOT_VERSION=4.7.1
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1 \
 && rm -rf /var/lib/apt/lists/* \
 && wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" -O /tmp/godot.zip \
 && unzip -q /tmp/godot.zip -d /tmp/godot \
 && mv "/tmp/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot \
 && rm -rf /tmp/godot /tmp/godot.zip \
 && useradd --create-home --uid 1000 inkwar

WORKDIR /game
COPY --chown=inkwar:inkwar . /game
USER inkwar
# telemetria e dados do servidor ficam em /data (monte um volume para guardar)
ENV XDG_DATA_HOME=/data
USER root
RUN mkdir -p /data && chown inkwar:inkwar /data
USER inkwar
# importa os recursos uma vez, na construção, para a sala abrir rápido
RUN godot --headless --path /game --import > /tmp/import.log 2>&1 || (tail -20 /tmp/import.log; exit 1)

ENV PORT=24680
EXPOSE 24680/udp
HEALTHCHECK --interval=30s --timeout=5s CMD pgrep -f "godot" > /dev/null || exit 1
ENTRYPOINT ["sh", "-c", "exec godot --headless --path /game -- --server --port=${PORT}"]
