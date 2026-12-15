import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

typedef SshLogin = ({
  String host,
  int port,
  String user,
  String pin,
  String password,
});

/// Credentials entered here are never saved or borrowed from a gateway.
class SshTerminalDialog extends StatefulWidget {
  const SshTerminalDialog({
    super.key,
    this.title,
    this.body,
    this.initialHost,
    this.initialPort,
    this.initialUser,
    this.initialPin,
    this.hostHelperText,
    this.fingerprintOptional = false,
  });
  final String? title;
  final String? body;
  final String? initialHost;
  final int? initialPort;
  final String? initialUser;
  final String? initialPin;
  final String? hostHelperText;

  /// The caller can find and confirm the host key itself, so the fingerprint
  /// field is labelled optional and explained.
  final bool fingerprintOptional;
  @override
  State<SshTerminalDialog> createState() => _SshState();
}

class _SshState extends State<SshTerminalDialog> {
  late final List<TextEditingController> values = [
    TextEditingController(text: widget.initialHost ?? ''),
    TextEditingController(text: '${widget.initialPort ?? 22}'),
    TextEditingController(text: widget.initialUser ?? ''),
    TextEditingController(text: widget.initialPin ?? ''),
    // Password is NEVER prefilled or cached.
    TextEditingController(),
  ];
  @override
  void dispose() {
    for (final c in values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.title ?? context.sharedL10n.rel_ops_term_ssh_dialog_title,
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.body ?? context.sharedL10n.rel_ops_term_ssh_dialog_body),
          for (final (i, label) in [
            context.sharedL10n.rel_ops_term_ssh_host,
            context.sharedL10n.rel_ops_term_ssh_port,
            context.sharedL10n.rel_ops_term_ssh_user,
            widget.fingerprintOptional
                ? context.sharedL10n.rel_ops_term_ssh_fingerprint_optional
                : context.sharedL10n.rel_ops_term_ssh_fingerprint,
            context.sharedL10n.rel_ops_term_ssh_password,
          ].indexed)
            TextField(
              controller: values[i],
              obscureText: i == 4,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: i == 1 ? TextInputType.number : TextInputType.text,
              decoration: InputDecoration(
                labelText: label,
                helperText: i == 0
                    ? widget.hostHelperText
                    : i == 3 && widget.fingerprintOptional
                    ? context
                          .sharedL10n
                          .rel_ops_term_ssh_fingerprint_auto_helper
                    : null,
                helperMaxLines: 3,
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.sharedL10n.rel_ops_term_cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (
          host: values[0].text,
          port: int.tryParse(values[1].text) ?? 0,
          user: values[2].text,
          pin: values[3].text,
          password: values[4].text,
        )),
        child: Text(context.sharedL10n.rel_ops_term_connect),
      ),
    ],
  );
}
