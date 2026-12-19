part of 'model_sheet.dart';

enum _WheelMode { providers, models, search }

/// A compact two-level picker. The same inertial rainbow presents providers,
/// then the selected provider's models; model IDs and selection stay canonical.
class _NgModelWheelSheet extends StatefulWidget {
  const _NgModelWheelSheet({
    required this.chat,
    this.pickedProvider,
    this.pickedModel,
    this.onUseList,
  });

  /// The chat whose model the wheel switches. Null makes it a plain picker:
  /// a pick pops the sheet with the choice and nothing is switched.
  final NgChatController? chat;

  /// What a plain picker shows as chosen now.
  final String? pickedProvider;
  final String? pickedModel;

  /// Switch directly from the wheel to the classic searchable list.
  final VoidCallback? onUseList;

  @override
  State<_NgModelWheelSheet> createState() => _NgModelWheelSheetState();
}

class _NgModelWheelSheetState extends State<_NgModelWheelSheet>
    with SingleTickerProviderStateMixin {
  static const _providerStep = 34 * math.pi / 180;
  static const _modelStep = 46 * math.pi / 180;
  // Five model wedges share the fan the three wide ones used to fill.
  static const _modelStepFive = 36 * math.pi / 180;
  double get _step => _mode == _WheelMode.providers
      ? _providerStep
      : (_count >= 5 ? _modelStepFive : _modelStep);

  /// Wedges visible either side of the focused one before the slot.
  double get _half => _wheelVisibleHalf(_count);
  // Deep enough for each wedge to carry both its logo and readable label.
  double get _innerRatio => switch (_mode) {
    _WheelMode.providers => 0.52,
    _WheelMode.models => 0.54,
    _WheelMode.search => 0.52,
  };
  static const _stageHeight = 250.0;

  late final Ticker _ticker;
  List<NgProviderModels> _providers = const [];
  bool _loading = true;
  bool _hiddenByUser = false;
  Object? _error;
  _WheelMode _mode = _WheelMode.providers;
  int _provider = 0;
  double _position = 0;
  double _velocity = 0;
  double? _target;
  VoidCallback? _afterTarget;
  Duration? _lastTick;
  bool _dragging = false;
  bool _switching = false;
  Size _stageSize = Size.zero;
  NgModelCapabilities? _capabilities;
  final _search = TextEditingController();
  List<NgModelChoice> _results = const [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _search.dispose();
    super.dispose();
  }

  String? get _chosenProvider => switch (widget.chat) {
    final chat? => chat.provider,
    null => _blankToNull(widget.pickedProvider),
  };

  String? get _chosenModel => switch (widget.chat) {
    final chat? => chat.model,
    null => _blankToNull(widget.pickedModel),
  };

  static String? _blankToNull(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();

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
      if (!mounted) return;
      final filtered = _visibleNgProviders(
        data.providers,
        data.configuredSlugs,
        data.visibility,
        _chosenProvider,
        _chosenModel,
      );
      final current = filtered.providers.indexWhere(
        (p) => p.slug == _chosenProvider,
      );
      setState(() {
        _providers = filtered.providers;
        _hiddenByUser = filtered.hiddenByUser;
        _loading = false;
        if (current >= 0) {
          _provider = current;
          _position = current.toDouble();
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  int get _count => switch (_mode) {
    _WheelMode.providers => _providers.length,
    _WheelMode.models => _providers[_provider].models.length,
    _WheelMode.search => _results.length,
  };

  /// Two items cannot circle without the same wedge showing on both sides,
  /// so a pair sits side by side and the wheel stops at each end.
  bool get _wraps => _count != 2;

  int get _focus {
    if (_count == 0) return 0;
    return _wraps
        ? _position.round() % _count
        : _position.round().clamp(0, _count - 1);
  }

  /// Where the fan is centred. A pair stays put, centred between its two
  /// wedges, and only the focus moves.
  double get _view => _wraps ? _position : (_count - 1) / 2;

  /// Keeps a wheel that does not circle between its first and last item.
  void _settleWithinEnds() {
    if (_wraps || _count == 0) return;
    final clamped = _position.clamp(0.0, _count - 1.0);
    if (clamped != _position) {
      _position = clamped;
      _velocity = 0;
    }
  }

  NgProviderModels get _currentProvider => _providers[_provider];

  /// What the wedges offer once the wheel is past the provider level.
  List<NgModelChoice> get _choices => switch (_mode) {
    _WheelMode.providers => const [],
    _WheelMode.models => [
      for (final model in _currentProvider.models)
        NgModelChoice(_currentProvider.slug, _currentProvider.name, model),
    ],
    _WheelMode.search => _results,
  };

  /// Every model whose ID or provider contains all of the query's words.
  List<NgModelChoice> _matches(String query) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return [
      for (final provider in _providers)
        for (final model in provider.models)
          if (words.every(
            (word) =>
                model.toLowerCase().contains(word) ||
                provider.name.toLowerCase().contains(word) ||
                provider.slug.toLowerCase().contains(word),
          ))
            NgModelChoice(provider.slug, provider.name, model),
    ];
  }

  void _showResults(String query) {
    _ticker.stop();
    final results = _matches(query);
    // An empty query lists everything, opened at the chat's own model.
    final current = query.trim().isNotEmpty
        ? -1
        : results.indexWhere(
            (r) => r.provider == _chosenProvider && r.model == _chosenModel,
          );
    setState(() {
      _mode = _WheelMode.search;
      _results = results;
      _position = current < 0 ? 0 : current.toDouble();
      _target = null;
      _afterTarget = null;
      _velocity = 0;
    });
  }

  void _openSearch() {
    _search.clear();
    _showResults('');
  }

  void _startTicker() {
    _lastTick = null;
    if (!_ticker.isActive) _ticker.start();
  }

  double _wrappedDelta(int index) {
    var delta = index - _position;
    if (!_wraps) return delta;
    while (delta > _count / 2) {
      delta -= _count;
    }
    while (delta < -_count / 2) {
      delta += _count;
    }
    return delta;
  }

  void _animateTo(int index, {VoidCallback? after}) {
    if (_count == 0) return;
    _velocity = 0;
    _target = _position + _wrappedDelta(index);
    _afterTarget = after;
    _startTicker();
  }

  void _tapItem(int index) {
    if (_switching || _count == 0) return;
    if (_mode == _WheelMode.providers) {
      _provider = index;
      _animateTo(
        index,
        after: () {
          if (!mounted) return;
          final provider = _providers[_provider];
          final current = provider.models.indexOf(_chosenModel ?? '');
          setState(() {
            _mode = _WheelMode.models;
            _position = current < 0 ? 0 : current.toDouble();
            _target = null;
            _velocity = 0;
          });
        },
      );
      return;
    }
    final choice = _choices[index];
    _animateTo(index, after: () => _pick(choice));
  }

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

  /// A model ID the inventory does not list, routed like a wheel pick. The
  /// provider in view is offered first.
  Future<void> _enterCustomModel() async {
    if (_switching || _providers.isEmpty) return;
    // A deferred wedge pick must not fire underneath this dialog and pop it
    // as though it were the selector sheet.
    _ticker.stop();
    _target = null;
    _afterTarget = null;
    _velocity = 0;
    FocusManager.instance.primaryFocus?.unfocus();
    final inView = _mode == _WheelMode.providers
        ? _providers[_focus].slug
        : _mode == _WheelMode.models
        ? _currentProvider.slug
        : null;
    final choice = await _promptNgCustomModel(
      context,
      providers: _ngCustomModelProviders(
        _providers,
        _providers,
        _chosenProvider,
      ),
      initialProvider: inView ?? _chosenProvider,
    );
    if (choice == null || !mounted) return;
    await _pick(choice);
  }

  void _backSwipe() {
    if (_mode != _WheelMode.providers) {
      _ticker.stop();
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _mode = _WheelMode.providers;
        _position = _provider.toDouble();
        _target = null;
        _velocity = 0;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  /// Steps cleanly one wedge left or right without overshoot.
  void _stepBy(int delta) {
    if (_switching || _count <= 1) return;
    _ticker.stop();
    FocusManager.instance.primaryFocus?.unfocus();
    final base = (_target ?? _position).round();
    final next = _wraps ? base + delta : (base + delta).clamp(0, _count - 1);
    if (!_wraps && next == base) return;
    setState(() {
      if (_mode == _WheelMode.providers) {
        _provider = next % _providers.length;
      }
      _velocity = 0;
      _afterTarget = null;
      _target = next.toDouble();
    });
    _startTicker();
  }

  /// Turn the wheel back to the model this chat is using.
  void _showCurrent() {
    final provider = _providers.indexWhere((p) => p.slug == _chosenProvider);
    if (provider < 0 || _switching) return;
    final model = _providers[provider].models.indexOf(_chosenModel ?? '');
    _ticker.stop();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _provider = provider;
      _mode = _WheelMode.models;
      _position = model < 0 ? 0 : model.toDouble();
      _target = null;
      _afterTarget = null;
      _velocity = 0;
    });
  }

  void _tick(Duration elapsed) {
    if (!mounted || _dragging || _count == 0) return;
    final dt = math.min(
      0.04,
      (elapsed - (_lastTick ?? elapsed)).inMicroseconds / 1e6,
    );
    _lastTick = elapsed;
    if (_target case final target?) {
      _position += (target - _position) * math.min(1, dt * 15);
      if ((target - _position).abs() < 0.001) {
        _position = target;
        _target = null;
        final after = _afterTarget;
        _afterTarget = null;
        if (after != null) {
          after();
        } else if (_ticker.isActive) {
          _ticker.stop();
        }
      }
    } else {
      _position += _velocity * dt;
      _velocity *= math.pow(0.035, dt);
      _settleWithinEnds();
      if (_velocity.abs() < 0.7) {
        _target = _position.round().toDouble();
      }
    }
    if (mounted) setState(() {});
  }

  void _tapAt(Offset point) {
    if (_count == 0 || _stageSize.isEmpty) return;
    final cx = _stageSize.width / 2;
    final outer = math.min(150.0, _stageSize.width * 0.39);
    final inner = outer * _innerRatio;
    final dx = point.dx - cx;
    final dy = point.dy - 180;
    final radius = math.sqrt(dx * dx + dy * dy);
    if (radius < inner || radius > outer + 8) return;
    final angle = math.atan2(dy, dx);
    final relative = math.atan2(
      math.sin(angle + math.pi / 2),
      math.cos(angle + math.pi / 2),
    );
    final offset = relative / _step;
    if (offset.abs() > _half + 0.05) return;
    final exact = _view + offset;
    if ((exact - exact.round()).abs() > 0.58) return;
    if (!_wraps && (exact.round() < 0 || exact.round() >= _count)) return;
    _tapItem(exact.round() % _count);
  }

  String _shortProvider(String name) {
    final clean = name.trim();
    final words = clean.split(RegExp(r'\s+'));
    if (words.length >= 2 && clean.length >= 10) {
      return '${words.first}\n${words.sublist(1).join(' ')}';
    }
    return clean;
  }

  String _shortModel(String model, String provider) {
    final key = providerLogoKey(provider, model);
    // Catalogue paths ("models/gemini-…", "anthropic/claude-…") name the
    // vendor the logo already shows: label the model by its last segment.
    model = model.substring(model.lastIndexOf('/') + 1);
    var value = switch (key) {
      'anthropic' => model.replaceFirst(RegExp(r'^claude[- ]'), ''),
      'google' => model.replaceFirst(RegExp(r'^gemini[- ]'), ''),
      'moonshot' => model.replaceFirst(RegExp(r'^kimi[- ]'), ''),
      'deepseek' => model.replaceFirst(RegExp(r'^deepseek[- ]'), ''),
      'mistral' => model.replaceFirst(RegExp(r'^mistral[- ]'), ''),
      _ => model,
    };
    value = value
        .replaceAll(RegExp(r'^(sonnet|opus|haiku)[- ]'), '')
        .replaceAll('-', ' ');
    const words = {
      'sonnet': 'Sonnet',
      'opus': 'Opus',
      'haiku': 'Haiku',
      'codex': 'Codex',
      'thinking': 'Thinking',
      'mini': 'mini',
      'flash': 'Flash',
      'pro': 'Pro',
      'coder': 'Coder',
      'max': 'Max',
    };
    final family = switch (key) {
      'anthropic' when model.contains('sonnet') => 'Sonnet',
      'anthropic' when model.contains('opus') => 'Opus',
      'anthropic' when model.contains('haiku') => 'Haiku',
      _ => '',
    };
    for (final entry in words.entries) {
      value = value.replaceAll(
        RegExp('\\b${entry.key}\\b', caseSensitive: false),
        entry.value,
      );
    }
    if (family.isNotEmpty &&
        !value.toLowerCase().contains(family.toLowerCase())) {
      value = '$family $value';
    }
    if (value.length <= 15) return value;
    final split = value.indexOf(' ', value.length ~/ 3);
    return split > 0
        ? '${value.substring(0, split)}\n${value.substring(split + 1)}'
        : value;
  }

  Widget _header(NgColors c) {
    final provider = _mode == _WheelMode.providers
        ? _providers[_focus]
        : _currentProvider;
    final subtitleText = _mode == _WheelMode.search
        ? '${_results.length} ${ngL.ng_models.toUpperCase()}'
        : '${provider.models.length} ${ngL.ng_models.toUpperCase()}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Tooltip(
                  message: MaterialLocalizations.of(context).backButtonTooltip,
                  child: GestureDetector(
                    key: ValueKey(
                      _mode == _WheelMode.providers
                          ? 'ng-wheel-close'
                          : 'ng-wheel-back',
                    ),
                    behavior: HitTestBehavior.opaque,
                    onTap: _backSwipe,
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.surface3,
                      ),
                      child: Icon(Icons.chevron_left, color: c.text),
                    ),
                  ),
                ),
              ),
              if (_mode == _WheelMode.search) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('ng-wheel-search-field'),
                    controller: _search,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: _showResults,
                    style: NgType.body.copyWith(color: c.text),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: c.input,
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              key: const ValueKey('ng-wheel-search-clear'),
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).deleteButtonTooltip,
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: _openSearch,
                            ),
                      hintText: ngL.ng_search_models,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(NgRadii.full),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (widget.onUseList != null)
                          OutlinedButton.icon(
                            key: const ValueKey('ng-wheel-list-mode'),
                            onPressed: widget.onUseList,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.text,
                              backgroundColor: c.surface3,
                              side: BorderSide(color: c.strokeStrong),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 36),
                              shape: const StadiumBorder(),
                            ),
                            icon: Icon(
                              Icons.view_list_rounded,
                              size: 16,
                              color: c.text,
                            ),
                            label: Text(
                              ngL.ng_wheel_list_view,
                              style: NgType.label.copyWith(color: c.text),
                            ),
                          ),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                            key: const ValueKey('ng-wheel-custom-model'),
                            tooltip: ngL.ng_custom_model,
                            onPressed: _switching ? null : _enterCustomModel,
                            icon: Icon(Icons.edit_outlined, color: c.text2),
                          ),
                        ),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                            key: const ValueKey('ng-wheel-search'),
                            tooltip: ngL.ng_search_models,
                            onPressed: _openSearch,
                            icon: Icon(Icons.search, color: c.text2),
                          ),
                        ),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                            key: const ValueKey('ng-model-sheet-management'),
                            tooltip: ngL.model_picker_settings_title,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ModelPickerSettingsScreen(
                                  connection: NgScope.of(context).connection,
                                  preferences: NgScope.of(context).prefs,
                                  nextGen: true,
                                ),
                              ),
                            ),
                            icon: Icon(Icons.tune, color: c.text2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_mode != _WheelMode.search)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              provider.name,
              softWrap: true,
              overflow: TextOverflow.visible,
              textAlign: TextAlign.center,
              style: NgType.title.copyWith(fontSize: 20, color: c.text),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 3, 20, 0),
          child: Text(
            subtitleText,
            softWrap: true,
            overflow: TextOverflow.visible,
            textAlign: TextAlign.center,
            style: NgType.caption.copyWith(
              color: c.text2,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
            ),
          ),
        ),
      ],
    );
  }

  Widget _wheel(NgColors c) {
    if (_count == 0) {
      return SizedBox(
        height: _stageHeight,
        child: Center(
          child: Text(
            ngL.ng_no_models_match,
            key: const ValueKey('ng-wheel-no-results'),
            textAlign: TextAlign.center,
            style: NgType.bodySmall.copyWith(color: c.text2),
          ),
        ),
      );
    }
    final choices = _choices;
    final searching = _mode == _WheelMode.search;
    return SizedBox(
      height: _stageHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _stageSize = Size(constraints.maxWidth, _stageHeight);
          final cx = _stageSize.width / 2;
          final outer = math.min(150.0, _stageSize.width * 0.39);
          final iconRadius = outer * (1 + _innerRatio) / 2;
          final bound = _half * _step;
          final children = <Widget>[];
          // Slots tile around the wheel, so a wedge leaving one slot is
          // already emerging from the other. Only the nearest copy of an
          // item carries its key, semantics and tap target.
          final range = _half + 0.45;
          final lo = math.max((_view - range).ceil(), _wraps ? -1 << 30 : 0);
          final hi = math.min(
            (_view + range).floor(),
            _wraps ? 1 << 30 : _count - 1,
          );
          for (var k = lo; k <= hi; k++) {
            final i = k % _count;
            final relative = k - _view;
            final primary =
                !_wraps || (relative - _wrappedDelta(i)).abs() < 1e-6;
            final isProvider = _mode == _WheelMode.providers;
            // Model wedges are painted labels: only logos need a second copy.
            if (!primary && !isProvider && !searching) continue;
            final angle = -math.pi / 2 + relative * _step;
            final x = cx + math.cos(angle) * iconRadius;
            final y = 180 + math.sin(angle) * iconRadius;
            final active = i == _focus;
            final choice = isProvider ? null : choices[i];
            final slug = isProvider ? _providers[i].slug : choice!.provider;
            final model = choice?.model;
            // A result names its provider for screen readers; sighted users
            // get the logo.
            final label = isProvider
                ? _providers[i].name
                : searching
                ? '$model, ${choice!.providerName}'
                : model!;
            final committed =
                !isProvider && slug == _chosenProvider && model == _chosenModel;
            // Logos sink with their wedge: dim towards the slot lip.
            final sink = ((_half + 0.3 - relative.abs()) / 0.5).clamp(0.0, 1.0);
            final logo = Opacity(
              opacity: isProvider
                  ? math.max(0.55, 1 - relative.abs() * 0.14) * sink
                  : sink,
              child: isProvider
                  ? Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: NgProviderLogo(provider: slug, size: 22),
                      ),
                    )
                  : searching
                  ? Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: NgProviderLogo(
                          provider: slug,
                          model: model,
                          size: 17,
                        ),
                      ),
                    )
                  : const SizedBox.expand(),
            );
            children.add(
              Positioned(
                left: x - (isProvider ? 36 : 40),
                top: y - (isProvider ? 32 : 30) - (active ? 2.5 : 0),
                width: isProvider ? 72 : 80,
                height: isProvider ? 64 : 60,
                child: !primary
                    ? IgnorePointer(child: ExcludeSemantics(child: logo))
                    : Semantics(
                        key: ValueKey(
                          isProvider
                              ? 'ng-wheel-provider-$slug'
                              : searching
                              ? 'ng-wheel-result-$slug-$model'
                              : 'ng-wheel-model-$slug-$model',
                        ),
                        button: true,
                        selected: active || committed,
                        label: label,
                        onTap: () => _tapItem(i),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _tapItem(i),
                          child: logo,
                        ),
                      ),
              ),
            );
          }
          final focused = _mode == _WheelMode.providers
              ? null
              : choices[_focus];
          final hubSlug = focused?.provider ?? _providers[_focus].slug;
          final hubName = focused == null
              ? _providers[_focus].name
              : _shortModel(focused.model, focused.provider);
          final isProviderMode = _mode == _WheelMode.providers;
          final hubRadius = math.max(
            44.0,
            math.min(54.0, outer * _innerRatio - 8.0),
          );
          return GestureDetector(
            key: const ValueKey('ng-wheel-stage'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _tapAt(details.localPosition),
            onHorizontalDragStart: (_) {
              _dragging = true;
              _target = null;
              _afterTarget = null;
              _velocity = 0;
              if (_ticker.isActive) _ticker.stop();
            },
            onHorizontalDragUpdate: (details) {
              final delta = -details.primaryDelta! / 62;
              setState(() {
                _position += delta;
                _velocity = 0;
                _settleWithinEnds();
              });
            },
            onHorizontalDragEnd: (details) {
              _dragging = false;
              final primaryVelocity = details.primaryVelocity ?? 0;
              // Slow drags settle straight onto the nearest wedge; fast flings
              // glide across items. Leaving the picker stays on Back/close.
              if (primaryVelocity.abs() < 180) {
                _velocity = 0;
                _target = _position.round().toDouble();
              } else {
                _velocity = -primaryVelocity / 62;
              }
              _startTicker();
            },
            onHorizontalDragCancel: () {
              _dragging = false;
              _target = _position.round().toDouble();
              _startTicker();
            },
            child: Listener(
              onPointerSignal: (event) {
                if (event is! PointerScrollEvent) return;
                final delta =
                    event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()
                    ? -event.scrollDelta.dx
                    : event.scrollDelta.dy;
                setState(() {
                  _target = null;
                  _afterTarget = null;
                  _velocity += delta * 0.018;
                });
                _startTicker();
              },
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _RainbowPainter(
                        position: _view,
                        focusSlot: _wraps ? _position.round() : _focus,
                        count: _count,
                        center: Offset(cx, 180),
                        outer: outer,
                        innerRatio: _innerRatio,
                        colors: c,
                        committed: choices.indexWhere(
                          (choice) =>
                              choice.provider == _chosenProvider &&
                              choice.model == _chosenModel,
                        ),
                        visibleHalf: _half,
                        wraps: _wraps,
                        step: _step,
                        labels: isProviderMode
                            ? [
                                for (final p in _providers)
                                  _shortProvider(p.name),
                              ]
                            : [
                                for (final choice in choices)
                                  _shortModel(choice.model, choice.provider),
                              ],
                        withLogos: isProviderMode || searching,
                        textColor: c.text,
                        mutedTextColor: c.text2,
                      ),
                      foregroundPainter: _WheelSlotShadePainter(
                        center: Offset(cx, 180),
                        outer: outer,
                        innerRatio: _innerRatio,
                        bound: bound,
                        colors: c,
                      ),
                      child: ClipPath(
                        clipper: _WheelClipper(
                          center: Offset(cx, 180),
                          outer: outer,
                          bound: bound,
                        ),
                        child: Stack(children: children),
                      ),
                    ),
                  ),
                  // The hub is a round key in the wedges' style, rimmed in the
                  // accent like the focused wedge it describes.
                  Positioned(
                    left: cx - hubRadius,
                    top: 180 - hubRadius,
                    width: hubRadius * 2,
                    child: IgnorePointer(
                      child: NgRaisedKey(
                        key: const ValueKey('ng-wheel-hub'),
                        radius: hubRadius,
                        accentRim: true,
                        padding: EdgeInsets.zero,
                        child: SizedBox(
                          height: hubRadius * 2,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              NgProviderLogo(
                                provider: hubSlug,
                                model: focused?.model,
                                size: 24,
                              ),
                              const SizedBox(height: 4),
                              // Sized to the chord of the circle at the
                              // text's lowest line, so no name reaches the rim.
                              SizedBox(
                                width: hubRadius * 2 - 22,
                                height: 40,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    hubName,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: NgType.label.copyWith(
                                      color: c.text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      height: 1.08,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stepBar(NgColors c) {
    final canPrev = _wraps || _focus > 0;
    final canNext = _wraps || _focus < _count - 1;
    final buttonStyle = OutlinedButton.styleFrom(
      foregroundColor: c.text,
      disabledForegroundColor: c.textMuted,
      backgroundColor: c.surface3,
      side: BorderSide(color: c.strokeStrong),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      minimumSize: const Size(0, 38),
      shape: const StadiumBorder(),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: OutlinedButton.icon(
              key: const ValueKey('ng-wheel-prev'),
              onPressed: canPrev ? () => _stepBy(-1) : null,
              style: buttonStyle,
              icon: const Icon(Icons.chevron_left, size: 18),
              label: Text(
                ngL.ng_wheel_previous,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: NgType.label.copyWith(fontSize: 13),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '${_focus + 1} / $_count',
              maxLines: 1,
              style: NgType.label.copyWith(
                color: c.text2,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Flexible(
            child: OutlinedButton(
              key: const ValueKey('ng-wheel-next'),
              onPressed: canNext ? () => _stepBy(1) : null,
              style: buttonStyle,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      ngL.ng_wheel_next,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.label.copyWith(fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _mode == _WheelMode.providers,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mode != _WheelMode.providers) _backSwipe();
      },
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final c = NgColors.of(context);
    if (_loading) {
      return NgSheetInset(
        child: LayoutBuilder(
          builder: (context, box) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.min(220, box.maxHeight),
            ),
            child: const Center(child: CircularProgressIndicator()),
          ),
        ),
      );
    }
    if (_error != null) {
      return NgSheetInset(
        child: LayoutBuilder(
          builder: (context, box) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.min(220, box.maxHeight),
            ),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$_error', textAlign: TextAlign.center),
                    TextButton(onPressed: _load, child: Text(ngL.ng_retry)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (_providers.isEmpty) {
      return NgSheetInset(
        child: LayoutBuilder(
          builder: (context, box) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.min(220, box.maxHeight),
            ),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _hiddenByUser
                      ? ngL.model_picker_all_hidden
                      : ngL.ng_no_models_match,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      );
    }
    final currentProvider = _providers.where((p) => p.slug == _chosenProvider);
    final pillProvider = currentProvider.isEmpty
        ? _providers[_provider]
        : currentProvider.first;
    final pillModel = _chosenModel ?? pillProvider.models.first;
    final chat = widget.chat;
    final capabilityBadges = <Widget>[
      for (final provider in _providers)
        for (final model in provider.models)
          ?ngModelCapabilityBadge(
            NgModelChoice(provider.slug, provider.name, model),
            _capabilities,
          ),
    ];
    final isLocal = NgScope.of(context).connection.isLocalDevice;
    // The sheet sits at the bottom of the screen, so both the OS navigation
    // bar and the soft keyboard would cover the footer: NgSheetInset keeps the
    // scroll viewport strictly above both, and while typing drops the rows
    // the search does not need so the wedges stay in view.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final typing = _mode == _WheelMode.search && keyboard > 0;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return NgSheetInset(
      builder: (context, bottomClearance) {
        final screenMax = math.max(
          0.0,
          MediaQuery.sizeOf(context).height * 0.85 - bottomClearance,
        );
        final cap = (isLocal ? 620.0 : 560.0) * textScale.clamp(1.0, 1.5);
        return LayoutBuilder(
          builder: (context, box) => ConstrainedBox(
            key: const ValueKey('ng-model-wheel'),
            constraints: BoxConstraints(
              maxHeight: math.min(cap, math.min(box.maxHeight, screenMax)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(c),
                  _wheel(c),
                  if (_count > 1) _stepBar(c),
                  // A plain picker with nothing chosen has no current model to
                  // show and no chat to set a thinking level on.
                  if (!typing && (chat != null || currentProvider.isNotEmpty))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                      child: LayoutBuilder(
                        builder: (context, rowBox) {
                          final pillWidth = chat == null
                              ? math.min(143.0, rowBox.maxWidth)
                              : math.min(143.0, rowBox.maxWidth * 0.48);
                          return Row(
                            children: [
                              SizedBox(
                                width: pillWidth,
                                child: NgRaisedKey(
                                  key: const ValueKey('ng-wheel-current'),
                                  onTap: currentProvider.isEmpty
                                      ? null
                                      : _showCurrent,
                                  child: Row(
                                    children: [
                                      NgProviderLogo(
                                        provider: pillProvider.slug,
                                        model: pillModel,
                                        size: 21,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          pillModel,
                                          softWrap: true,
                                          overflow: TextOverflow.visible,
                                          style: NgType.bodySmall.copyWith(
                                            color: c.text,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (chat != null) ...[
                                const SizedBox(width: 13),
                                Expanded(
                                  child: _NgSpaceThinkingSlider(chat: chat),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  if (!typing && capabilityBadges.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 32),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final badge in capabilityBadges)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: badge,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (!typing && isLocal)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 9, 18, 0),
                    child: Text(
                      _mode == _WheelMode.providers
                          ? ngL.ng_wheel_providers_hint
                          : ngL.ng_wheel_models_hint,
                      textAlign: TextAlign.center,
                      style: NgType.caption.copyWith(
                        color: c.text2,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Width of the slot the wedges slide into at each end of the fan.
const _wheelSlotWidth = 16.0;

/// Wedges shown either side of centre: five when there are enough items,
/// otherwise three; a pair or a lone wedge fills the fan by itself.
double _wheelVisibleHalf(int count) => switch (count) {
  >= 5 => 2.5,
  >= 3 => 1.5,
  _ => count / 2,
};

/// How far past the slot lip (radians) a wedge stays visible inside it.
double _wheelSlotReach(double outer) =>
    math.asin(_wheelSlotWidth / (outer + 6)) * 0.85;

bool _wheelDark(NgColors c) => c.sheet.computeLuminance() < 0.5;

Color _wheelSlotColor(NgColors c) =>
    Color.lerp(c.sheet, NgDepth.shade, _wheelDark(c) ? 0.82 : 0.5)!;

/// The fan between the two slots: everything outside is under the screen.
Path _wheelClipPath(Offset center, double outer, double bound) {
  final reach = math.min(math.pi - 0.02, bound + _wheelSlotReach(outer));
  return Path()
    ..moveTo(center.dx, center.dy)
    ..arcTo(
      Rect.fromCircle(center: center, radius: outer + 40),
      -math.pi / 2 - reach,
      reach * 2,
      false,
    )
    ..close();
}

/// Darkness that deepens into each slot. With [approach] the shade starts
/// before the lip, so a wedge dims as it tips over the edge.
ui.Gradient _wheelSlotShader(
  Offset center,
  double outer,
  double bound,
  Color color, {
  double approach = 0,
}) {
  const turn = 2 * math.pi;
  final reach = _wheelSlotReach(outer);
  final clear = color.withValues(alpha: 0);
  final lip = color.withValues(alpha: 0.5);
  // Rotated a quarter turn so the seam sits at the bottom, clear of the fan.
  final rotate =
      Matrix4.translationValues(center.dx, center.dy, 0) *
              Matrix4.rotationZ(math.pi / 2) *
              Matrix4.translationValues(-center.dx, -center.dy, 0)
          as Matrix4;
  double stop(double angle) => (angle / turn).clamp(0.0, 1.0);
  return ui.Gradient.sweep(
    center,
    [color, color, lip, clear, clear, lip, color, color],
    [
      0,
      stop(math.pi - bound - reach),
      stop(math.pi - bound),
      stop(math.pi - bound + approach),
      stop(math.pi + bound - approach),
      stop(math.pi + bound),
      stop(math.pi + bound + reach),
      1,
    ],
    TileMode.clamp,
    0,
    turn,
    rotate.storage,
  );
}

class _WheelClipper extends CustomClipper<Path> {
  const _WheelClipper({
    required this.center,
    required this.outer,
    required this.bound,
  });
  final Offset center;
  final double outer;
  final double bound;

  @override
  Path getClip(Size size) => _wheelClipPath(center, outer, bound);

  @override
  bool shouldReclip(_WheelClipper old) =>
      old.center != center || old.outer != outer || old.bound != bound;
}

/// Shades whatever sits inside a slot (logos included) into its darkness.
class _WheelSlotShadePainter extends CustomPainter {
  _WheelSlotShadePainter({
    required this.center,
    required this.outer,
    required this.innerRatio,
    required this.bound,
    required this.colors,
  });
  final Offset center;
  final double outer;
  final double innerRatio;
  final double bound;
  final NgColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final inner = outer * innerRatio;
    // Only the fan up to the back of each slot: the sweep is solid beyond it.
    canvas.save();
    canvas.clipPath(_wheelClipPath(center, outer, bound));
    canvas.drawCircle(
      center,
      (outer + inner) / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outer - inner
        ..shader = _wheelSlotShader(
          center,
          outer,
          bound,
          _wheelSlotColor(colors),
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelSlotShadePainter old) =>
      old.center != center ||
      old.outer != outer ||
      old.innerRatio != innerRatio ||
      old.bound != bound ||
      old.colors != colors;
}

class _RainbowPainter extends CustomPainter {
  _RainbowPainter({
    required this.position,
    required this.focusSlot,
    required this.count,
    required this.center,
    required this.outer,
    required this.innerRatio,
    required this.colors,
    required this.committed,
    required this.visibleHalf,
    this.wraps = true,
    required this.step,
    required this.labels,
    this.withLogos = false,
    required this.textColor,
    required this.mutedTextColor,
  });

  final double position;
  final int focusSlot;
  final int count;
  final Offset center;
  final double outer;
  final double innerRatio;
  final NgColors colors;
  final int committed;
  final double visibleHalf;

  /// False when the items sit in a row instead of circling.
  final bool wraps;
  final double step;
  final List<String> labels;

  /// A provider logo sits above each label: keep the name to one line, lower.
  final bool withLogos;
  final Color textColor;
  final Color mutedTextColor;

  /// Half the gap between neighbouring keys, their corner radius, how far the
  /// raised rim sits inside the edge, and how tall a key stands.
  static const _gap = 2.5;
  static const _round = 4.0;
  static const _rimInset = 3.0;
  static const _depth = 5.0;
  static const _raise = 2.5;

  double get _inner => outer * innerRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (count == 0) return;
    final bound = visibleHalf * step;
    final dark = _wheelDark(colors);
    _paintSlot(canvas, 1, bound, dark);
    _paintSlot(canvas, -1, bound, dark);

    // Keys live in their own layer so the slot shade only ever darkens keys,
    // never the sheet showing between them.
    canvas.save();
    canvas.clipPath(_wheelClipPath(center, outer, bound));
    canvas.saveLayer(Offset.zero & size, Paint());
    final range = visibleHalf + 0.5 + _wheelSlotReach(outer) / step;
    final slots = [
      for (
        var k = (position - range).ceil();
        k <= (position + range).floor();
        k++
      )
        if (wraps || (k >= 0 && k < count)) k,
    ]..sort((a, b) => (b - position).abs().compareTo((a - position).abs()));
    for (final k in slots) {
      _paintKey(canvas, k % count, k - position, k == focusSlot);
    }
    canvas.drawCircle(
      center,
      (outer + _inner) / 2,
      Paint()
        ..blendMode = BlendMode.srcATop
        ..style = PaintingStyle.stroke
        ..strokeWidth = outer - _inner + 60
        ..shader = _wheelSlotShader(
          center,
          outer,
          bound,
          _wheelSlotColor(colors),
          approach: math.min(9 * math.pi / 180, bound * 0.5),
        ),
    );
    canvas.restore();
    canvas.restore();
  }

  /// A key outline whose sides stay parallel to its radial edges, [inset]
  /// pixels inside the full wedge, so gaps and rims keep an even width.
  Path _keyPath(double mid, double inset) {
    final rOut = outer - inset + _gap;
    final rIn = _inner + inset - _gap;
    final dOut = math.asin(math.min(1, inset / rOut));
    final dIn = math.asin(math.min(1, inset / rIn));
    final half = step / 2;
    return Path()
      ..addArc(
        Rect.fromCircle(center: center, radius: rOut),
        mid - half + dOut,
        2 * (half - dOut),
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: rIn),
        mid + half - dIn,
        -2 * (half - dIn),
        false,
      )
      ..close();
  }

  /// Fill plus a round-joined stroke: the path grown by [round] with soft
  /// corners.
  void _solid(Canvas canvas, Path path, Paint paint, [double round = _round]) {
    canvas.drawPath(path, paint..style = PaintingStyle.fill);
    canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = round * 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// A recessed slot at one end of the fan ([side] is 1 right, -1 left).
  void _paintSlot(Canvas canvas, int side, double bound, bool dark) {
    final r0 = _inner - 3;
    final r1 = outer + 3;
    double at(double t) => -math.pi / 2 + side * t;
    Offset point(double r, double t) =>
        center + Offset(math.cos(at(t)), math.sin(at(t))) * r;
    final d0 = math.asin(_wheelSlotWidth / r0);
    final d1 = math.asin(_wheelSlotWidth / r1);
    final a = point(r0, bound);
    final b = point(r1, bound);
    final c = point(r0, bound + d0);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: r1),
        at(bound),
        side * d1,
        false,
      )
      ..lineTo(c.dx, c.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: r0),
        at(bound + d0),
        -side * d0,
        false,
      )
      ..close();
    const round = 3.0;
    // Light catching the lower lip, then the dark mouth, then the shadow the
    // upper lip throws down into it.
    _solid(
      canvas,
      path.shift(const Offset(0, 1.3)),
      Paint()..color = NgDepth.light.withValues(alpha: dark ? 0.16 : 0.95),
      round,
    );
    _solid(
      canvas,
      path.shift(const Offset(0, -0.8)),
      Paint()..color = NgDepth.shade.withValues(alpha: dark ? 0.55 : 0.28),
      round,
    );
    final slot = _wheelSlotColor(colors);
    _solid(canvas, path, Paint()..color = slot, round);
    final box = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [
          NgDepth.shade.withValues(alpha: dark ? 0.75 : 0.4),
          NgDepth.shade.withValues(alpha: 0),
        ]),
    );
  }

  void _paintKey(Canvas canvas, int index, double relative, bool active) {
    final mid = -math.pi / 2 + relative * step;
    final lift = Offset(0, active ? -_raise : 0);
    final body = _keyPath(mid, _gap + _round);
    final face = body.shift(lift);
    final rim = _keyPath(mid, _gap + _round + _rimInset).shift(lift);

    var base = index == committed
        ? Color.alphaBlend(colors.accentSoft, colors.surface2)
        : active
        ? colors.surface3
        : colors.surface2;
    if (active) {
      base = Color.alphaBlend(colors.accentText.withValues(alpha: 0.14), base);
    }
    // Keys further round the fan sit a little further from the light.
    final look = NgKeyLook(
      colors,
      face: base,
      recede: math.min(0.3, relative.abs() * 0.09),
    );

    // Cast shadow on the sheet.
    canvas.drawPath(
      body.shift(const Offset(0, _depth + 3)),
      Paint()
        ..color = look.castShadow
        ..style = PaintingStyle.stroke
        ..strokeWidth = _round * 2
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      body.shift(const Offset(0, _depth + 3)),
      Paint()
        ..color = look.castShadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    if (active) {
      // Theme-colour halo around the raised, focused key.
      canvas.drawPath(
        face,
        Paint()
          ..color = colors.accentText.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _round * 2
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    // Side wall: the key's outline stacked from the sheet up to its face.
    for (var dy = _depth; dy > lift.dy; dy -= 1) {
      _solid(
        canvas,
        body.shift(Offset(0, dy)),
        Paint()..color = dy == _depth ? look.foot : look.wall,
      );
    }

    // Top edge catching the light, then the face one pixel lower.
    _solid(canvas, face.shift(const Offset(0, -1)), Paint()..color = look.edge);
    final box = face.getBounds().inflate(_round);
    _solid(
      canvas,
      face,
      Paint()
        ..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [
          look.faceTop,
          look.faceBottom,
        ]),
    );

    // Raised rim: shadow below-right, highlight above-left, then the line.
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas.drawPath(
      rim.shift(const Offset(0.7, 1.2)),
      line(look.rimShadow, 1.8),
    );
    canvas.drawPath(
      rim.shift(const Offset(-0.5, -1)),
      line(look.rimLight, 1.2),
    );
    if (active) {
      canvas.drawPath(
        rim,
        line(colors.accentText.withValues(alpha: 0.7), 3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.drawPath(rim, line(active ? colors.accentText : look.rimLine, 1.4));

    if (index < labels.length && labels[index].isNotEmpty) {
      _paintLabel(canvas, labels[index], mid, active, lift.dy);
    }
  }

  void _paintLabel(
    Canvas canvas,
    String label,
    double mid,
    bool active,
    double dy,
  ) {
    const opacity = 1.0;
    final parts = _splitLabel(label);
    final radius = outer * (1 + innerRatio) / 2;
    final centerPoint = Offset(
      center.dx + math.cos(mid) * radius,
      center.dy + math.sin(mid) * radius + dy + (withLogos ? 11 : 0),
    );
    // Stay inside the raised rim, however narrow the key.
    final maxWidth = math.min(
      outer * 0.5,
      radius * step - 2 * (_gap + _round + _rimInset) - 8,
    );
    // A logo leaves room for two lines in all, a bare label for three. Step
    // the type down before letting a name end in an ellipsis.
    final nameLines = withLogos && parts.$2.isNotEmpty ? 1 : 2;
    late TextPainter name;
    for (final size in const [12.5, 11.5, 10.5, 9.5]) {
      name = TextPainter(
        text: TextSpan(
          text: parts.$1,
          style: TextStyle(
            fontFamily: NgType.family,
            color: (active ? textColor : mutedTextColor).withValues(
              alpha: opacity,
            ),
            fontSize: size,
            height: 1.08,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: nameLines,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      if (!name.didExceedMaxLines) break;
    }
    final version = parts.$2.isEmpty
        ? null
        : (TextPainter(
            text: TextSpan(
              text: parts.$2,
              style: TextStyle(
                fontFamily: NgType.family,
                color: (active ? textColor : mutedTextColor).withValues(
                  alpha: opacity,
                ),
                fontSize: 10.5,
                height: 1.08,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            maxLines: 1,
            ellipsis: '…',
          )..layout(maxWidth: maxWidth));
    final total =
        name.height + (version?.height ?? 0) + (version == null ? 0 : 2);
    var top = centerPoint.dy - total / 2;
    name.paint(canvas, Offset(centerPoint.dx - name.width / 2, top));
    if (version != null) {
      top += name.height + 2;
      version.paint(canvas, Offset(centerPoint.dx - version.width / 2, top));
    }
  }

  (String, String) _splitLabel(String label) {
    final rawLines = label.trim().split('\n');
    if (rawLines.length >= 2) {
      return (rawLines.first.trim(), rawLines.sublist(1).join(' ').trim());
    }
    final tokens = label.trim().split(RegExp(r'\s+'));
    if (tokens.length < 2) return (label, '');
    final versionRe = RegExp(r'^v?\d+(\.\d+)*[a-z]*$', caseSensitive: false);
    var split = -1;
    for (var i = 1; i < tokens.length; i++) {
      if (versionRe.hasMatch(tokens[i])) {
        split = i;
        break;
      }
    }
    if (split < 0) return (label, '');
    return (
      tokens.sublist(0, split).join(' '),
      tokens.sublist(split).join(' '),
    );
  }

  @override
  bool shouldRepaint(_RainbowPainter old) =>
      old.position != position ||
      old.focusSlot != focusSlot ||
      old.count != count ||
      old.center != center ||
      old.outer != outer ||
      old.innerRatio != innerRatio ||
      old.committed != committed ||
      old.visibleHalf != visibleHalf ||
      old.wraps != wraps ||
      old.step != step ||
      old.labels != labels ||
      old.withLogos != withLogos ||
      old.textColor != textColor ||
      old.mutedTextColor != mutedTextColor ||
      old.colors != colors;
}

/// Off→Ultra effort slider with a continuously moving nebula and starfield.
class _NgSpaceThinkingSlider extends StatefulWidget {
  const _NgSpaceThinkingSlider({required this.chat});
  final NgChatController chat;

  @override
  State<_NgSpaceThinkingSlider> createState() => _NgSpaceThinkingSliderState();
}

class _NgSpaceThinkingSliderState extends State<_NgSpaceThinkingSlider>
    with SingleTickerProviderStateMixin {
  /// Twice the original 18 px: a 24 px track inside a 36 px hit box.
  static const double trackBoxHeight = 36;
  static const double trackHeight = 24;
  late final AnimationController _space = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );
  late double _ratio = _effortRatio(widget.chat.reasoningEffort);

  static double _effortRatio(String? wire) {
    final index = ngEfforts.indexWhere((e) => e.$1 == wire);
    return (index < 0 ? 4 : index) / (ngEfforts.length - 1);
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _space.stop();
    } else if (!_space.isAnimating) {
      _space.repeat();
    }
  }

  @override
  void dispose() {
    _space.dispose();
    super.dispose();
  }

  void _change(double ratio) => setState(() => _ratio = ratio.clamp(0, 1));

  /// The level the thumb is nearest to. Always a valid index: a mid-drag
  /// ratio just short of an end rounds to that end, not past it.
  static int _levelIndex(double ratio, int count) =>
      (ratio * (count - 1)).round().clamp(0, count - 1);

  void _commit() {
    final efforts = ngEfforts;
    final index = _levelIndex(_ratio, efforts.length);
    _ratio = index / (efforts.length - 1);
    setState(() {});
    unawaited(widget.chat.setReasoning(efforts[index].$1));
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final efforts = ngEfforts;
    final last = efforts.length - 1;
    final index = _levelIndex(_ratio, efforts.length);
    final effort = efforts[index].$2;
    // Step from the nearest level, not the raw ratio: a mid-drag ratio just
    // short of an end already shows that end and has no level beyond it.
    return Semantics(
      key: const ValueKey('ng-wheel-thinking'),
      slider: true,
      value: effort,
      increasedValue: index < last ? efforts[index + 1].$2 : null,
      decreasedValue: index > 0 ? efforts[index - 1].$2 : null,
      onIncrease: index >= last
          ? null
          : () {
              _change((index + 1) / last);
              _commit();
            },
      onDecrease: index <= 0
          ? null
          : () {
              _change((index - 1) / last);
              _commit();
            },
      child: LayoutBuilder(
        builder: (context, constraints) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            _change(details.localPosition.dx / constraints.maxWidth);
            _commit();
          },
          onHorizontalDragUpdate: (details) =>
              _change(_ratio + details.primaryDelta! / constraints.maxWidth),
          onHorizontalDragEnd: (_) => _commit(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      ngL.ng_thinking_2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.bodySmall.copyWith(
                        color: c.text2,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      effort,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: NgType.bodySmall.copyWith(
                        color: c.text,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: _NgSpaceThinkingSliderState.trackBoxHeight,
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 100),
                  tween: Tween(end: _ratio),
                  builder: (_, value, _) => CustomPaint(
                    size: Size(
                      constraints.maxWidth,
                      _NgSpaceThinkingSliderState.trackBoxHeight,
                    ),
                    painter: _SpaceSliderPainter(
                      ratio: value,
                      phase: _space,
                      track: c.surface3,
                      thumb: c.text,
                      colors: c,
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      ngL.ng_off,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NgType.bodySmall.copyWith(
                        color: c.text2,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      ngL.ng_ultra,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: NgType.bodySmall.copyWith(
                        color: c.text2,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Test seam: build the thinking-slider painter at an exact phase so a test
/// can prove frame t=0 and t=1 are pixel-identical (seamless loop).
@visibleForTesting
CustomPainter debugSpaceSliderPainter({
  required double ratio,
  required double phase,
  required NgColors colors,
}) => _SpaceSliderPainter(
  ratio: ratio,
  phase: AlwaysStoppedAnimation<double>(phase),
  track: colors.surface3,
  thumb: colors.text,
  colors: colors,
);

class _SpaceSliderPainter extends CustomPainter {
  _SpaceSliderPainter({
    required this.ratio,
    required this.phase,
    required this.track,
    required this.thumb,
    required this.colors,
  }) : super(repaint: phase);

  final double ratio;
  final Animation<double> phase;
  final Color track;
  final Color thumb;
  final NgColors colors;

  static const double _h = _NgSpaceThinkingSliderState.trackHeight;
  static const double _box = _NgSpaceThinkingSliderState.trackBoxHeight;
  static const double _top = (_box - _h) / 2;

  @override
  void paint(Canvas canvas, Size size) {
    paintSpaceFill(
      canvas,
      size,
      top: _top,
      height: _h,
      ratio: ratio,
      t: phase.value, // 0..1 looping every 10 s
      colors: SpaceFillColors(
        track: track,
        from: Color.lerp(colors.well, colors.accent, 0.38)!,
        mid: colors.accent,
        to: colors.accentText,
        star: colors.text,
        glow: colors.accentText,
      ),
    );

    // Thumb: scaled for the taller track, with a soft accent glow.
    final center = Offset(size.width * ratio, _top + _h / 2);
    canvas.drawCircle(
      center,
      15,
      Paint()
        ..color = colors.accentText.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      center,
      13,
      Paint()
        ..color = thumb
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 1.5),
    );
    canvas.drawCircle(center, 11, Paint()..color = thumb);
    canvas.drawCircle(
      center,
      4,
      Paint()..color = colors.accent.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_SpaceSliderPainter old) =>
      old.ratio != ratio ||
      old.track != track ||
      old.thumb != thumb ||
      old.colors != colors;
}
