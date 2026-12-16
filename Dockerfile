FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends wget unzip ca-certificates libfontconfig1 && rm -rf /var/lib/apt/lists/*
RUN wget -q https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip -O /g.zip \
 && unzip -q /g.zip -d /opt && mv /opt/Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot && rm /g.zip
WORKDIR /game
COPY . /game
RUN godot --headless --path /game --import || true
ENV PORT=9080
EXPOSE 9080
CMD ["godot", "--headless", "--path", "/game", "-s", "server.gd"]
