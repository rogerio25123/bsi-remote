# Build dos aplicativos Windows

## Artefatos

| Arquivo | Conteúdo | Uso |
|---|---|---|
| `BSI-Remote-Cliente.exe` | portátil (arquivo único autoextraível), perfil cliente | atendimento imediato, sem instalar |
| `BSI-Remote-Tecnico.exe` | portátil, perfil técnico | estação dos técnicos |
| `BSI-Remote-Setup.exe` | instalador Inno Setup do perfil cliente | clientes recorrentes / acesso não supervisionado |
| `SHA256SUMS.txt`, `version.json` | checksums e metadados | página de download |

## Como compilar (GitHub Actions — recomendado)

O build do RustDesk para Windows precisa de Rust 1.75, Flutter 3.24.5 com o engine corrigido do RustDesk,
LLVM 15, vcpkg (ffmpeg, libvpx, aom, opus...) e Visual Studio 2022. O workflow
`.github/workflows/build-windows.yml` replica o job oficial do RustDesk e roda em runners do GitHub
(grátis para repositório público). Leva cerca de 60 a 90 minutos no primeiro build e fica mais rápido com o cache do vcpkg.

1. Configure `client/build.env` (versão, tag do RustDesk, servidor, **chave pública**, WhatsApp).
2. Actions → **build-windows** → *Run workflow*, ou crie uma tag:
   ```bash
   git tag v1.0.0 && git push origin v1.0.0   # gera também o GitHub Release
   ```
3. Publique na página: `scripts/publish-downloads.sh`.

### Etapas do workflow

1. `bridge` (Linux): gera o flutter_rust_bridge a partir da tag oficial.
2. `build` (Windows, matriz cliente/técnico): checkout da tag → `apply_branding.py` → build oficial
   (`build.py --portable --flutter --hwcodec --vram`) → renomeia para `<APP_NAME>.exe` → testa `--version`
   → empacota o executável portátil de arquivo único.
3. `setup`: Inno Setup → `BSI-Remote-Setup.exe`, checksums, `version.json`.
4. `release` (só em tags `v*`): cria o GitHub Release com os arquivos.

## Assinatura digital

Estrutura pronta e opcional. Cadastre nos *secrets* do repositório:

| Secret | Valor |
|---|---|
| `WINDOWS_PFX_BASE64` | `base64 -w0 certificado.pfx` |
| `WINDOWS_PFX_PASSWORD` | senha do PFX |

Com os secrets, `installers/sign.ps1` assina as DLLs e EXEs internos, o executável portátil e o Setup
(SHA-256 + carimbo de tempo DigiCert). Sem eles, a etapa só avisa e segue.
Para o Azure Trusted Signing, troque o `signtool` do script pela action `azure/trusted-signing-action`.

## Atualizar a base RustDesk

1. Troque `RUSTDESK_TAG` em `client/build.env` e confira as versões em `env:` do workflow contra o
   `flutter-build.yml` da nova tag (Rust, Flutter, vcpkg commit, hash do engine).
2. Teste localmente se o patch ainda aplica:
   ```bash
   git clone --depth 1 --branch <TAG> --recurse-submodules https://github.com/rustdesk/rustdesk /tmp/rd
   python client/apply_branding.py /tmp/rd --profile cliente --pubkey "$(grep BSI_PUBKEY client/build.env | cut -d= -f2)"
   ```
   Se algum trecho mudou, o script aponta exatamente qual e o arquivo.
3. Rode o workflow e valide com `docs/TESTES.md`.

## Personalização

| O quê | Onde |
|---|---|
| Servidor, chave, WhatsApp, versão | `client/build.env` |
| Regras de cada perfil (opções travadas/padrão) | `client/overlay/src/bsi_profile.rs` |
| Painel do Cliente (botões, textos) | `client/overlay/flutter/lib/desktop/widgets/bsi_support_panel.dart` |
| Cores, ícones, metadados do .exe | `client/apply_branding.py` + `branding/` |
| Ícones/logos | `python branding/generate_assets.py` (gera `branding/out/`) |
| Instalador | `installers/bsi-remote-setup.iss` |

## Build local (opcional)

É possível compilar numa máquina Windows seguindo o mesmo passo a passo do workflow (instalar LLVM 15,
Flutter 3.24.5, Rust 1.75, vcpkg no commit indicado e VS 2022 com C++). Para a equipe, o caminho
suportado é o GitHub Actions, que é reprodutível e não depende da máquina de ninguém.
