#!/usr/bin/env bash
# BSI Remote — publica os executáveis de um build do GitHub Actions na página
# https://suporte.bsitecnologia.com.br/download/
#
# Requer: gh (autenticado), ssh com acesso root à VPS.
#
#   scripts/publish-downloads.sh                 # último build bem-sucedido
#   scripts/publish-downloads.sh <run-id>        # um build específico
#
# Variáveis: VPS (padrão root@195.200.2.179), REPO (padrão: repo do diretório atual)
set -Eeuo pipefail
VPS="${VPS:-root@195.200.2.179}"
REMOTE_DIR=/opt/bsi-remote/server/downloads
REPO_ARG=()
[[ -n "${REPO:-}" ]] && REPO_ARG=(-R "$REPO")

run_id="${1:-}"
if [[ -z "$run_id" ]]; then
  run_id="$(gh run list "${REPO_ARG[@]}" -w build-windows -s success -L 1 --json databaseId -q '.[0].databaseId')"
  [[ -n "$run_id" ]] || { echo "Nenhum build bem-sucedido encontrado." >&2; exit 1; }
fi
echo "==> Baixando artefatos do run $run_id"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
gh run download "$run_id" "${REPO_ARG[@]}" -p 'bsi-remote-*-windows-x64' -D "$tmp"
src="$(find "$tmp" -name version.json -printf '%h\n' | head -1)"
[[ -n "$src" ]] || { echo "version.json não encontrado nos artefatos." >&2; exit 1; }

echo "==> Conferindo checksums"
( cd "$src" && sha256sum -c SHA256SUMS.txt )

echo "==> Enviando para $VPS:$REMOTE_DIR"
# Envia para pasta temporária e troca atomicamente (sem download "pela metade")
tar -C "$src" -czf - . | ssh "$VPS" "set -e
  rm -rf $REMOTE_DIR.new && mkdir -p $REMOTE_DIR.new
  tar -xzf - -C $REMOTE_DIR.new
  chown -R root:root $REMOTE_DIR.new && chmod 755 $REMOTE_DIR.new && chmod 644 $REMOTE_DIR.new/*
  if [ -d $REMOTE_DIR ]; then rm -rf $REMOTE_DIR.old; mv $REMOTE_DIR $REMOTE_DIR.old; fi
  mv $REMOTE_DIR.new $REMOTE_DIR
  docker restart bsi-remote-web >/dev/null"
echo "==> Publicado:"
curl -fsS https://suporte.bsitecnologia.com.br/download/version.json
