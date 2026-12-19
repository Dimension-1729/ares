// Model and thinking-level picker (Kyllene's model sheet): thinking levels,
// search, starred and recent models, then every configured provider.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/screens/model_picker_settings_screen.dart';
import '../../core/services/model_admin.dart';
import '../../core/services/model_picker_visibility.dart';
import '../../core/presentation/space_fill.dart';
import '../data/chat_controller.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import '../data/model_capabilities.dart';
import 'cloud_providers_page.dart';
import 'models_page.dart';
import 'nextgen_scope.dart';
import 'provider_logos.dart';
import 'widgets.dart';
import '../nextgen_l10n.dart';

part 'model_wheel_sheet.dart';

/// Reasoning levels, weakest first, as `config.set reasoning` takes them.
List<(String, String)> get ngEfforts => [
  ('none', ngL.ng_off),
  ('minimal', ngL.ng_minimal),
  ('low', ngL.ng_low),
  ('medium', ngL.ng_medium),
  ('high', ngL.ng_high),
  ('xhigh', ngL.ng_extra_high),
  ('max', ngL.ng_max),
  ('ultra', ngL.ng_ultra),
];

String ngEffortLabel(String? wire) =>
    ngEfforts.where((e) => e.$1 == wire).firstOrNull?.$2 ?? ngL.ng_default;

/// `Ultra→Max` when the gateway stamps a different wire effort, otherwise the
/// picked level. Nothing is inferred when the wire value is still unknown.
String ngRouteEffortLabel(String? effort, String? wire) {
  final clamp = reasoningEffortClamp(effort, wire);
  if (clamp == null) return ngEffortLabel(effort);
  final picked = ngEfforts.where((e) => e.$1 == clamp.picked).firstOrNull?.$2;
  final sent = ngEfforts.where((e) => e.$1 == clamp.wire).firstOrNull?.$2;
  return '${picked ?? clamp.picked}→${sent ?? clamp.wire}';
}

class NgModelChoice {
  final String provider;
  final String providerName;
  final String model;
  const NgModelChoice(this.provider, this.providerName, this.model);
  String get key => '$provider/$model';
}

class NgProviderModels {
  final String slug;
  final String name;
  final List<String> models;
  const NgProviderModels(this.slug, this.name, this.models);
}

List<NgProviderModels> parseModelOptions(Map<String, dynamic> data) {
  final out = <NgProviderModels>[];
  final seen = <String>{};
  for (final row in (data['providers'] as List? ?? const [])) {
    if (row is! Map) continue;
    final slug = row['slug']?.toString() ?? row['id']?.toString();
    if (slug == null || slug.isEmpty || !seen.add(slug)) continue;
    final unavailable = {
      for (final m in (row['unavailable_models'] as List? ?? const [])) '$m',
    };
    final models = <String>[];
    for (final m in (row['models'] as List? ?? const [])) {
      final id = m is Map ? (m['id'] ?? m['name'])?.toString() : m?.toString();
      if (id == null || id.isEmpty || unavailable.contains(id)) continue;
      if (!models.contains(id)) models.add(id);
    }
    if (models.isEmpty) continue;
    final name = row['name']?.toString();
    out.add(
      NgProviderModels(
        slug,
        name == null || name.isEmpty ? slug : name,
        models,
      ),
    );
  }
  return out;
}

typedef NgModelPickerData = ({
  List<NgProviderModels> providers,
  Set<String> configuredSlugs,
  ModelPickerVisibility visibility,
});

Future<NgModelPickerData> _loadNgModelPickerData(BuildContext context) async {
  final scope = NgScope.of(context);
  final visibility = ModelPickerVisibilityStore.read(
    scope.prefs,
    ModelPickerVisibilityStore.identityOf(scope.connection),
  );
  final inventory = await loadModelPickerInventory(
    ModelPickerSource.dashboard(scope.gateway.dashboard),
    visibility: visibility,
  );
  return (
    providers: parseModelOptions(inventory.options),
    configuredSlugs: inventory.automaticallyConfiguredSlugs,
    visibility: visibility,
  );
}

({List<NgProviderModels> providers, bool hiddenByUser}) _visibleNgProviders(
  List<NgProviderModels> providers,
  Set<String> configuredSlugs,
  ModelPickerVisibility visibility,
  String? pinnedProvider,
  String? pinnedModel,
) {
  final result = filterModelPickerChoices(
    [
      for (final p in providers)
        for (final m in p.models) (provider: p.slug, model: m),
    ],
    automaticallyConfigured: configuredSlugs,
    visibility: visibility,
    pinned: pinnedProvider == null || pinnedModel == null
        ? null
        : (provider: pinnedProvider, model: pinnedModel),
  );
  final byProvider = <String, List<String>>{};
  for (final pair in result.visible) {
    byProvider.putIfAbsent(pair.provider, () => []).add(pair.model);
  }
  return (
    providers: [
      for (final p in providers)
        if (byProvider[p.slug] case final models?)
          NgProviderModels(p.slug, p.name, models),
    ],
    hiddenByUser: result.hiddenByUser,
  );
}

/// Shared selection path for the classic list and wheel, including deferred
/// sessions, model-switch confirmation, recents and user-facing failures.
Future<void> _pickNgModelChoice(
  BuildContext context,
  NgChatController chat,
  NgModelChoice choice,
) async {
  final prefs = NgScope.of(context).prefs;
  try {
    var result = await chat.setModel(
      provider: choice.provider,
      model: choice.model,
    );
    if (!context.mounted) return;
    if (result is NgModelSwitchNeedsConfirmation) {
      final confirmMessage = result.message;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(ngL.ng_confirm_model_switch),
          content: Text(confirmMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(ngL.ng_cancel),
            ),
            FilledButton(
              key: const Key('ng-confirm-model-switch'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(ngL.ng_switch),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      result = await chat.setModel(
        provider: choice.provider,
        model: choice.model,
        confirm: true,
      );
      if (!context.mounted) return;
    }
    switch (result) {
      case NgModelSwitchDone():
        await NextGenPreferences.pushRecentModel(prefs, choice.key);
        if (context.mounted) Navigator.pop(context);
      case NgModelSwitchDeferred():
        await NextGenPreferences.pushRecentModel(prefs, choice.key);
        if (context.mounted) {
          ngToast(context, ngL.ng_model_switches_next_turn(choice.model));
          Navigator.pop(context);
        }
      case NgModelSwitchNeedsConfirmation(:final message):
        ngToast(context, message);
      case NgModelSwitchFailed(:final message):
        ngToast(context, message);
    }
  } catch (e) {
    if (context.mounted) ngToast(context, ngL.ng_couldn_t_switch_model(e));
  }
}

/// The providers a typed model ID can be routed to: the ones the picker shows,
/// plus the chosen provider when it is hidden or no longer listed, so a pick
/// on it keeps its route.
List<NgProviderModels> _ngCustomModelProviders(
  List<NgProviderModels> shown,
  List<NgProviderModels> all,
  String? chosenProvider,
) {
  final out = [...shown];
  final chosen = chosenProvider;
  if (chosen != null && !out.any((p) => p.slug == chosen)) {
    final known = all.where((p) => p.slug == chosen).firstOrNull;
    out.add(NgProviderModels(chosen, known?.name ?? chosen, const []));
  }
  return out;
}

/// Asks for a model ID the inventory does not list and the provider to run
/// it on. Null when cancelled or left blank, so nothing changes.
Future<NgModelChoice?> _promptNgCustomModel(
  BuildContext context, {
  required List<NgProviderModels> providers,
  String? initialProvider,
}) {
  if (providers.isEmpty) return Future.value();
  return showDialog<NgModelChoice>(
    context: context,
    builder: (_) => _NgCustomModelDialog(
      providers: providers,
      initialProvider: initialProvider,
    ),
  );
}

class _NgCustomModelDialog extends StatefulWidget {
  const _NgCustomModelDialog({required this.providers, this.initialProvider});

  final List<NgProviderModels> providers;
  final String? initialProvider;

  @override
  State<_NgCustomModelDialog> createState() => _NgCustomModelDialogState();
}

class _NgCustomModelDialogState extends State<_NgCustomModelDialog> {
  final _model = TextEditingController();
  late String _provider =
      widget.providers.any((p) => p.slug == widget.initialProvider)
      ? widget.initialProvider!
      : widget.providers.first.slug;

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  String get _id => _model.text.trim();

  void _submit() {
    if (_id.isEmpty) return;
    final provider = widget.providers.firstWhere((p) => p.slug == _provider);
    Navigator.of(context).pop(NgModelChoice(provider.slug, provider.name, _id));
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    return AlertDialog(
      title: Text(ngL.ng_custom_model),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ngL.ng_custom_model_hint,
              style: NgType.bodySmall.copyWith(color: c.text2),
            ),
            const SizedBox(height: 12),
            if (widget.providers.length > 1)
              DropdownButtonFormField<String>(
                key: const ValueKey('ng-custom-model-provider'),
                initialValue: _provider,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: ngL.ng_custom_model_provider,
                ),
                items: [
                  for (final p in widget.providers)
                    DropdownMenuItem(
                      value: p.slug,
                      child: Text(p.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _provider = v);
                },
              )
            else
              InputDecorator(
                decoration: InputDecoration(
                  labelText: ngL.ng_custom_model_provider,
                ),
                child: Text(widget.providers.first.name),
              ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('ng-custom-model-id'),
              controller: _model,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: ngL.ng_custom_model_id),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('ng-custom-model-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(ngL.ng_cancel),
        ),
        FilledButton(
          key: const ValueKey('ng-custom-model-use'),
          onPressed: _id.isEmpty ? null : _submit,
          child: Text(ngL.ng_custom_model_use),
        ),
      ],
    );
  }
}

/// The sheet is built under the navigator, outside [scope]: hand it on.
Widget _ngSheetScope(NgScope scope, Widget child) => NgScope(
  connManager: scope.connManager,
  gateway: scope.gateway,
  connections: scope.connections,
  switchTo: scope.switchTo,
  switchServerProfile: scope.switchServerProfile,
  testProfileLoader: scope.testProfileLoader,
  addGateway: scope.addGateway,
  signOut: scope.signOut,
  reload: scope.reload,
  signInAgain: scope.signInAgain,
  child: child,
);

class _NgModelPickerHost extends StatefulWidget {
  const _NgModelPickerHost({
    required this.initialWheel,
    this.chat,
    this.pickedProvider,
    this.pickedModel,
  });

  final bool initialWheel;
  final NgChatController? chat;
  final String? pickedProvider;
  final String? pickedModel;

  @override
  State<_NgModelPickerHost> createState() => _NgModelPickerHostState();
}

class _NgModelPickerHostState extends State<_NgModelPickerHost> {
  late bool _wheel = widget.initialWheel;

  void _setWheel(bool value) {
    if (_wheel == value) return;
    setState(() => _wheel = value);
    unawaited(
      NextGenPreferences.setWheelModelPicker(NgScope.of(context).prefs, value),
    );
  }

  @override
  Widget build(BuildContext context) => _wheel
      ? _NgModelWheelSheet(
          chat: widget.chat,
          pickedProvider: widget.pickedProvider,
          pickedModel: widget.pickedModel,
          onUseList: () => _setWheel(false),
        )
      : _ModelSheet(
          chat: widget.chat,
          pickedProvider: widget.pickedProvider,
          pickedModel: widget.pickedModel,
          onUseWheel: () => _setWheel(true),
        );
}

/// navigator's bottom sheet.
Future<void> showNgModelSheet(BuildContext context, NgChatController chat) {
  final scope = NgScope.of(context);
  final wheel =
      scope.prefs.getBool(NextGenPreferences.wheelModelPickerKey) ?? true;
  return showNgSheet<void>(
    context,
    builder: (_) => _ngSheetScope(
      scope,
      _NgModelPickerHost(initialWheel: wheel, chat: chat),
    ),
  );
}

/// The model picker as a plain selector: nothing is switched, the picked
/// provider and model are returned (null when the sheet is dismissed).
/// [provider] and [model] mark what is chosen now. [scope] is for a caller
/// whose [context] is not under an [NgScope] (a pushed form).
Future<NgModelChoice?> showNgModelWheelPicker(
  BuildContext context, {
  NgScope? scope,
  String? provider,
  String? model,
}) {
  final ng = scope ?? NgScope.of(context);
  final wheel =
      ng.prefs.getBool(NextGenPreferences.wheelModelPickerKey) ?? true;
  return showNgSheet<NgModelChoice>(
    context,
    builder: (_) => _ngSheetScope(
      ng,
      _NgModelPickerHost(
        initialWheel: wheel,
        pickedProvider: provider,
        pickedModel: model,
      ),
    ),
  );
}

/// On the device account, describes where a model runs and its actual tools.
/// Unknown capabilities deliberately produce no badge.
Widget? ngModelCapabilityBadge(
  NgModelChoice choice,
  NgModelCapabilities? capabilities,
) {
  final caps = capabilities;
  if (caps == null) return null;
  final cap = caps.forModel(choice.provider, choice.model);
  final key = ValueKey('ng-model-badge-${choice.key}');
  if (cap.onDevice) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: NgPill(
        ngL.ng_model_badge_on_device,
        key: key,
        icon: Icons.phone_android_rounded,
        tone: NgTone.warning,
      ),
    );
  }
  final String text;
  switch (cap.tools) {
    case NgToolAvailability.available:
      text = ngL.ng_model_badge_tools(ngToolsetList(cap.toolsetLabels));
    case NgToolAvailability.none:
      text = ngL.ng_model_badge_no_tools;
    case NgToolAvailability.unknown:
      return null;
  }
  return Align(
    alignment: AlignmentDirectional.centerStart,
    child: NgPill(
      text,
      key: key,
      icon: Icons.build_outlined,
      tone: cap.tools == NgToolAvailability.available
          ? NgTone.accent
          : NgTone.neutral,
    ),
  );
}

class _ModelSheet extends StatefulWidget {
  const _ModelSheet({
    this.chat,
    this.pickedProvider,
    this.pickedModel,
    this.onUseWheel,
  });

  final NgChatController? chat;
  final String? pickedProvider;
  final String? pickedModel;
  final VoidCallback? onUseWheel;

  @override
  State<_ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<_ModelSheet> {
  List<NgProviderModels>? _providers;
  Set<String> _configuredSlugs = const {};
  ModelPickerVisibility _visibility = ModelPickerVisibility.empty;
  String? _error;
  String _query = '';
  String? _providerFilter;
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// Server-reported capabilities, for the device account only.
  NgModelCapabilities? _capabilities;

  Future<void> _load() async {
    try {
      final scope = NgScope.of(context);
      if (scope.connection.isLocalDevice) {
        final caps = _capabilities = NgModelCapabilities.of(
          scope.gateway.dashboard,
        );
        unawaited(
          caps.load().whenComplete(() {
            if (mounted) setState(() {});
          }),
        );
      }
      final data = await _loadNgModelPickerData(context);
      if (mounted) {
        setState(() {
          _providers = data.providers;
          _configuredSlugs = data.configuredSlugs;
          _visibility = data.visibility;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  String? get _chosenProvider =>
      widget.chat?.provider ?? _blankToNull(widget.pickedProvider);

  String? get _chosenModel =>
      widget.chat?.model ?? _blankToNull(widget.pickedModel);

  static String? _blankToNull(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();

  Future<void> _pick(NgModelChoice choice) async {
    if (_switching) return;
    final chat = widget.chat;
    if (chat == null) {
      Navigator.of(context).pop(choice);
      return;
    }
    setState(() => _switching = true);
    try {
      await _pickNgModelChoice(context, chat, choice);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _enterCustomModel(List<NgProviderModels> shown) async {
    if (_switching) return;
    final choice = await _promptNgCustomModel(
      context,
      providers: _ngCustomModelProviders(
        shown,
        _providers ?? const [],
        _chosenProvider,
      ),
      initialProvider: _providerFilter ?? _chosenProvider,
    );
    if (choice == null || !mounted) return;
    await _pick(choice);
  }

  Future<void> _toggleStar(String key) async {
    final prefs = NgScope.of(context).prefs;
    final starred = [...NextGenPreferences.starredModels(prefs)];
    starred.contains(key) ? starred.remove(key) : starred.insert(0, key);
    await NextGenPreferences.setStarredModels(prefs, starred);
    if (mounted) setState(() {});
  }

  /// On the device account: where [m] runs and which tools it gets, from
  /// the server. Nothing is shown for an unconfirmed answer.
  Widget? _badge(NgModelChoice m) => ngModelCapabilityBadge(m, _capabilities);

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final prefs = NgScope.of(context).prefs;
    final chat = widget.chat;
    final providers = _providers;
    // Automatic offers the providers the gateway reports as configured, and
    // the user's Model picker settings adjust that (filterModelPickerChoices,
    // shared with the Classic picker). The provider+model pair the session is
    // pinned to always stays visible, but only that exact pair and only when
    // it really exists in the inventory.
    List<NgProviderModels>? shownProviders;
    var hiddenByUser = false;
    if (providers != null) {
      final result = _visibleNgProviders(
        providers,
        _configuredSlugs,
        _visibility,
        _chosenProvider,
        _chosenModel,
      );
      shownProviders = result.providers;
      hiddenByUser = result.hiddenByUser;
    }
    final visibleProviders = [
      for (final p in shownProviders ?? const <NgProviderModels>[])
        if (_providerFilter == null || p.slug == _providerFilter) p,
    ];
    final all = <String, NgModelChoice>{
      for (final p in visibleProviders)
        for (final m in p.models)
          '${p.slug}/$m': NgModelChoice(p.slug, p.name, m),
    };
    final starred = NextGenPreferences.starredModels(prefs);
    final recent = NextGenPreferences.recentModels(prefs);
    final q = _query.toLowerCase();
    bool matches(NgModelChoice m) =>
        q.isEmpty ||
        m.model.toLowerCase().contains(q) ||
        m.providerName.toLowerCase().contains(q) ||
        m.provider.toLowerCase().contains(q);
    // A typed model the inventory does not list stays visible as the current
    // pick, on the provider it was routed to.
    final chosenProvider = _chosenProvider;
    final chosenModel = _chosenModel;
    NgModelChoice? customCurrent;
    if (shownProviders != null &&
        chosenProvider != null &&
        chosenModel != null &&
        (_providerFilter == null || _providerFilter == chosenProvider) &&
        !(providers ?? const <NgProviderModels>[]).any(
          (p) => p.slug == chosenProvider && p.models.contains(chosenModel),
        )) {
      final known = (providers ?? const <NgProviderModels>[])
          .where((p) => p.slug == chosenProvider)
          .firstOrNull;
      customCurrent = NgModelChoice(
        chosenProvider,
        known?.name ?? chosenProvider,
        chosenModel,
      );
    }
    final customProviders = shownProviders == null
        ? const <NgProviderModels>[]
        : _ngCustomModelProviders(
            shownProviders,
            providers ?? const [],
            chosenProvider,
          );

    Widget modelTile(NgModelChoice m) {
      final current =
          m.model == _chosenModel &&
          (_chosenProvider == null || _chosenProvider == m.provider);
      final isStarred = starred.contains(m.key);
      final providerLabel = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NgProviderLogo(provider: m.provider, model: m.model, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              m.providerName,
              style: NgType.caption.copyWith(color: c.text2),
            ),
          ),
        ],
      );
      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: Icon(
          current ? Icons.check_circle : Icons.circle_outlined,
          size: 20,
          color: current ? c.accent : c.text3,
        ),
        title: Text(m.model, style: NgType.label.copyWith(color: c.text)),
        subtitle: switch (_badge(m)) {
          final badge? => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [providerLabel, const SizedBox(height: 4), badge],
          ),
          null => providerLabel,
        },
        trailing: IconButton(
          tooltip: isStarred
              ? ngL.ng_shell_unstar_model
              : ngL.ng_shell_star_model,
          icon: Icon(
            isStarred ? Icons.star : Icons.star_border,
            color: isStarred ? c.warning : c.text3,
            size: 20,
          ),
          onPressed: () => _toggleStar(m.key),
        ),
        onTap: _switching ? null : () => _pick(m),
      );
    }

    return NgSheetInset(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(
                    ngL.ng_model,
                    style: NgType.title.copyWith(color: c.text),
                  ),
                  if (widget.onUseWheel != null)
                    OutlinedButton.icon(
                      key: const ValueKey('ng-model-wheel-mode'),
                      onPressed: widget.onUseWheel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.text,
                        backgroundColor: c.surface3,
                        side: BorderSide(color: c.strokeStrong),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: const StadiumBorder(),
                      ),
                      icon: Icon(
                        Icons.donut_large_outlined,
                        size: 16,
                        color: c.text,
                      ),
                      label: Text(
                        ngL.ng_wheel_picker_view,
                        style: NgType.label.copyWith(color: c.text),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: NgRow(
                key: const ValueKey('ng-model-sheet-management'),
                icon: Icons.tune,
                title: ngL.ng_model_management,
                subtitle: ngL.ng_default_fallback_and_auxiliary_models,
                onTap: () {
                  final scope = NgScope.of(context);
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => NgModelsPage(
                        connection: scope.connection,
                        client: scope.gateway.dashboard,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (NgScope.of(context).connection.isLocalDevice)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: NgRow(
                  key: const ValueKey('ng-model-sheet-cloud-providers'),
                  icon: Icons.cloud_outlined,
                  title: ngL.ng_cloud_providers,
                  subtitle: ngL.ng_cloud_providers_subtitle,
                  onTap: () {
                    if (!mounted) return;
                    final scope = NgScope.of(context);
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => NgCloudProvidersPage(
                          connection: scope.connection,
                          client: scope.gateway.dashboard,
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (chat != null) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: NgSectionLabel(ngL.ng_thinking_2),
              ),
              SizedBox(
                height: math.max(
                  40.0,
                  40.0 * MediaQuery.textScalerOf(context).scale(1.0),
                ),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: [
                    for (final (wire, label) in ngEfforts.skip(2))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: chat.reasoningEffort == wire,
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                          onSelected: (_) async {
                            await chat.setReasoning(wire);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
              child: TextField(
                key: const ValueKey('ng-model-search'),
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: c.input,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: ngL.ng_search_models,
                  suffixIcon: customProviders.isEmpty
                      ? null
                      : IconButton(
                          key: const ValueKey('ng-model-custom'),
                          tooltip: ngL.ng_custom_model,
                          onPressed: _switching
                              ? null
                              : () => _enterCustomModel(
                                  shownProviders ?? const [],
                                ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(NgRadii.full),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (shownProviders != null && shownProviders.length > 1)
              SizedBox(
                height: math.max(
                  44.0,
                  44.0 * MediaQuery.textScalerOf(context).scale(1.0),
                ),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: const ValueKey('ng-model-provider-all'),
                        label: Text(ngL.ng_all),
                        selected: _providerFilter == null,
                        showCheckmark: false,
                        shape: const StadiumBorder(),
                        onSelected: (_) =>
                            setState(() => _providerFilter = null),
                      ),
                    ),
                    for (final p in shownProviders)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey('ng-model-provider-${p.slug}'),
                          label: Text(p.name),
                          selected: _providerFilter == p.slug,
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                          onSelected: (_) => setState(() {
                            _providerFilter = _providerFilter == p.slug
                                ? null
                                : p.slug;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            if (customCurrent != null && matches(customCurrent)) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: NgSectionLabel(ngL.ng_custom_model),
              ),
              KeyedSubtree(
                key: const ValueKey('ng-model-custom-current'),
                child: modelTile(customCurrent),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  ngL.ng_couldn_t_load_models(_error ?? ''),
                  style: NgType.bodySmall.copyWith(color: c.danger),
                ),
              )
            else if (shownProviders == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (shownProviders.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  hiddenByUser
                      ? ngL.model_picker_all_hidden
                      : ngL.ng_no_providers_are_set_up_on,
                  style: NgType.bodySmall.copyWith(color: c.text3),
                ),
              )
            else ...[
              if (q.isEmpty) ...[
                if (starred.any(all.containsKey)) ...[
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: NgSectionLabel(ngL.ng_starred),
                  ),
                  for (final k in starred)
                    if (all[k] != null) modelTile(all[k]!),
                ],
                if (recent.any(
                  (k) => all.containsKey(k) && !starred.contains(k),
                )) ...[
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: NgSectionLabel(ngL.ng_recent),
                  ),
                  for (final k in recent)
                    if (all[k] != null && !starred.contains(k))
                      modelTile(all[k]!),
                ],
              ],
              if (!all.values.any(matches))
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    ngL.ng_no_models_match,
                    style: NgType.bodySmall.copyWith(color: c.text3),
                  ),
                ),
              for (final p in visibleProviders)
                if (p.models.any(
                  (m) => matches(NgModelChoice(p.slug, p.name, m)),
                )) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: NgSectionLabel(p.name),
                  ),
                  for (final m in p.models)
                    if (matches(NgModelChoice(p.slug, p.name, m)))
                      modelTile(NgModelChoice(p.slug, p.name, m)),
                ],
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }
}
