// Skills browser — list installed skills with enabled/disabled status.
import 'dart:async';

import 'package:flutter/material.dart';
import '../services/connection_manager.dart';
import '../services/live_change_refresher.dart';
import '../services/ws_client.dart';
import '../theme/hermes_theme.dart';

import 'package:hermes_android/core/l10n/l10n.dart';

class SkillsScreen extends StatefulWidget {
  final SavedConnection connection;
  final Stream<StreamEvent>? events;
  const SkillsScreen({required this.connection, this.events, super.key});

  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen>
    with WidgetsBindingObserver {
  late DashboardClient _client;
  List<Map<String, dynamic>> _skills = [];
  bool _loading = true;
  String? _error;
  StreamSubscription<StreamEvent>? _eventsSub;
  LiveChangeRefresher? _refresher;
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _client = DashboardClient.fromConnection(widget.connection);
    _refresher = LiveChangeRefresher(
      refresh: () => _load(quiet: true),
      isVisible: () => isWidgetRouteVisible(
        context,
        mounted: mounted,
        appActive: _appActive,
      ),
    );
    _eventsSub = widget.events?.listen((event) {
      if (event.type == 'skills.changed') _refresher?.notify();
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant SkillsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events) {
      unawaited(_eventsSub?.cancel());
      _eventsSub = widget.events?.listen((event) {
        if (event.type == 'skills.changed') _refresher?.notify();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (!_appActive) _refresher?.cancelPending();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_eventsSub?.cancel());
    _refresher?.dispose();
    _client.close();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final raw = await _client.getSkills();
      if (!mounted) return;
      setState(() {
        _skills = raw.whereType<Map<String, dynamic>>().toList();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.skills_2(_skills.length)),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final tokens = HermesTokens.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: tokens.warning),
              const SizedBox(height: 16),
              Text(
                context.l10n.failed_to_load_skills,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: _load, child: Text(context.l10n.retry)),
            ],
          ),
        ),
      );
    }
    if (_skills.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.extension_off, size: 48, color: tokens.muted),
            const SizedBox(height: 16),
            Text(
              context.l10n.no_skills_found,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _skills.length,
        itemBuilder: (_, i) {
          final skill = _skills[i];
          final name = skill['name'] as String? ?? '';
          final enabled = skill['enabled'] as bool? ?? false;
          final description = skill['description'] as String? ?? '';
          return Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              title: Text(
                name,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
              subtitle: description.isNotEmpty
                  ? Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    )
                  : null,
              trailing: Icon(
                enabled ? Icons.check_circle : Icons.block,
                color: enabled ? tokens.success : tokens.warning,
                size: 18,
              ),
            ),
          );
        },
      ),
    );
  }
}
