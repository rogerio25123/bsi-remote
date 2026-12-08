# Servidor — instalação, operação e manutenção

## Estado atual da produção

| Item | Valor |
|---|---|
| VPS | 195.200.2.179 (Ubuntu 20.04, compartilhada com outros sistemas) |
| Diretório | `/opt/bsi-remote` (`server/`, `scripts/`, `website/`, `backups/`) |
| Containers | `bsi-remote-server` (hbbs+hbbr), `bsi-remote-web` (Nginx) |
| Chave **pública** | `ER5IczpYvpJEFRL50Cb+LLPR7UmtHRS4bpNPf76+7vc=` |
| Chave privada | `/opt/bsi-remote/server/data/id_ed25519` (600, nunca sai da VPS, exceto nos backups) |
| Página | https://suporte.bsitecnologia.com.br (Apache → 127.0.0.1:7061) |
| Certificado | Let's Encrypt, renovação automática (`certbot.timer`) |
| Cron | `/etc/cron.d/bsi-remote`: monitoramento a cada 5 min, backup às 03:15 |
| Logs | `/var/log/bsi-remote/` (logrotate semanal); containers: json-file 10 MB × 3 |

A implantação **não alterou** nenhum outro vhost, container ou porta. Foram adicionados só: o vhost
`bsi-remote*.conf`, quatro regras no UFW, o cron e o logrotate acima.

## DNS

| Tipo | Nome | Valor | Uso |
|---|---|---|---|
| A | `remote.bsitecnologia.com.br` | 195.200.2.179 | hbbs/hbbr (embutido nos apps) |
| A | `suporte.bsitecnologia.com.br` | 195.200.2.179 | página de download |

Não use proxy/CDN (ex.: Cloudflare "nuvem laranja") em `remote.`: o tráfego é TCP/UDP bruto.
Se trocar o IP da VPS, basta atualizar o DNS. Os apps usam o nome, não o IP.

## Portas

| Porta | Protocolo | Serviço | Pública? | Função |
|---|---|---|---|---|
| 21115 | TCP | hbbs | sim | teste de tipo de NAT |
| 21116 | TCP + UDP | hbbs | sim | registro de ID, sinalização, hole punching |
| 21117 | TCP | hbbr | sim | relay (quando o P2P falha) |
| 21118 / 21119 | TCP | hbbs/hbbr (WebSocket) | **não** | só para cliente web; bloqueadas no UFW |
| 7061 | TCP | Nginx (página) | **não** (127.0.0.1) | atrás do Apache |
| 80 / 443 | TCP | Apache (existente) | sim | HTTPS da página |

## Instalação em uma VPS nova (Ubuntu 24.04, 1 vCPU / 1 GB)

```bash
# como root
apt-get update && apt-get install -y git
git clone https://github.com/rogerio25123/bsi-remote /opt/bsi-remote
cd /opt/bsi-remote
cp server/.env.example server/.env   # revise domínios e e-mail
bash scripts/install-server.sh --enable-ufw
```

O script é idempotente: verifica conflitos de porta, instala o Docker se faltar, sobe os containers,
mostra a chave pública, configura o UFW (só ativa o firewall com `--enable-ufw`), configura o proxy
(Apache se existir, senão Nginx) e emite o certificado quando o DNS já aponta para a VPS.

> **Migrar de VPS sem trocar os apps:** restaure um backup (que contém a chave privada) na VPS nova
> **antes** de rodar o `install-server.sh`. Com a mesma chave, todos os executáveis já distribuídos
> continuam funcionando. Com uma chave nova, é preciso recompilar e redistribuir os apps.

## Operação

```bash
/opt/bsi-remote/scripts/monitor.sh status   # saúde, CPU/RAM, conexões, tráfego por porta
tail -f /var/log/bsi-remote/metrics.csv     # histórico (5 em 5 min)
docker logs -f bsi-remote-server            # logs do hbbs/hbbr (sem senhas)
```

`monitor.sh collect` (cron) também **reinicia sozinho** um container `unhealthy` ou com as portas
21116/21117 fechadas e registra um ALERTA em `/var/log/bsi-remote/monitor.log`.

## Backup e restauração

- Automático todo dia às 03:15 em `/opt/bsi-remote/backups/` (mantém os 14 últimos, permissão 600).
- Manual: `sudo /opt/bsi-remote/scripts/backup-server.sh`
- **Copie os backups para fora da VPS** (contêm a chave privada). Exemplo, a partir do seu PC:
  `scp root@195.200.2.179:/opt/bsi-remote/backups/bsi-remote-*.tar.gz ./backups-bsi-remote/`

Para restaurar:

```bash
cd /opt/bsi-remote/server && docker compose down
tar -xzf ../backups/bsi-remote-AAAAMMDD-HHMMSS.tar.gz -C /opt/bsi-remote
docker compose up -d
```

## Atualização do servidor

```bash
sudo /opt/bsi-remote/scripts/update-server.sh            # re-pull da versão atual
sudo /opt/bsi-remote/scripts/update-server.sh 1.1.17     # nova versão
```

O script faz um backup antes, espera o health check e reverte para a versão anterior se o
servidor não subir saudável. As notas de versão ficam em https://github.com/rustdesk/rustdesk-server/releases.

## Publicar novos executáveis na página

Depois de um build verde no GitHub Actions:

```bash
scripts/publish-downloads.sh            # usa o último build bem-sucedido
```

O script confere os SHA-256, troca a pasta `server/downloads` de forma atômica e atualiza o
`version.json` lido pela página.

## Segurança do servidor

- hbbs/hbbr com `-k _`: só aceitam clientes com a chave pública correta.
- Containers com `no-new-privileges`, limites de CPU/RAM/PIDs; Nginx com filesystem somente leitura.
- Página com HSTS, CSP restritiva, `X-Frame-Options: DENY` e sem recursos de terceiros (nada de Google Fonts/analytics).
- Nenhuma senha de sessão passa pelo servidor: a autenticação é ponta a ponta entre os apps.

## LGPD

O hbbs guarda no `db_v2.sqlite3` o ID, a chave pública e o último IP de cada dispositivo, e registra
nos logs (rotacionados) os IPs das conexões. O conteúdo das sessões é criptografado ponta a ponta e
não é gravado. Inclua o BSI Remote na política de privacidade da BSI Tecnologia (finalidade: suporte
técnico; base legal: execução de contrato/legítimo interesse; retenção: a dos logs, por padrão
cerca de 30 dias com 10 MB × 3 por container).
