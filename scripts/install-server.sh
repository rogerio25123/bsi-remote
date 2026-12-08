#!/usr/bin/env bash
# BSI Remote — instalação/atualização idempotente do servidor (Ubuntu 20.04+ / 24.04 LTS)
#
# Uso (como root, a partir do diretório do repositório copiado para a VPS):
#   sudo bash scripts/install-server.sh [--enable-ufw] [--skip-ssl]
#
# O que faz:
#   1. Verifica conflitos de portas (21115-21117 e a porta local da página).
#   2. Instala Docker + Compose se não existirem.
#   3. Sobe hbbs/hbbr (rede do host) e o Nginx da página de download.
#   4. Aguarda a geração das chaves e mostra a chave PÚBLICA.
#   5. Libera as portas no UFW (não ativa o UFW em host já em produção,
#      a menos que --enable-ufw seja informado).
#   6. Configura proxy HTTPS (Apache se existir, senão Nginx) + Let's Encrypt.
#   7. Agenda monitoramento (5 min) e backup diário; rotação de logs.
#
# Pode ser executado de novo a qualquer momento sem efeitos colaterais.
set -Eeuo pipefail

ENABLE_UFW=0
SKIP_SSL=0
for arg in "$@"; do
  case "$arg" in
    --enable-ufw) ENABLE_UFW=1 ;;
    --skip-ssl) SKIP_SSL=1 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "Opção desconhecida: $arg" >&2; exit 2 ;;
  esac
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_DIR="$ROOT_DIR/server"
LOG_DIR=/var/log/bsi-remote

log()  { printf '\033[1;34m[bsi-remote]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[aviso]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[erro]\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Execute como root (sudo)."
[[ -f "$SERVER_DIR/docker-compose.yml" ]] || die "Não encontrei $SERVER_DIR/docker-compose.yml"

# ---------------------------------------------------------------- .env
if [[ ! -f "$SERVER_DIR/.env" ]]; then
  cp "$SERVER_DIR/.env.example" "$SERVER_DIR/.env"
  log "Criado $SERVER_DIR/.env a partir do exemplo (revise se necessário)."
fi
chmod 600 "$SERVER_DIR/.env"
set -a; # shellcheck disable=SC1091
source "$SERVER_DIR/.env"; set +a
: "${PUBLIC_HOST:?defina PUBLIC_HOST no .env}"
: "${WEB_HOST:?defina WEB_HOST no .env}"
: "${WEB_LOCAL_PORT:=7061}"
: "${LETSENCRYPT_EMAIL:=}"

# ---------------------------------------------------------------- conflitos de porta
port_owner() { # $1=tcp|udp $2=porta -> nome do processo que escuta (vazio se livre)
  local flag=-lntp; [[ $1 == udp ]] && flag=-lnup
  ss $flag 2>/dev/null | awk -v p=":$2" '$4 ~ p"$" {print $NF}' | head -1
}
check_port() { # $1=proto $2=porta $3=processo esperado (regex) quando já é nosso
  local owner; owner="$(port_owner "$1" "$2")"
  if [[ -n "$owner" && ! "$owner" =~ $3 ]]; then
    die "Porta $2/$1 já está em uso por: $owner — resolva o conflito antes de continuar."
  fi
}
log "Verificando conflitos de portas..."
check_port tcp 21115 'hbbs'
check_port tcp 21116 'hbbs'
check_port udp 21116 'hbbs'
check_port tcp 21117 'hbbr'
check_port tcp "$WEB_LOCAL_PORT" 'docker-proxy'
if [[ -n "$(port_owner tcp "$WEB_LOCAL_PORT")" ]] && ! docker ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | grep -q "^bsi-remote-web .*:$WEB_LOCAL_PORT->"; then
  die "Porta local $WEB_LOCAL_PORT usada por outro container. Altere WEB_LOCAL_PORT no .env."
fi

# ---------------------------------------------------------------- Docker
if ! command -v docker >/dev/null 2>&1; then
  log "Instalando Docker (script oficial get.docker.com)..."
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
fi
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 não encontrado (instale docker-compose-plugin)."

# ---------------------------------------------------------------- diretórios
install -d -m 700 "$SERVER_DIR/data" "$ROOT_DIR/backups"
install -d -m 755 "$SERVER_DIR/downloads" "$LOG_DIR"

# ---------------------------------------------------------------- containers
log "Subindo containers (hbbs/hbbr + Nginx da página)..."
( cd "$SERVER_DIR" && docker compose pull -q && docker compose up -d --remove-orphans )

log "Aguardando a geração das chaves do servidor..."
for _ in $(seq 1 30); do
  [[ -s "$SERVER_DIR/data/id_ed25519.pub" ]] && break
  sleep 2
done
[[ -s "$SERVER_DIR/data/id_ed25519.pub" ]] || die "Chave pública não foi gerada. Veja: docker logs bsi-remote-server"
chmod 600 "$SERVER_DIR/data/id_ed25519"
chmod 644 "$SERVER_DIR/data/id_ed25519.pub"
PUBKEY="$(cat "$SERVER_DIR/data/id_ed25519.pub")"

# ---------------------------------------------------------------- firewall
if command -v ufw >/dev/null 2>&1; then
  log "Liberando portas do BSI Remote no UFW..."
  ufw allow 21115/tcp comment 'BSI Remote hbbs NAT test' >/dev/null
  ufw allow 21116/tcp comment 'BSI Remote hbbs' >/dev/null
  ufw allow 21116/udp comment 'BSI Remote hbbs P2P' >/dev/null
  ufw allow 21117/tcp comment 'BSI Remote hbbr relay' >/dev/null
  if ufw status | grep -q "Status: active"; then
    :
  elif [[ $ENABLE_UFW -eq 1 ]]; then
    ufw allow OpenSSH >/dev/null; ufw allow 80/tcp >/dev/null; ufw allow 443/tcp >/dev/null
    ufw default deny incoming >/dev/null; ufw default allow outgoing >/dev/null
    ufw --force enable
  else
    warn "UFW está inativo. Regras adicionadas mas NÃO ativadas (use --enable-ufw em VPS dedicada)."
  fi
else
  warn "UFW não instalado: libere 21115/tcp, 21116/tcp+udp e 21117/tcp no firewall do provedor."
fi

# ---------------------------------------------------------------- proxy HTTPS
render_tpl() { sed -e "s|__WEB_HOST__|$WEB_HOST|g" -e "s|__WEB_LOCAL_PORT__|$WEB_LOCAL_PORT|g" "$1"; }
PROXY=""
if systemctl is-active --quiet apache2; then
  PROXY=apache
  log "Apache detectado: configurando vhost $WEB_HOST (sem alterar os demais sites)."
  conf=/etc/apache2/sites-available/bsi-remote.conf
  # Não sobrescreve depois que o certbot inseriu o redirecionamento HTTPS
  if [[ ! -f "$conf" ]] || ! grep -q "RewriteRule" "$conf"; then
    render_tpl "$SERVER_DIR/proxy/apache-vhost.conf.tpl" > "$conf"
  fi
  a2enmod -q proxy proxy_http headers rewrite ssl >/dev/null
  a2ensite -q bsi-remote >/dev/null
  apache2ctl configtest || die "Configuração do Apache inválida — nada foi recarregado."
  systemctl reload apache2
else
  PROXY=nginx
  if ! command -v nginx >/dev/null 2>&1; then
    log "Instalando Nginx no host..."
    apt-get update -qq && apt-get install -y -qq nginx
  fi
  conf=/etc/nginx/sites-available/bsi-remote.conf
  if [[ ! -f "$conf" ]] || ! grep -q "managed by Certbot" "$conf"; then
    render_tpl "$SERVER_DIR/proxy/nginx-vhost.conf.tpl" > "$conf"
  fi
  ln -sf "$conf" /etc/nginx/sites-enabled/bsi-remote.conf
  nginx -t || die "Configuração do Nginx inválida — nada foi recarregado."
  systemctl reload nginx
fi

if [[ $SKIP_SSL -eq 0 ]]; then
  my_ip="$(curl -fsS4 --max-time 5 https://api.ipify.org || true)"
  dns_ip="$(getent ahostsv4 "$WEB_HOST" | awk 'NR==1{print $1}')"
  if [[ -n "$my_ip" && "$my_ip" != "$dns_ip" ]]; then
    warn "$WEB_HOST resolve para '$dns_ip', mas esta VPS é '$my_ip'. Pulando SSL."
  elif [[ -d "/etc/letsencrypt/live/$WEB_HOST" ]]; then
    log "Certificado para $WEB_HOST já existe (renovação automática pelo certbot.timer)."
  else
    command -v certbot >/dev/null 2>&1 || { apt-get update -qq; apt-get install -y -qq certbot "python3-certbot-$PROXY"; }
    email_arg=(--register-unsafely-without-email)
    [[ -n "$LETSENCRYPT_EMAIL" ]] && email_arg=(-m "$LETSENCRYPT_EMAIL")
    log "Emitindo certificado Let's Encrypt para $WEB_HOST..."
    certbot "--$PROXY" -d "$WEB_HOST" --non-interactive --agree-tos "${email_arg[@]}" --redirect
  fi
fi

# ---------------------------------------------------------------- cron + logrotate
cat > /etc/cron.d/bsi-remote <<EOF
# BSI Remote — gerado por install-server.sh
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
*/5 * * * * root $ROOT_DIR/scripts/monitor.sh collect >> $LOG_DIR/monitor.log 2>&1
15 3 * * *  root $ROOT_DIR/scripts/backup-server.sh >> $LOG_DIR/backup.log 2>&1
EOF
chmod 644 /etc/cron.d/bsi-remote

cat > /etc/logrotate.d/bsi-remote <<EOF
$LOG_DIR/*.log $LOG_DIR/*.csv {
    weekly
    rotate 8
    compress
    delaycompress
    missingok
    notifempty
    copytruncate
}
EOF

chmod +x "$ROOT_DIR"/scripts/*.sh

# ---------------------------------------------------------------- resumo
cat <<EOF

=====================================================================
 BSI Remote — servidor pronto
---------------------------------------------------------------------
 Servidor ID/Relay : $PUBLIC_HOST  (21115-21117)
 Página download   : https://$WEB_HOST   (proxy: $PROXY -> 127.0.0.1:$WEB_LOCAL_PORT)
 Chave PÚBLICA     : $PUBKEY
---------------------------------------------------------------------
 Use a chave pública no build dos aplicativos (secret BSI_SERVER_PUBKEY).
 A chave PRIVADA fica só em $SERVER_DIR/data/id_ed25519 — nunca
 copie para o aplicativo; faça backup fora da VPS (backups/).
 Status:  $ROOT_DIR/scripts/monitor.sh status
=====================================================================
EOF
