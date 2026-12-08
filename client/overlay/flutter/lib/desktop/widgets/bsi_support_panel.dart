// BSI Remote — painel de atendimento do aplicativo do Cliente.
// Copyright (C) 2026 BSI Tecnologia. Licença: AGPL-3.0 (mesma do RustDesk).
//
// Mostrado apenas no modo "somente receber" (conn-type=incoming). Adiciona,
// abaixo do ID e da senha temporária do RustDesk:
//   - instrução em linguagem simples;
//   - botões "Copiar ID", "Copiar senha" e "Enviar pelo WhatsApp".
// Aceitar/recusar e encerrar sessão continuam na janela de conexão (CM)
// original do RustDesk, que abre automaticamente a cada solicitação.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:url_launcher/url_launcher.dart';

// Substituídos por client/apply_branding.py no build.
// Vazio = o cliente escolhe o contato no WhatsApp.
const String kBsiWhatsappNumber = '@@BSI_WHATSAPP@@';

const Color _kBsiBlue = Color(0xFF2563EB);
const Color _kBsiWhatsapp = Color(0xFF128C4B);

class BsiSupportPanel extends StatelessWidget {
  const BsiSupportPanel({Key? key}) : super(key: key);

  String _id() => gFFI.serverModel.serverId.text.replaceAll(' ', '').trim();

  /// Senha temporária visível na tela; vazia quando o modo de aprovação
  /// é "somente clique" ou a senha está oculta.
  String _password() {
    final p = gFFI.serverModel.serverPasswd.text.trim();
    if (p.isEmpty || p == '-' || p.contains('*')) return '';
    return p;
  }

  /// Agrupa o ID de 3 em 3 dígitos para leitura ao telefone: 852 741 963.
  String _formatId(String id) {
    if (!RegExp(r'^\d+$').hasMatch(id)) return id;
    final b = StringBuffer();
    for (var i = 0; i < id.length; i++) {
      if (i > 0 && (id.length - i) % 3 == 0) b.write(' ');
      b.write(id[i]);
    }
    return b.toString();
  }

  void _copy(String value, String what) {
    if (value.isEmpty) {
      showToast('$what indisponível');
      return;
    }
    Clipboard.setData(ClipboardData(text: value));
    showToast('$what copiado');
  }

  Future<void> _shareWhatsapp() async {
    final id = _id();
    if (id.isEmpty) {
      showToast('Aguarde: conectando ao servidor...');
      return;
    }
    final pw = _password();
    final msg = StringBuffer()
      ..writeln('*BSI Remote — Suporte Técnico*')
      ..writeln('Meu ID: ${_formatId(id)}');
    if (pw.isNotEmpty) msg.writeln('Senha temporária: $pw');
    final number = kBsiWhatsappNumber.replaceAll(RegExp(r'\D'), '');
    final uri = Uri.parse(
        'https://wa.me/$number?text=${Uri.encodeComponent(msg.toString().trim())}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      showToast('Não foi possível abrir o WhatsApp');
    }
  }

  Widget _button(BuildContext context,
      {required IconData icon,
      required String label,
      required VoidCallback onPressed,
      Color color = _kBsiBlue,
      bool filled = false}) {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 6),
        Flexible(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600))),
      ],
    );
    return SizedBox(
      height: 36,
      child: filled
          ? ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: shape,
                  padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: child)
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                  foregroundColor: color,
                  side: BorderSide(color: color.withOpacity(0.5)),
                  shape: shape,
                  padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted =
        Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.75);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Informe o ID e a senha ao técnico da BSI Tecnologia responsável pelo atendimento.',
            style: TextStyle(fontSize: 12, color: muted, height: 1.35),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: _button(context,
                    icon: Icons.copy_rounded,
                    label: 'Copiar ID',
                    onPressed: () => _copy(_id(), 'ID'))),
            const SizedBox(width: 8),
            Expanded(
                child: _button(context,
                    icon: Icons.key_rounded,
                    label: 'Copiar senha',
                    onPressed: () => _copy(_password(), 'Senha'))),
          ]),
          const SizedBox(height: 8),
          _button(context,
              icon: Icons.chat_rounded,
              label: 'Enviar pelo WhatsApp',
              color: _kBsiWhatsapp,
              filled: true,
              onPressed: _shareWhatsapp),
          const SizedBox(height: 8),
          Text(
            'Uma janela pedirá sua autorização antes de qualquer acesso. '
            'Você pode encerrar a sessão a qualquer momento.',
            style: TextStyle(fontSize: 11, color: muted, height: 1.35),
          ),
        ],
      ),
    );
  }
}
