#!/usr/bin/env bash
# BSI Remote — monitoramento leve (sem agentes extras).
#
#   scripts/monitor.sh status    relatório legível (CPU, RAM, rede, conexões, saúde)
#   scripts/monitor.sh collect   grava uma linha em /var/log/bsi-remote/metrics.csv
#                                e reinicia o servidor se estiver "unhealthy"
#                                (executado a cada 5 min pelo cron)
#
# Tráfego: o hbbs/hbbr usam a rede do host, então medimos
#   - bytes RECEBIDOS por porta, pelos contadores das regras do UFW;
#   - conexões TCP estabelecidas em 21116/21117 (sessões ativas / relay);
#   - totais da interface de rede do host (referência).
set -Euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR=/var/log/bsi-remote
CSV="$LOG_DIR/metrics.csv"
CONTAINERS=(bsi-remote-server bsi-remote-web)

port_open() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }
estab() { ss -Htn state established "( sport = :$1 )" 2>/dev/null | wc -l; }
health() { docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$1" 2>/dev/null || echo ausente; }

# Bytes recebidos acumulados pelas regras UFW de uma porta (0 se indisponível)
ufw_bytes() {
  iptables -L ufw-user-input -nvx 2>/dev/null \
    | awk -v p="dpt:$1" '$0 ~ p" " || $0 ~ p"$" {s+=$2} END {print s+0}'
}

iface="$(ip route show default 2>/dev/null | awk '{print $5; exit}')"
if_bytes() { cat "/sys/class/net/$iface/statistics/$1" 2>/dev/null || echo 0; }

stats_line() { # nome -> "cpu%;mem_usado;mem%"
  docker stats --no-stream --format '{{.CPUPerc}};{{.MemUsage}};{{.MemPerc}}' "$1" 2>/dev/null \
    | sed -E 's# / [^;]+##' || echo "n/a;n/a;n/a"
}

case "${1:-status}" in
  collect)
    install -d -m 755 "$LOG_DIR"
    [[ -f "$CSV" ]] || echo "timestamp,server_health,server_cpu,server_mem,server_mem_pct,web_health,web_cpu,web_mem,conn_21116,conn_21117,rx_21115,rx_21116,rx_21117,host_rx,host_tx" > "$CSV"
    sh="$(health bsi-remote-server)"; wh="$(health bsi-remote-web)"
    IFS=';' read -r scpu smem smemp <<<"$(stats_line bsi-remote-server)"
    IFS=';' read -r wcpu wmem _ <<<"$(stats_line bsi-remote-web)"
    echo "$(date -Is),$sh,$scpu,$smem,$smemp,$wh,$wcpu,$wmem,$(estab 21116),$(estab 21117),$(ufw_bytes 21115),$(ufw_bytes 21116),$(ufw_bytes 21117),$(if_bytes rx_bytes),$(if_bytes tx_bytes)" >> "$CSV"

    # Auto-recuperação: restart só se unhealthy ou porta fechada
    if [[ "$sh" == unhealthy ]] || ! port_open 21116 || ! port_open 21117; then
      echo "$(date -Is) ALERTA: servidor com problema (health=$sh). Reiniciando..."
      docker restart bsi-remote-server >/dev/null
    fi
    if [[ "$wh" == unhealthy ]]; then
      echo "$(date -Is) ALERTA: página de download unhealthy. Reiniciando..."
      docker restart bsi-remote-web >/dev/null
    fi
    ;;

  status)
    echo "== BSI Remote — $(date '+%d/%m/%Y %H:%M:%S') =="
    for c in "${CONTAINERS[@]}"; do
      printf '%-20s %s\n' "$c" "$(health "$c")"
    done
    echo
    docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.PIDs}}' "${CONTAINERS[@]}" 2>/dev/null
    echo
    for p in 21115 21116 21117; do
      printf 'Porta %-6s %-8s conexões TCP ativas: %s\n' "$p" "$(port_open "$p" && echo aberta || echo FECHADA)" "$(estab "$p")"
    done
    printf 'UDP 21116  %s\n' "$(ss -Hlun '( sport = :21116 )' | grep -q . && echo escutando || echo FECHADA)"
    echo
    echo "Tráfego recebido (desde o último reset do firewall):"
    for p in 21115 21116 21117; do
      b="$(ufw_bytes "$p")"
      printf '  %-6s %s\n' "$p" "$(numfmt --to=iec --suffix=B "$b" 2>/dev/null || echo "${b}B")"
    done
    echo "Interface $iface: RX $(numfmt --to=iec --suffix=B "$(if_bytes rx_bytes)") / TX $(numfmt --to=iec --suffix=B "$(if_bytes tx_bytes)")"
    echo
    pub="$ROOT_DIR/server/data/id_ed25519.pub"
    [[ -f "$pub" ]] && echo "Chave pública: $(cat "$pub")"
    [[ -f "$CSV" ]] && echo "Histórico: $CSV ($(($(wc -l <"$CSV") - 1)) amostras)"
    ;;

  *) echo "uso: $0 {status|collect}" >&2; exit 2 ;;
esac
