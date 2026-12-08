// BSI Remote — perfil embutido do aplicativo (Cliente ou Técnico).
// Copyright (C) 2026 BSI Tecnologia. Licença: AGPL-3.0 (mesma do RustDesk).
//
// Substitui a leitura do `custom.txt` assinado (mecanismo do RustDesk Pro) por
// configurações fixadas em tempo de compilação. Os valores `@@...@@` são
// preenchidos por client/apply_branding.py. Nada aqui é segredo: a chave é a
// PÚBLICA do servidor; a privada nunca sai da VPS.

use hbb_common::config::{
    self, BUILTIN_SETTINGS, DEFAULT_DISPLAY_SETTINGS, DEFAULT_LOCAL_SETTINGS, DEFAULT_SETTINGS,
    HARD_SETTINGS, OVERWRITE_LOCAL_SETTINGS, OVERWRITE_SETTINGS,
};

pub const PROFILE: &str = "@@BSI_PROFILE@@"; // "cliente" | "tecnico"
pub const APP_NAME: &str = "@@BSI_APP_NAME@@";
pub const SERVER_HOST: &str = "@@BSI_HOST@@";
pub const SERVER_PUBKEY: &str = "@@BSI_PUBKEY@@";

fn put(map: &std::sync::RwLock<std::collections::HashMap<String, String>>, kv: &[(&str, &str)]) {
    let mut m = map.write().unwrap();
    for (k, v) in kv {
        m.insert((*k).to_owned(), (*v).to_owned());
    }
}

pub fn is_tecnico() -> bool {
    PROFILE == "tecnico"
}

/// Aplica o perfil. Chamado no lugar de `load_custom_client()`, antes de
/// qualquer leitura de configuração (o nome do app define as pastas de config).
pub fn apply() {
    *config::APP_NAME.write().unwrap() = APP_NAME.to_owned();

    // Servidor próprio, travado: o usuário não consegue apontar para outro
    // servidor (nem para os públicos do RustDesk).
    put(
        &OVERWRITE_SETTINGS,
        &[
            ("custom-rendezvous-server", SERVER_HOST),
            ("relay-server", SERVER_HOST),
            ("key", SERVER_PUBKEY),
            ("api-server", ""),
            // Sem WebSocket/servidores públicos alternativos
            ("allow-websocket", "N"),
            // A janela de sessão (aceitar/recusar/encerrar) nunca é ocultada:
            // o cliente sempre vê quando há acesso remoto ativo.
            ("allow-hide-cm", "N"),
        ],
    );
    // Sem API (o RustDesk Server OSS não tem): nenhum heartbeat/registro de
    // dispositivo é enviado a nenhum servidor HTTP.
    put(&BUILTIN_SETTINGS, &[("register-device", "N")]);

    // Português do Brasil por padrão (o usuário ainda pode trocar, no Técnico).
    // (A verificação de atualização no rustdesk.com já é desativada pelo
    // próprio RustDesk para clientes com nome personalizado.)
    put(&DEFAULT_LOCAL_SETTINGS, &[("lang", "pt-br")]);

    if is_tecnico() {
        put(
            &HARD_SETTINGS,
            &[
                ("conn-type", "outgoing"),
                // Conta/catálogo exigem o servidor Pro (API). Favoritos,
                // recentes e apelidos locais continuam disponíveis.
                ("disable-account", "Y"),
                ("disable-ab", "Y"),
            ],
        );
        put(&OVERWRITE_LOCAL_SETTINGS, &[("disable-group-panel", "Y")]);
        put(
            &DEFAULT_DISPLAY_SETTINGS,
            &[("view_style", "adaptive"), ("image_quality", "balanced")],
        );
    } else {
        put(
            &HARD_SETTINGS,
            &[
                ("conn-type", "incoming"),
                // Interface mínima para usuários leigos
                ("disable-settings", "Y"),
                ("disable-account", "Y"),
                ("disable-ab", "Y"),
            ],
        );
        // O instalador (como administrador) ainda pode definir a senha
        // permanente do acesso não supervisionado via `--password`/`--option`.
        // O RustDesk só aceita esses comandos com o app instalado e elevado.
        put(
            &BUILTIN_SETTINGS,
            &[("allow-command-line-settings-when-settings-disabled", "Y")],
        );
        put(
            &DEFAULT_SETTINGS,
            &[
                // Técnico pode entrar com a senha temporária OU o cliente
                // clica em "Aceitar" na janela de solicitação.
                ("approve-mode", ""),
                // Temporária sempre; a permanente só existe se for definida
                // na instalação com acesso não supervisionado autorizado.
                ("verification-method", "use-both-passwords"),
                ("temporary-password-length", "6"),
                ("allow-numeric-one-time-password", "Y"),
            ],
        );
    }
}
