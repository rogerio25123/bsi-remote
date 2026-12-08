# Licenciamento — análise e obrigações

## Licenças envolvidas

| Componente | Licença | Observação |
|---|---|---|
| RustDesk (cliente) | **AGPL-3.0** | base do aplicativo |
| hbb_common, scrap, enigo e demais `libs/` do RustDesk | AGPL-3.0 / MIT | parte do código-fonte do RustDesk |
| RustDesk Server OSS (hbbs/hbbr) | **AGPL-3.0** | usado **sem modificação**, imagem oficial |
| Flutter / Dart | BSD-3-Clause | |
| Crates Rust e pacotes Dart | majoritariamente MIT / Apache-2.0 / BSD | listados nos `Cargo.lock` / `pubspec.lock` |
| ffmpeg, libvpx, aom, opus (vcpkg) | LGPL-2.1+ / BSD | estáticos, como no build oficial do RustDesk |
| usbmmidd (monitor virtual) | redistribuído pelo projeto RustDesk | mesmo pacote do build oficial |
| Nginx, Docker | BSD-2 / Apache-2.0 | infraestrutura |

## Obrigações da AGPL-3.0 e como o projeto as cumpre

| Obrigação | Como cumprimos |
|---|---|
| Disponibilizar o **código-fonte correspondente** a quem recebe o binário | Repositório público do BSI Remote + tag do RustDesk em cada `version.json`. A página `/codigo-fonte` liga tudo. Fazemos também a oferta de envio sob pedido. |
| Licenciar as modificações sob a AGPL-3.0 | `LICENSE` (AGPL-3.0) no repositório e cabeçalhos nos arquivos novos |
| Manter os avisos de copyright e de licença | `NOTICE.md` também é distribuído junto do app (`AVISOS-LEGAIS.md` + `LICENSE-AGPL-3.0.txt` na pasta do programa); "Powered by RustDesk" mantido na tela inicial; "Sobre" do RustDesk preservado |
| Informar a ausência de garantia | `NOTICE.md`, página `/codigo-fonte` e o texto da licença |
| Rede (seção 13) | O servidor hbbs/hbbr roda **sem modificações**, então a seção 13 não gera obrigação extra. Se um dia o servidor for modificado, publique também essas modificações. |

### Scripts de build

A AGPL considera "código-fonte correspondente" também os scripts necessários para gerar o binário.
Por isso o `apply_branding.py`, o workflow, o `.iss` e os assets ficam no repositório público.
Os **segredos** (certificado de assinatura) não fazem parte do código-fonte correspondente e ficam
nos secrets do GitHub.

## Marcas

O nome "RustDesk" e o logotipo são marcas dos seus titulares. O BSI Remote usa nome e ícones próprios
e só cita o RustDesk como atribuição ("baseado no RustDesk"), sem sugerir endosso.

## RustDesk Pro

**Não** foi usado nenhum código, binário ou recurso exclusivo do RustDesk Server Pro: console web,
catálogo de endereços compartilhado, login OIDC/LDAP, gerador de cliente personalizado, auditoria central,
grupos de dispositivos/estratégias. Itens equivalentes estão em "Evolução futura" em `ARQUITETURA.md`,
como desenvolvimento próprio ou licenciamento do Pro.

## Checklist a cada release

- [ ] Repositório público atualizado com o commit exato do build (o workflow registra o commit)
- [ ] `version.json` com a tag do RustDesk (`rustdesk`)
- [ ] Página `/codigo-fonte` acessível
- [ ] `AVISOS-LEGAIS.md` e `LICENSE-AGPL-3.0.txt` dentro da pasta do app instalado
