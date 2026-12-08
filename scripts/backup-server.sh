#!/usr/bin/env bash
# BSI Remote — backup das chaves e configurações do servidor.
# Executado diariamente pelo cron (/etc/cron.d/bsi-remote).
#
#   sudo scripts/backup-server.sh            # cria backup e mantém os 14 mais recentes
#   KEEP=30 sudo scripts/backup-server.sh
#
# Restauração: pare o servidor (docker compose down), extraia o arquivo na raiz
# do repositório (tar -xzf backups/xxx.tar.gz -C /opt/bsi-remote) e suba de novo.
# A mesma chave privada mantém todos os aplicativos já distribuídos funcionando.
#
# IMPORTANTE: copie os backups para fora da VPS (contêm a chave PRIVADA).
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-$ROOT_DIR/backups}"
KEEP="${KEEP:-14}"
umask 077
install -d -m 700 "$BACKUP_DIR"

ts="$(date +%Y%m%d-%H%M%S)"
out="$BACKUP_DIR/bsi-remote-$ts.tar.gz"

cd "$ROOT_DIR"
files=(server/data)
[[ -f server/.env ]] && files+=(server/.env)
tar -czf "$out.tmp" "${files[@]}"
mv "$out.tmp" "$out"
sha256sum "$out" > "$out.sha256"

# Retenção
ls -1t "$BACKUP_DIR"/bsi-remote-*.tar.gz 2>/dev/null | tail -n +"$((KEEP + 1))" | while read -r old; do
  rm -f -- "$old" "$old.sha256"
done

echo "$(date -Is) backup ok: $out ($(du -h "$out" | cut -f1))"
