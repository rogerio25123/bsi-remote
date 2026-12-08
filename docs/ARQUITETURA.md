# Arquitetura técnica — BSI Remote

## Visão geral

```text
          Cliente (BSI-Remote-Cliente.exe / Setup)          Técnico (BSI-Remote-Tecnico.exe)
          perfil "incoming": só recebe conexões              perfil "outgoing": só inicia conexões
                     │                                                  │
                     │ 1. registra ID (21116 UDP/TCP)                   │ 2. pede conexão ao ID
                     ▼                                                  ▼
          ┌──────────────────────── remote.bsitecnologia.com.br (VPS) ─────────────────────────┐
          │  hbbs  (rendezvous/ID)  21115/tcp NAT test · 21116/tcp+udp registro/hole punching   │
          │  hbbr  (relay)          21117/tcp — só usado quando o P2P falha                     │
          │  chave ed25519 em /opt/bsi-remote/server/data (pública embutida nos apps)           │
          └─────────────────────────────────────────────────────────────────────────────────────┘
                     │                                                  │
                     └──────── 3. sessão P2P direta (UDP hole punching) ┘
                               ou via hbbr quando NAT/CGNAT impede o P2P
                               — sempre criptografada ponta a ponta —

          suporte.bsitecnologia.com.br → Apache (443, Let's Encrypt) → 127.0.0.1:7061 → Nginx (container)
                                         página de download + /download/*.exe
```

### Componentes

| Componente | Tecnologia | Onde | Observações |
|---|---|---|---|
| App Cliente | RustDesk 1.5.5 (Rust + Flutter) + perfil BSI | PC do cliente | `conn-type=incoming`, configurações bloqueadas, painel de atendimento |
| App Técnico | o mesmo código, perfil `tecnico` | PC do técnico | `conn-type=outgoing`, recentes/favoritos/apelidos locais |
| hbbs + hbbr | `rustdesk/rustdesk-server-s6:1.1.16` | VPS, `network_mode: host` | ~8 MB de RAM em repouso; limite de 256 MB |
| Página | `nginx:1.28-alpine`, somente leitura | VPS, `127.0.0.1:7061` | ~10 MB de RAM; limite de 64 MB |
| Proxy HTTPS | Apache já existente na VPS | VPS, 80/443 | vhost novo `bsi-remote.conf` + `bsi-remote-le-ssl.conf` |

### Por que assim

- **Sem fork do RustDesk.** `client/apply_branding.py` aplica cerca de 20 alterações pequenas e verificáveis sobre uma **tag oficial**. Para atualizar o RustDesk basta trocar `RUSTDESK_TAG` em `client/build.env`; se o upstream mudar algum trecho, o script para com um erro claro.
- **Perfil embutido em vez de `custom.txt`.** O RustDesk OSS só aceita `custom.txt` assinado pela chave da RustDesk (recurso do gerador Pro). O BSI Remote troca `load_custom_client()` por `src/bsi_profile.rs`, com os valores fixados na compilação. Assim não há arquivo externo que possa ser adulterado.
- **Servidor travado.** O servidor e a chave pública ficam nas constantes (`RENDEZVOUS_SERVERS`, `RS_PUB_KEY`) e também em `OVERWRITE_SETTINGS`. O usuário não consegue apontar o app para outro servidor, nem para os servidores públicos do RustDesk.
- **Nenhuma chamada HTTP.** `register-device=N` desliga a API (heartbeat e registro de dispositivo). A verificação de atualização no rustdesk.com já vem desligada para clientes com nome próprio.
- **`network_mode: host`** preserva o IP real dos pares (necessário para o hole punching) e evita o NAT/docker-proxy no UDP. Por isso as portas são controladas pelo UFW.
- **`ENCRYPTED_ONLY=1`** (`-k _`): hbbs/hbbr recusam clientes sem a chave pública correta, então terceiros não usam a sua VPS como relay.

## Fluxo de atendimento

1. O cliente baixa o `BSI-Remote-Cliente.exe` em suporte.bsitecnologia.com.br e abre (sem instalar).
2. O app se registra em `remote.bsitecnologia.com.br:21116` e mostra o ID e a senha temporária (6 dígitos).
3. O cliente passa os dados ao técnico por telefone ou pelo botão do WhatsApp.
4. O técnico digita o ID no BSI Remote Técnico. O hbbs tenta o P2P e, se não der, usa o relay (hbbr).
5. O técnico entra com a senha temporária, **ou** o cliente clica em **Aceitar** na janela de conexão (`approve-mode` = ambos).
6. Durante a sessão, a janela de conexão (CM) do RustDesk fica sempre visível (`allow-hide-cm=N` travado), com permissões e o botão **Desconectar**.
7. Quando a sessão termina, a senha temporária é renovada.

## Funcionalidades: open source × Pro × desenvolvimento complementar

| Requisito | Situação | Como |
|---|---|---|
| ID + senha temporária, aceitar/recusar, encerrar sessão | ✅ OSS | janela CM nativa |
| Indicador de sessão ativa | ✅ OSS | CM sempre visível + ícone na bandeja |
| Visualizar/controlar tela, teclado, mouse | ✅ OSS | |
| Transferência de arquivos, área de transferência | ✅ OSS | |
| Múltiplos monitores, tela cheia, qualidade/resolução | ✅ OSS | barra de ferramentas da sessão |
| Reiniciar remoto e reconectar | ✅ OSS | "Reiniciar remoto" exige a versão **instalada** (serviço) no cliente; a reconexão automática também |
| Múltiplas sessões simultâneas (abas) | ✅ OSS | |
| Histórico local, favoritos, apelido por computador | ✅ OSS | abas Recentes/Favoritos; renomear o par = nome/empresa |
| Acesso não supervisionado | ✅ OSS | Setup → senha permanente + serviço |
| Proteção contra força bruta | ✅ OSS | bloqueio por ID/IP/prefixo IPv6 após tentativas erradas |
| Catálogo de endereços **compartilhado**, login de técnicos | ⛔ Pro (API) | desativado (`disable-ab`, `disable-account`) |
| Painel web, auditoria central, permissões por técnico, 2FA de conta | ⛔ Pro | ver "Evolução futura" |
| Gerador de cliente personalizado | ⛔ Pro | substituído pelo `apply_branding.py` (OSS) |
| Página/instalador/painel simplificado com marca própria | 🛠 desenvolvido pela BSI | este repositório |

Nenhum código do RustDesk Pro foi usado.

## Limitações conhecidas

- **Executáveis sem assinatura digital:** até haver certificado de code signing, o SmartScreen exibe "O Windows protegeu o computador". A estrutura já está pronta (`installers/sign.ps1` + secrets). Recomendação: certificado OV/EV, ou Azure Trusted Signing (mais barato).
- **Portátil sem privilégio de administrador:** não controla janelas de administrador (UAC) nem a tela de login. Para isso, use o Setup ou aceite a elevação que o próprio app oferece.
- **A versão instalada sempre usa o serviço do Windows:** no RustDesk, remover o serviço desliga as conexões de entrada (`stop-service=Y`). A opção "inicialização automática" do Setup controla só o ícone na bandeja. Quem não quer nada instalado usa a versão portátil.
- **Sem histórico centralizado:** os logs do hbbs registram ID, IP e horários de registro e conexão, mas não "quem atendeu quem". Isso exige o painel futuro.
- **CGNAT dos dois lados:** o P2P costuma falhar e a sessão passa pelo relay. Isso funciona, mas consome banda da VPS (veja `scripts/monitor.sh`).

## Recursos (medidos na implantação)

| Serviço | RAM em repouso | CPU em repouso |
|---|---|---|
| bsi-remote-server (hbbs+hbbr) | ~8 MB | <1 % |
| bsi-remote-web (Nginx) | ~10 MB | ~0 % |

No relay, cada sessão de vídeo usa tipicamente de 0,1 a 3 Mbit/s (depende da resolução e do movimento na tela). Sessões P2P não passam pela VPS.

## Evolução futura (sem aumentar a complexidade da v1)

A arquitetura já deixa espaço para:

- **Painel web / API própria:** subdomínio próprio (ex.: `painel.`). Para ativar, basta tirar `register-device=N` e apontar `api-server` em `bsi_profile.rs`. O cliente passa a enviar heartbeat/sysinfo (online/offline, inventário) para essa API. O protocolo da API é público no código do cliente (`src/hbbs_http/`), mas a implementação do servidor fica por nossa conta. Também é possível licenciar o RustDesk Server Pro.
- **Cadastro de empresas, técnicos e dispositivos, relatórios e permissões:** no painel, com banco próprio (PostgreSQL já existe na VPS).
- **2FA:** o RustDesk OSS já tem 2FA (TOTP) para acesso ao dispositivo. Para login de técnico, entra no painel.
- **Android:** o mesmo `apply_branding.py` serve (perfil cliente). Falta o job Android no workflow.
- **Atualização automática assinada:** publicar `version.json` assinado e um verificador no cliente, ou usar o fluxo `--update` do RustDesk com um servidor de atualização próprio.
