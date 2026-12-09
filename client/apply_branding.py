#!/usr/bin/env python3
"""Aplica a personalização BSI Remote sobre um checkout do RustDesk.

Estratégia: em vez de manter um fork inteiro, aplicamos um conjunto pequeno e
auditável de substituições + arquivos novos sobre uma TAG oficial do RustDesk.
Cada substituição exige encontrar exatamente o trecho esperado: se o upstream
mudar, o script falha com mensagem clara (nada de build "meio personalizado").

Uso:
  python client/apply_branding.py <dir-rustdesk> --profile cliente|tecnico \
      --pubkey <CHAVE_PUBLICA_DO_SERVIDOR> [--host remote.bsitecnologia.com.br] \
      [--whatsapp 5512981194040]

Testado com RustDesk 1.5.5 (RUSTDESK_TAG em client/build.env).
"""
from __future__ import annotations

import argparse
import base64
import re
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
OVERLAY = HERE / "overlay"
BRAND_OUT = REPO / "branding" / "out"
BRAND_SVG = REPO / "branding" / "icon.svg"

PROFILES = {
    # perfil: (APP_NAME interno — só letras/números/hífen, exigência do RustDesk;
    #          descrição do executável)
    "cliente": ("BSI-Remote", "BSI Remote - Suporte Tecnico (Cliente)"),
    "tecnico": ("BSI-Remote-Tecnico", "BSI Remote - Tecnico"),
}

COPYRIGHT = ("Copyright (C) 2026 BSI Tecnologia. Baseado no RustDesk, "
             "Copyright (C) Purslane Tech Pte. Ltd. Licenca AGPL-3.0.")


class Patcher:
    def __init__(self, root: Path):
        self.root = root
        self.count = 0

    def replace(self, rel: str, old: str, new: str, count: int = 1) -> None:
        path = self.root / rel
        text = path.read_text(encoding="utf-8")
        if new in text:
            print(f"  = {rel}: já aplicado")
            return
        found = text.count(old)
        if found != count:
            sys.exit(f"ERRO: {rel}: esperado {count} ocorrência(s) de\n  {old!r}\n"
                     f"encontrado {found}. O upstream mudou: revise apply_branding.py.")
        path.write_text(text.replace(old, new), encoding="utf-8", newline="")
        self.count += 1
        print(f"  ~ {rel}")

    def regex(self, rel: str, pattern: str, repl: str) -> None:
        path = self.root / rel
        text = path.read_text(encoding="utf-8")
        new, n = re.subn(pattern, repl, text, flags=re.M)
        if n == 0 and repl not in text:
            sys.exit(f"ERRO: {rel}: padrão não encontrado: {pattern!r}")
        path.write_text(new, encoding="utf-8", newline="")
        self.count += 1
        print(f"  ~ {rel}")

    def copy(self, src: Path, rel: str, subst: dict[str, str] | None = None) -> None:
        dst = self.root / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        if subst:
            text = src.read_text(encoding="utf-8")
            for k, v in subst.items():
                text = text.replace(k, v)
            left = re.findall(r"@@BSI_[A-Z_]+@@", text)
            if left:
                sys.exit(f"ERRO: placeholders não substituídos em {rel}: {left}")
            dst.write_text(text, encoding="utf-8", newline="\n")
        else:
            shutil.copyfile(src, dst)
        print(f"  + {rel}")


def validate_pubkey(key: str) -> str:
    try:
        raw = base64.b64decode(key, validate=True)
    except Exception:
        sys.exit("ERRO: --pubkey não é base64 válido.")
    if len(raw) != 32:
        sys.exit("ERRO: --pubkey deve ser a chave PÚBLICA ed25519 (32 bytes, conteúdo de "
                 "id_ed25519.pub). Nunca use a chave privada.")
    return key


def main() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("rustdesk_dir", type=Path)
    ap.add_argument("--profile", choices=PROFILES, required=True)
    ap.add_argument("--pubkey", required=True, help="conteúdo de server/data/id_ed25519.pub")
    ap.add_argument("--host", default="remote.bsitecnologia.com.br")
    ap.add_argument("--whatsapp", default="5512981194040",
                    help="número (só dígitos, com DDI) que recebe os dados pelo WhatsApp; vazio = o cliente escolhe")
    a = ap.parse_args()

    root: Path = a.rustdesk_dir.resolve()
    if not (root / "src" / "core_main.rs").exists():
        sys.exit(f"ERRO: {root} não parece um checkout do RustDesk.")
    pubkey = validate_pubkey(a.pubkey.strip())
    if not re.fullmatch(r"[A-Za-z0-9.-]+", a.host):
        sys.exit("ERRO: --host inválido.")
    whatsapp = re.sub(r"\D", "", a.whatsapp)
    app_name, description = PROFILES[a.profile]
    p = Patcher(root)

    print(f"BSI Remote: perfil={a.profile} app={app_name} servidor={a.host}")

    # ------------------------------------------------------------ servidor/chave (hbb_common)
    cfg = "libs/hbb_common/src/config.rs"
    p.replace(cfg, 'pub static ref APP_NAME: RwLock<String> = RwLock::new("RustDesk".to_owned());',
              f'pub static ref APP_NAME: RwLock<String> = RwLock::new("{app_name}".to_owned());')
    p.replace(cfg, 'pub const RENDEZVOUS_SERVERS: &[&str] = &["rs-ny.rustdesk.com"];',
              f'pub const RENDEZVOUS_SERVERS: &[&str] = &["{a.host}"];')
    p.regex(cfg, r'^pub const RS_PUB_KEY: &str = "[^"]*";',
            f'pub const RS_PUB_KEY: &str = "{pubkey}";')

    # ------------------------------------------------------------ perfil embutido (Rust)
    p.copy(OVERLAY / "src" / "bsi_profile.rs", "src/bsi_profile.rs", {
        "@@BSI_PROFILE@@": a.profile,
        "@@BSI_APP_NAME@@": app_name,
        "@@BSI_HOST@@": a.host,
        "@@BSI_PUBKEY@@": pubkey,
    })
    p.replace("src/lib.rs", "pub mod common;\n", "pub mod common;\npub mod bsi_profile;\n")
    p.replace("src/common.rs", "pub fn load_custom_client() {\n",
              "pub fn load_custom_client() {\n"
              "    // BSI Remote: perfil embutido no lugar do custom.txt assinado (RustDesk Pro).\n"
              "    crate::bsi_profile::apply();\n"
              "}\n\n"
              "#[allow(dead_code)]\n"
              "fn load_custom_client_upstream() {\n")

    # ------------------------------------------------------------ metadados do executável
    p.replace("Cargo.toml", 'LegalCopyright = "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved."',
              f'LegalCopyright = "{COPYRIGHT}"\nCompanyName = "BSI Tecnologia"')
    p.replace("Cargo.toml", 'ProductName = "RustDesk"\nFileDescription = "RustDesk Remote Desktop"\nOriginalFilename = "rustdesk.exe"',
              f'ProductName = "BSI Remote"\nFileDescription = "{description}"\nOriginalFilename = "{app_name}.exe"')
    # Empacotador portátil (o .exe de arquivo único que o cliente baixa)
    p.replace("libs/portable/Cargo.toml",
              'LegalCopyright = "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved."\n'
              'ProductName = "RustDesk"\nOriginalFilename = "rustdesk.exe"\nFileDescription = "RustDesk Remote Desktop"',
              f'LegalCopyright = "{COPYRIGHT}"\nCompanyName = "BSI Tecnologia"\n'
              f'ProductName = "BSI Remote"\nOriginalFilename = "{app_name}.exe"\nFileDescription = "{description}"')
    rc = "flutter/windows/runner/Runner.rc"
    p.replace(rc, 'VALUE "CompanyName", "Purslane Tech Pte. Ltd." "\\0"', 'VALUE "CompanyName", "BSI Tecnologia" "\\0"')
    p.replace(rc, 'VALUE "FileDescription", "RustDesk Remote Desktop" "\\0"', f'VALUE "FileDescription", "{description}" "\\0"')
    p.replace(rc, 'VALUE "LegalCopyright", "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved." "\\0"',
              f'VALUE "LegalCopyright", "{COPYRIGHT}" "\\0"')
    p.replace(rc, 'VALUE "OriginalFilename", "rustdesk.exe" "\\0"', f'VALUE "OriginalFilename", "{app_name}.exe" "\\0"')
    p.replace(rc, 'VALUE "ProductName", "RustDesk" "\\0"', 'VALUE "ProductName", "BSI Remote" "\\0"')
    p.replace("flutter/windows/runner/main.cpp", 'std::wstring app_name = L"RustDesk";',
              f'std::wstring app_name = L"{app_name}";')

    # ------------------------------------------------------------ cores da marca (Flutter)
    common = "flutter/lib/common.dart"
    p.replace(common, "static const Color accent = Color(0xFF0071FF);", "static const Color accent = Color(0xFF2563EB);")
    p.replace(common, "static const Color accent50 = Color(0x770071FF);", "static const Color accent50 = Color(0x772563EB);")
    p.replace(common, "static const Color accent80 = Color(0xAA0071FF);", "static const Color accent80 = Color(0xAA2563EB);")
    p.replace(common, "static const Color button = Color(0xFF2C8CFF);", "static const Color button = Color(0xFF2563EB);")
    p.replace(common, "static const Color idColor = Color(0xFF00B6F0);", "static const Color idColor = Color(0xFF06B6D4);")

    # ------------------------------------------------------------ painel do Cliente (Flutter)
    p.copy(OVERLAY / "flutter/lib/desktop/widgets/bsi_support_panel.dart",
           "flutter/lib/desktop/widgets/bsi_support_panel.dart",
           {"@@BSI_WHATSAPP@@": whatsapp})
    home = "flutter/lib/desktop/pages/desktop_home_page.dart"
    p.replace(home, "import '../widgets/button.dart';\n",
              "import '../widgets/button.dart';\nimport '../widgets/bsi_support_panel.dart';\n")
    p.replace(home, "      if (!isOutgoingOnly) buildPasswordBoard(context),\n",
              "      if (!isOutgoingOnly) buildPasswordBoard(context),\n"
              "      if (isIncomingOnly) const BsiSupportPanel(),\n")

    # ------------------------------------------------------------ ícones e logos
    assets = {
        "logo.png": "flutter/assets/logo.png",
        "logo_light.png": "flutter/assets/logo_light.png",
        "logo_dark.png": "flutter/assets/logo_dark.png",
        "icon.png": "flutter/assets/icon.png",
        "app_icon.ico": "flutter/assets/icon.ico",
    }
    for src, dst in assets.items():
        p.copy(BRAND_OUT / src, dst)
    p.copy(BRAND_SVG, "flutter/assets/icon.svg")
    p.copy(BRAND_OUT / "app_icon.ico", "flutter/windows/runner/resources/app_icon.ico")
    p.copy(BRAND_OUT / "app_icon.ico", "res/icon.ico")
    p.copy(BRAND_OUT / "tray-icon.ico", "res/tray-icon.ico")
    p.copy(BRAND_OUT / "icon.png", "res/icon.png")
    p.copy(BRAND_OUT / "portable-label.png", "libs/portable/src/res/label.png")

    # Aviso de atribuição exigido pela licença, junto do binário
    p.copy(REPO / "NOTICE.md", "BSI-NOTICE.md")

    print(f"OK: {p.count} alterações aplicadas.")


if __name__ == "__main__":
    main()
