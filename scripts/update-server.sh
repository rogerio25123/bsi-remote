#!/usr/bin/env bash
# BSI Remote — atualização segura do servidor (com backup e rollback).
#
#   sudo scripts/update-server.sh              # atualiza para as versões do .env (re-pull)
#   sudo scripts/update-server.sh 1.1.17       # muda RUSTDESK_SERVER_VERSION e atualiza
#
# Antes de trocar de versão, leia as notas em
# https://github.com/rustdesk/rustdesk-server/releases
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_DIR="$ROOT_DIR/server"
ENV_FILE="$SERVER_DIR/.env"
[[ $EUID -eq 0 ]] || { echo "Execute como root." >&2; exit 1; }

current="$(grep -E '^RUSTDESK_SERVER_VERSION=' "$ENV_FILE" | cut -d= -f2)"
target="${1:-$current}"

echo "==> Backup antes da atualização"
"$ROOT_DIR/scripts/backup-server.sh"

set_version() { sed -i -E "s/^RUSTDESK_SERVER_VERSION=.*/RUSTDESK_SERVER_VERSION=$1/" "$ENV_FILE"; }

echo "==> $current -> $target"
set_version "$target"
cd "$SERVER_DIR"
if ! docker compose pull -q; then
  echo "Falha ao baixar imagens; mantendo $current." >&2
  set_version "$current"; exit 1
fi
docker compose up -d --remove-orphans

echo "==> Aguardando health check"
ok=0
for _ in $(seq 1 24); do
  st="$(docker inspect -f '{{.State.Health.Status}}' bsi-remote-server 2>/dev/null || echo none)"
  if [[ "$st" == healthy ]] && (exec 3<>/dev/tcp/127.0.0.1/21116) 2>/dev/null; then ok=1; break; fi
  sleep 5
done

if [[ $ok -ne 1 ]]; then
  echo "!! Servidor não ficou saudável. Revertendo para $current." >&2
  set_version "$current"
  docker compose pull -q && docker compose up -d
  exit 1
fi

docker image prune -f >/dev/null
echo "==> Atualizado com sucesso para $target"
"$ROOT_DIR/scripts/monitor.sh" status
