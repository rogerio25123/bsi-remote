# BSI Remote

Solução de acesso remoto da **BSI Tecnologia** para o suporte técnico aos clientes, construída sobre o
[RustDesk](https://github.com/rustdesk/rustdesk) open source (AGPL-3.0) com servidor próprio.

- **Página de download:** https://suporte.bsitecnologia.com.br
- **Servidor ID/Relay:** `remote.bsitecnologia.com.br` (hbbs/hbbr, portas 21115–21117)
- **Chave pública do servidor:** `ER5IczpYvpJEFRL50Cb+LLPR7UmtHRS4bpNPf76+7vc=`

## Estrutura

```text
bsi-remote/
├── client/                  personalização aplicada sobre uma tag oficial do RustDesk
│   ├── build.env            versão, tag do RustDesk, servidor, chave pública, WhatsApp
│   ├── apply_branding.py    aplica nome, servidor, perfil, cores, ícones e painel
│   └── overlay/             arquivos novos (perfil Rust + painel Flutter do Cliente)
├── server/                  docker-compose (hbbs/hbbr + Nginx), proxy, .env
├── website/                 página de download (estática)
├── branding/                ícone/logos e gerador (paleta do site da BSI)
├── installers/              Inno Setup (BSI-Remote-Setup.exe) e assinatura digital
├── scripts/                 instalar, backup, atualizar, monitorar, publicar downloads
├── docs/                    arquitetura, servidor, build, licenciamento, testes
└── .github/workflows/       build Windows (Cliente, Técnico, Setup)
```

## Começo rápido

| Tarefa | Comando / documento |
|---|---|
| Instalar ou reinstalar o servidor | `sudo bash scripts/install-server.sh` — [docs/SERVIDOR.md](docs/SERVIDOR.md) |
| Ver saúde, CPU, RAM e tráfego | `/opt/bsi-remote/scripts/monitor.sh status` |
| Compilar os apps | Actions → build-windows — [docs/BUILD.md](docs/BUILD.md) |
| Publicar os .exe na página | `scripts/publish-downloads.sh` |
| Validar (Fase 4) | [docs/TESTES.md](docs/TESTES.md) |
| Arquitetura e limitações do OSS | [docs/ARQUITETURA.md](docs/ARQUITETURA.md) |
| Obrigações da AGPL | [docs/LICENCIAMENTO.md](docs/LICENCIAMENTO.md) |

## Aplicativos

| Executável | Perfil | Para quem |
|---|---|---|
| `BSI-Remote-Cliente.exe` | só recebe conexões; tela simplificada (ID, senha, copiar, WhatsApp) | cliente, sem instalar |
| `BSI-Remote-Setup.exe` | igual ao Cliente, instalado como serviço; acesso não supervisionado opcional | clientes recorrentes |
| `BSI-Remote-Tecnico.exe` | só inicia conexões; recentes, favoritos, várias sessões | técnicos da BSI |

Todos vêm com o servidor e a chave pública embutidos e travados. Não há nada para configurar.

## Licença

AGPL-3.0, a mesma do RustDesk. Veja [LICENSE](LICENSE) e [NOTICE.md](NOTICE.md).
O BSI Remote não é um produto oficial do RustDesk.
