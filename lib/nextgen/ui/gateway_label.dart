// Saved gateway names (#547): the rename prompt, the duplicate check and the
// default name for a new gateway whose host is already in use.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/connection_manager.dart';
import '../../core/services/hermes_sign_in.dart';
import '../nextgen_l10n.dart';
import '../theme/nextgen_theme.dart';
import 'nextgen_scope.dart';
import 'widgets.dart';

/// [connection]'s current saved name: a rename since a gateway opened is in
/// the scope's saved list, not in the gateway's own snapshot.
String ngSavedGatewayLabel(BuildContext context, SavedConnection connection) {
  final scope = NgScope.maybeOf(context);
  return scope?.connections
          .where((c) => c.id == connection.id)
          .firstOrNull
          ?.label ??
      connection.label;
}

/// Whether another saved gateway (not [exceptId]) is already called [label].
bool ngGatewayLabelTaken(
  String label,
  Iterable<SavedConnection> connections, {
  String? exceptId,
}) {
  final wanted = label.trim().toLowerCase();
  if (wanted.isEmpty) return false;
  return connections.any(
    (c) => c.id != exceptId && c.label.trim().toLowerCase() == wanted,
  );
}

/// The name a new gateway at [url] starts with.
///
/// A gateway already saved for the same address keeps its own name (signing
/// in updates it in place). Otherwise the host, unless another saved gateway
/// already uses that host or that name: then the host with its path, or with
/// its port, so the two can be told apart.
String ngSuggestGatewayLabel(
  GatewayUrl url,
  Iterable<SavedConnection> connections, {
  String? fallback,
}) {
  for (final c in connections) {
    final saved = GatewayUrl.tryParse(c.desktopGatewayUrl ?? c.baseUrl);
    if (c.singleLogin && saved?.canonical == url.canonical) return c.label;
  }
  final base = (fallback?.trim().isNotEmpty ?? false)
      ? fallback!.trim()
      : url.host;
  final hostTaken = connections.any(
    (c) => c.host.toLowerCase() == url.host.toLowerCase(),
  );
  if (!hostTaken && !ngGatewayLabelTaken(base, connections)) return base;
  final distinct = url.pathPrefix.isNotEmpty
      ? '${url.host}${url.pathPrefix}'
      : '${url.host}:${url.port}';
  return _clip(distinct);
}

/// [label] trimmed and cut to [ConnectionManager.maxLabelLength] characters.
String ngCleanGatewayLabel(String label) => _clip(label.trim());

String _clip(String label) {
  final chars = label.characters;
  return chars.length <= ConnectionManager.maxLabelLength
      ? label
      : chars.take(ConnectionManager.maxLabelLength).toString();
}

/// Opens the one-field rename prompt for [connection] and saves the result
/// through [NgScope.renameConnection]. Returns whether a new name was saved.
Future<bool> ngRenameGateway(
  BuildContext context,
  SavedConnection connection,
) async {
  final scope = NgScope.of(context);
  final rename = scope.renameConnection;
  if (rename == null) return false;
  final next = await showDialog<String>(
    context: context,
    useRootNavigator: false,
    builder: (_) => NgGatewayRenameDialog(
      connection: connection,
      connections: scope.connections,
    ),
  );
  if (next == null || next == connection.label) return false;
  final ok = await rename(connection, next);
  if (!ok && context.mounted) {
    ngToast(context, ngL.ng_shell_gateway_rename_failed);
  }
  return ok;
}

/// Trailing controls of a Settings > Connections saved-gateway row: the
/// "In use" pill or the switch chevron, as before, plus a Rename button.
class NgGatewayRowTrailing extends StatelessWidget {
  const NgGatewayRowTrailing({
    super.key,
    required this.connection,
    required this.inUse,
  });

  final SavedConnection connection;
  final bool inUse;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final canRename = NgScope.maybeOf(context)?.renameConnection != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (inUse)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 96),
            child: NgPill(ngL.ng_in_use, tone: NgTone.accent),
          ),
        if (canRename)
          IconButton(
            key: ValueKey('ng-gateway-rename-${connection.id}'),
            tooltip: ngL.ng_shell_gateway_rename,
            icon: const Icon(Icons.edit_outlined),
            iconSize: 18,
            color: c.text3,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => ngRenameGateway(context, connection),
          ),
        if (!inUse) Icon(Icons.chevron_right, size: 18, color: c.text3),
      ],
    );
  }
}

/// The rename prompt. Owns its controller (see `_PromptTextDialog`).
class NgGatewayRenameDialog extends StatefulWidget {
  const NgGatewayRenameDialog({
    super.key,
    required this.connection,
    required this.connections,
  });

  final SavedConnection connection;
  final List<SavedConnection> connections;

  @override
  State<NgGatewayRenameDialog> createState() => _NgGatewayRenameDialogState();
}

class _NgGatewayRenameDialogState extends State<NgGatewayRenameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.connection.label)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.connection.label.length,
        );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _controller.dispose();
    super.dispose();
  }

  String get _value => _controller.text.trim();

  void _submit() {
    if (_value.isEmpty) return;
    Navigator.pop(context, _value);
  }

  @override
  Widget build(BuildContext context) {
    final empty = _value.isEmpty;
    final taken = ngGatewayLabelTaken(
      _value,
      widget.connections,
      exceptId: widget.connection.id,
    );
    return AlertDialog(
      title: Text(ngL.ng_shell_gateway_rename_title),
      content: TextField(
        key: const ValueKey('ng-gateway-rename-field'),
        controller: _controller,
        autofocus: true,
        maxLength: ConnectionManager.maxLabelLength,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: ngL.ng_shell_gateway_label,
          errorText: empty ? ngL.ng_shell_gateway_label_required : null,
          helperText: taken ? ngL.ng_shell_gateway_label_duplicate : null,
          helperMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ngL.ng_cancel),
        ),
        FilledButton(
          key: const ValueKey('ng-gateway-rename-save'),
          onPressed: empty ? null : _submit,
          child: Text(ngL.ng_save),
        ),
      ],
    );
  }
}
