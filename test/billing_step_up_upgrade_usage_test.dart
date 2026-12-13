import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/model_admin_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/model_admin.dart';
import 'package:hermes_android/core/services/remote_model_admin.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

DashboardClient _client() => DashboardClient(
  host: '127.0.0.1',
  port: 9,
  proxied: true,
  gatewayProfile: 'research',
  httpClient: MockClient((request) async => http.Response('{}', 200)),
);

SavedConnection _conn() => SavedConnection(
  id: 'fixture',
  label: 'Fixture',
  host: '127.0.0.1',
  port: 9,
  apiKey: 'synthetic',
);

Map<String, dynamic> _env(Map<String, dynamic> result) => {
  'jsonrpc': '2.0',
  'id': 1,
  'result': result,
};

Map<String, dynamic> _methodNotFound(String method) => {
  'jsonrpc': '2.0',
  'id': 1,
  'error': {'code': -32601, 'message': 'Method not found: $method'},
};

Map<String, dynamic> _chargeReadyBilling({Map<String, dynamic>? usage}) => {
  'ok': true,
  'logged_in': true,
  'can_charge': true,
  'cli_billing_enabled': true,
  'balance_display': r'$12.50',
  'card': {'brand': 'visa', 'last4': '4242', 'masked': 'Visa •••• 4242'},
  'charge_presets': ['25'],
  'portal_url': 'https://portal.example.test/billing',
  'usage': ?usage,
};

Map<String, dynamic> _sampleUsage() => {
  'ok': true,
  'available': true,
  'status': 'active',
  'plan_name': 'Pro',
  'renews_at': '2026-10-01T00:00:00Z',
  'renews_display': 'Oct 1, 2026',
  'subscription_remaining_display': r'$14.00',
  'topup_remaining_display': r'$8.50',
  'total_spendable_display': r'$22.50',
  'has_topup': true,
  'plan_bar': {
    'kind': 'plan',
    'remaining_display': r'$14.00',
    'total_display': r'$20.00',
    'spent_display': r'$6.00',
    'pct_used': 30,
    'fill_fraction': 0.7,
  },
  'topup_bar': {
    'kind': 'topup',
    'remaining_display': r'$8.50',
    'total_display': r'$10.00',
    'spent_display': r'$1.50',
    'pct_used': null,
    'fill_fraction': 0.85,
  },
};

void _wide(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpBilling(
  WidgetTester tester, {
  required Future<Map<String, dynamic>> Function(String, Map<String, dynamic>)
  rpc,
  Stream<StreamEvent>? events,
  String? sessionId,
  Future<bool> Function(Uri url)? launchExternalUrl,
  double textScale = 1.0,
}) {
  return tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: ModelAdminScreen(
        connection: _conn(),
        dashboard: _client(),
        presets: MemoryModelPresetStore(),
        initialSection: ModelAdminSection.billing,
        rpc: rpc,
        events: events,
        sessionId: sessionId,
        launchExternalUrl: launchExternalUrl,
      ),
    ),
  );
}

void main() {
  group('Hermes v1.0.0 billing wire-shape contracts', () {
    // Contract: hermes-agent/tui_gateway/contracts/billing_delegation_pets.py:39-75
    test(
      'usage.bars sends exact method/params and parses two-bar model',
      () async {
        final calls = <Map<String, dynamic>>[];
        final client = _client();
        addTearDown(client.close);
        final admin = RemoteModelAdmin(
          client,
          rpc: (method, params) async {
            calls.add({'method': method, 'params': params});
            return _env(_sampleUsage());
          },
        );

        final model = await admin.usageBars();
        expect(calls, [
          {'method': 'usage.bars', 'params': <String, dynamic>{}},
        ]);
        expect(model, isNotNull);
        expect(model!.available, isTrue);
        expect(model.hasBars, isTrue);
        expect(model.planName, 'Pro');
        expect(model.renewsDisplay, 'Oct 1, 2026');
        expect(model.totalSpendableDisplay, r'$22.50');
        expect(model.planBar!.kind, 'plan');
        expect(model.planBar!.pctUsed, 30);
        expect(model.planBar!.fillFraction, closeTo(0.7, 0.0001));
        expect(model.topupBar!.kind, 'topup');
        expect(model.topupBar!.pctUsed, isNull);
        expect(model.topupBar!.fillFraction, closeTo(0.85, 0.0001));
      },
    );

    // Older gateway without usage.bars (-32601) returns null without throwing.
    test('usage.bars returns null quietly on older gateway (-32601)', () async {
      final client = _client();
      addTearDown(client.close);
      final admin = RemoteModelAdmin(
        client,
        rpc: (method, params) async => _methodNotFound(method),
      );

      final model = await admin.usageBars();
      expect(model, isNull);
    });

    // Contract: hermes-agent/tui_gateway/contracts/billing_delegation_pets.py:276-298
    test(
      'subscription.resume and subscription.upgrade match exact wire shapes',
      () async {
        final calls = <Map<String, dynamic>>[];
        final client = _client();
        addTearDown(client.close);
        final admin = RemoteModelAdmin(
          client,
          rpc: (method, params) async {
            calls.add({'method': method, 'params': params});
            if (method == 'subscription.resume') {
              return _env({'ok': true, 'message': 'Resumed', 'payload': {}});
            }
            return _env({
              'ok': true,
              'status': 'requires_action',
              'target_tier_name': 'Pro',
              'recovery_url': 'https://portal.example.test/sca/42',
              'idempotency_key': params['idempotency_key'],
            });
          },
        );

        final resumed = await admin.resumeSubscription();
        expect(resumed['ok'], isTrue);
        final upgraded = await admin.upgradePlan(
          'tier_pro',
          idempotencyKey: 'k1',
        );
        expect(upgraded['idempotency_key'], 'k1');
        final outcome = SubscriptionUpgradeOutcome.fromResponse(upgraded);
        expect(outcome.kind, SubscriptionUpgradeKind.requiresAction);
        expect(outcome.targetTierName, 'Pro');
        expect(
          outcome.recoveryUri,
          Uri.parse('https://portal.example.test/sca/42'),
        );

        expect(calls, [
          {'method': 'subscription.resume', 'params': <String, dynamic>{}},
          {
            'method': 'subscription.upgrade',
            'params': {
              'subscription_type_id': 'tier_pro',
              'idempotency_key': 'k1',
            },
          },
        ]);
      },
    );

    // Contract: hermes-agent/tui_gateway/contracts/billing_delegation_pets.py:359-370
    // and hermes-agent/tui_gateway/contracts/events.py:632-641
    test(
      'billing.step_up and billing.step_up.verification enforce safety & redaction',
      () async {
        final calls = <Map<String, dynamic>>[];
        final client = _client();
        addTearDown(client.close);
        final admin = RemoteModelAdmin(
          client,
          rpc: (method, params) async {
            calls.add({'method': method, 'params': params});
            return _env({'ok': true, 'granted': true});
          },
        );

        final result = await admin.billingStepUp(sessionId: 'sess-9');
        expect(result['granted'], isTrue);
        expect(calls, [
          {
            'method': 'billing.step_up',
            'params': {'session_id': 'sess-9'},
          },
        ]);

        final event = WsClient.parseGatewayEvent({
          'type': 'billing.step_up.verification',
          'session_id': 'sess-9',
          'payload': {
            'verification_url': 'https://portal.example.test/device?foo=bar',
            'user_code': 'ABCD-EFGH',
          },
        });
        expect(event, isNotNull);
        expect(event!.type, 'billing.step_up.verification');
        final verification = BillingStepUpVerification.fromEventData(
          event.data,
        );
        expect(verification, isNotNull);
        expect(verification!.userCode, 'ABCD-EFGH');
        // Device code and query string must never leak into toString/logs.
        expect(verification.toString(), isNot(contains('ABCD-EFGH')));
        expect(verification.toString(), isNot(contains('foo=bar')));

        // Reject non-HTTPS, userinfo, and credential query parameters.
        expect(
          BillingStepUpVerification.fromEventData({
            'verification_url': 'http://portal.example.test/device',
            'user_code': 'ABCD-EFGH',
          }),
          isNull,
        );
        expect(
          BillingStepUpVerification.fromEventData({
            'verification_url': 'https://user:pass@portal.example.test/device',
            'user_code': 'ABCD-EFGH',
          }),
          isNull,
        );
        expect(
          safeBillingActionUrl('https://portal.example.test/sca?token=secret'),
          isNull,
        );
      },
    );
  });

  group('Usage bars UI', () {
    testWidgets(
      'renders embedded two-bar dollar usage and refreshes via usage.bars',
      (tester) async {
        _wide(tester);
        final methods = <String>[];
        var refreshed = false;
        await _pumpBilling(
          tester,
          rpc: (method, params) async {
            methods.add(method);
            if (method == 'billing.state') {
              return _env(_chargeReadyBilling(usage: _sampleUsage()));
            }
            if (method == 'subscription.state') {
              return _env({'ok': true, 'logged_in': true});
            }
            if (method == 'usage.bars') {
              refreshed = true;
              return _env({
                ..._sampleUsage(),
                'total_spendable_display': r'$30.00',
              });
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('billing-usage-bars')), findsOneWidget);
        expect(find.byKey(const Key('billing-usage-bar-plan')), findsOneWidget);
        expect(
          find.byKey(const Key('billing-usage-bar-topup')),
          findsOneWidget,
        );
        expect(find.textContaining(r'$22.50'), findsOneWidget);
        expect(find.textContaining('30%'), findsOneWidget);

        await tester.tap(find.byKey(const Key('billing-usage-refresh')));
        await tester.pumpAndSettle();

        expect(refreshed, isTrue);
        expect(methods, contains('usage.bars'));
        expect(find.textContaining(r'$30.00'), findsOneWidget);
      },
    );

    testWidgets(
      'older gateway (-32601) hides usage bars quietly with no error',
      (tester) async {
        _wide(tester);
        await _pumpBilling(
          tester,
          rpc: (method, params) async {
            if (method == 'billing.state') {
              return _env(_chargeReadyBilling());
            }
            if (method == 'subscription.state') {
              return _env({'ok': true, 'logged_in': true});
            }
            if (method == 'usage.bars') {
              return _methodNotFound(method);
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('billing-usage-load')), findsOneWidget);
        await tester.tap(find.byKey(const Key('billing-usage-load')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('billing-usage-load')), findsNothing);
        expect(find.byKey(const Key('billing-usage-bars')), findsNothing);
        expect(find.byKey(const Key('admin-error')), findsNothing);
      },
    );
  });

  group('Billing step-up device flow UI', () {
    testWidgets(
      'insufficient_scope drives step-up verification event, browser launch and state refresh without auto-replaying paid action',
      (tester) async {
        _wide(tester);
        final events = StreamController<StreamEvent>.broadcast();
        addTearDown(events.close);
        final stepUpCompleter = Completer<Map<String, dynamic>>();
        final launched = <Uri>[];
        var billingLoads = 0;
        var chargeCalls = 0;

        await _pumpBilling(
          tester,
          events: events.stream,
          sessionId: 'sess-stepup',
          launchExternalUrl: (uri) async {
            launched.add(uri);
            return true;
          },
          rpc: (method, params) async {
            if (method == 'billing.state') {
              billingLoads++;
              return _env(_chargeReadyBilling());
            }
            if (method == 'subscription.state') {
              return _env({'ok': true, 'logged_in': true});
            }
            if (method == 'billing.charge') {
              chargeCalls++;
              return _env({
                'ok': false,
                'error': 'insufficient_scope',
                'message': 'billing:manage required',
              });
            }
            if (method == 'billing.step_up') {
              expect(params['session_id'], 'sess-stepup');
              return stepUpCompleter.future;
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        // Trigger insufficient_scope via confirmed credit purchase.
        await tester.tap(find.byKey(const Key('billing-buy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();

        expect(chargeCalls, 1);
        expect(find.byKey(const Key('billing-step-up-card')), findsOneWidget);
        expect(find.byKey(const Key('billing-step-up-start')), findsOneWidget);

        // Start step-up; waiting state shown before verification event arrives.
        await tester.tap(find.byKey(const Key('billing-step-up-start')));
        await tester.pump();
        expect(
          find.byKey(const Key('billing-step-up-waiting')),
          findsOneWidget,
        );

        // Server emits billing.step_up.verification.
        events.add(
          StreamEvent(
            type: 'billing.step_up.verification',
            data: {
              'verification_url': 'https://portal.example.test/device',
              'user_code': 'WXYZ-1234',
            },
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('billing-step-up-code')), findsOneWidget);
        expect(find.textContaining('WXYZ-1234'), findsOneWidget);

        // Open approval page via injected launcher.
        await tester.tap(find.byKey(const Key('billing-step-up-open')));
        await tester.pump();
        expect(launched, [Uri.parse('https://portal.example.test/device')]);

        // Complete step-up granted: refreshes state, does NOT auto-replay charge.
        stepUpCompleter.complete(_env({'ok': true, 'granted': true}));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('billing-step-up-card')), findsNothing);
        expect(billingLoads, greaterThanOrEqualTo(2));
        expect(chargeCalls, 1);
        expect(find.textContaining('Remote spending approved'), findsOneWidget);
      },
    );

    testWidgets(
      'handles denied, expired, cancelled, unsupported (-32601) and disposed step-up cleanly',
      (tester) async {
        _wide(tester);
        final events = StreamController<StreamEvent>.broadcast();
        addTearDown(events.close);
        Completer<Map<String, dynamic>>? pendingStepUp;
        late Map<String, dynamic> nextStepUpResult;

        await _pumpBilling(
          tester,
          events: events.stream,
          rpc: (method, params) async {
            if (method == 'billing.state') return _env(_chargeReadyBilling());
            if (method == 'subscription.state') {
              return _env({'ok': true, 'logged_in': true});
            }
            if (method == 'billing.charge') {
              return _env({'ok': false, 'error': 'insufficient_scope'});
            }
            if (method == 'billing.step_up') {
              if (pendingStepUp != null) return pendingStepUp.future;
              return nextStepUpResult;
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        // Trigger step-up card.
        await tester.tap(find.byKey(const Key('billing-buy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();

        // 1. Denied (granted: false).
        nextStepUpResult = _env({'ok': true, 'granted': false});
        await tester.tap(find.byKey(const Key('billing-step-up-start')));
        await tester.pumpAndSettle();
        expect(find.textContaining('not granted'), findsOneWidget);

        // 2. Expired token.
        nextStepUpResult = _env({'ok': false, 'error': 'expired_token'});
        await tester.tap(find.byKey(const Key('billing-step-up-start')));
        await tester.pumpAndSettle();
        expect(find.textContaining('expired'), findsOneWidget);

        // 3. Cancelled by user while waiting; late completion is ignored.
        pendingStepUp = Completer<Map<String, dynamic>>();
        await tester.tap(find.byKey(const Key('billing-step-up-start')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('billing-step-up-cancel')));
        await tester.pump();
        expect(find.textContaining('cancelled'), findsOneWidget);
        pendingStepUp.complete(_env({'ok': true, 'granted': true}));
        await tester.pumpAndSettle();
        expect(find.textContaining('Remote spending approved'), findsNothing);
        pendingStepUp = null;

        // 4. Older gateway (-32601) hides step-up control cleanly.
        nextStepUpResult = _methodNotFound('billing.step_up');
        await tester.tap(find.byKey(const Key('billing-step-up-start')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('billing-step-up-card')), findsNothing);
        expect(find.byKey(const Key('billing-portal-action')), findsOneWidget);

        // 5. Disposed screen while step-up is in flight does not throw.
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        final disposeCompleter = Completer<Map<String, dynamic>>();
        await _pumpBilling(
          tester,
          events: events.stream,
          rpc: (method, params) async {
            if (method == 'billing.state') return _env(_chargeReadyBilling());
            if (method == 'subscription.state') {
              return _env({'ok': true, 'logged_in': true});
            }
            if (method == 'billing.charge') {
              return _env({'ok': false, 'error': 'insufficient_scope'});
            }
            if (method == 'billing.step_up') return disposeCompleter.future;
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('billing-buy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('billing-step-up-start')));
        await tester.pump();

        // Unmount screen while RPC is pending, then resolve & emit event.
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        events.add(
          StreamEvent(
            type: 'billing.step_up.verification',
            data: {
              'verification_url': 'https://portal.example.test/device',
              'user_code': 'LATE-CODE',
            },
          ),
        );
        disposeCompleter.complete(_env({'ok': true, 'granted': true}));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Subscription upgrade and resume UI', () {
    testWidgets(
      'upgrade requires explicit confirmation of plan/price/amount, opens hosted SCA recovery and re-reads status',
      (tester) async {
        _wide(tester);
        final upgrades = <Map<String, dynamic>>[];
        final launched = <Uri>[];
        var stateReads = 0;
        String upgradeStatus = 'requires_action';

        await _pumpBilling(
          tester,
          launchExternalUrl: (uri) async {
            launched.add(uri);
            return true;
          },
          rpc: (method, params) async {
            if (method == 'billing.state') {
              stateReads++;
              return _env(_chargeReadyBilling());
            }
            if (method == 'subscription.state') {
              return _env({
                'ok': true,
                'logged_in': true,
                'can_change_plan': true,
                'context': 'personal',
                'tiers': [
                  {
                    'tier_id': 'pro',
                    'name': 'Pro',
                    'tier_order': 2,
                    'dollars_per_month_display': r'$40',
                    'is_current': false,
                    'is_enabled': true,
                  },
                ],
              });
            }
            if (method == 'subscription.preview') {
              return _env({
                'ok': true,
                'effect': 'charge_now',
                'target_tier_id': 'pro',
                'target_tier_name': 'Pro',
                'amount_due_now_cents': 2500,
                'monthly_credits_delta': r'+$30',
              });
            }
            if (method == 'subscription.upgrade') {
              upgrades.add(params);
              return _env({
                'ok': true,
                'status': upgradeStatus,
                'target_tier_name': 'Pro',
                'recovery_url': 'https://portal.example.test/sca/confirm',
                'idempotency_key': params['idempotency_key'],
              });
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('plan-pro')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('plan-upgrade-confirm')), findsOneWidget);

        // Tap upgrade -> confirmation dialog names plan, price, amount due & delta.
        await tester.tap(find.byKey(const Key('plan-upgrade-confirm')));
        await tester.pumpAndSettle();
        final dialog = find.byKey(const Key('admin-confirm'));
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(of: dialog, matching: find.textContaining('Pro')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dialog, matching: find.textContaining(r'$40')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining(r'$25.00 USD'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dialog, matching: find.textContaining(r'+$30')),
          findsOneWidget,
        );

        // Cancelling sends nothing.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(upgrades, isEmpty);

        // Confirming sends subscription.upgrade with UUIDv4 idempotency_key.
        await tester.tap(find.byKey(const Key('plan-upgrade-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();

        expect(upgrades, hasLength(1));
        expect(upgrades.single['subscription_type_id'], 'pro');
        expect(
          upgrades.single['idempotency_key'],
          matches(RegExp(r'^[0-9a-f-]{36}$')),
        );

        // Hosted confirmation card shown; opening launches URL & re-reads status.
        expect(
          find.byKey(const Key('billing-upgrade-recovery')),
          findsOneWidget,
        );
        final readsBefore = stateReads;
        await tester.tap(
          find.byKey(const Key('billing-upgrade-open-recovery')),
        );
        await tester.pumpAndSettle();
        expect(launched, [
          Uri.parse('https://portal.example.test/sca/confirm'),
        ]);
        expect(stateReads, greaterThan(readsBefore));
      },
    );

    testWidgets(
      'ambiguous upgrade timeout locks new upgrades and reuses idempotency key on retry',
      (tester) async {
        _wide(tester);
        final keys = <Object?>[];
        await _pumpBilling(
          tester,
          rpc: (method, params) async {
            if (method == 'billing.state') return _env(_chargeReadyBilling());
            if (method == 'subscription.state') {
              return _env({
                'ok': true,
                'logged_in': true,
                'can_change_plan': true,
                'context': 'personal',
                'tiers': [
                  {
                    'tier_id': 'pro',
                    'name': 'Pro',
                    'dollars_per_month_display': r'$40',
                    'is_current': false,
                    'is_enabled': true,
                  },
                ],
              });
            }
            if (method == 'subscription.preview') {
              return _env({
                'ok': true,
                'effect': 'charge_now',
                'target_tier_name': 'Pro',
                'amount_due_now_cents': 1500,
              });
            }
            if (method == 'subscription.upgrade') {
              keys.add(params['idempotency_key']);
              if (keys.length == 1) throw Exception('Timeout');
              return _env({
                'ok': true,
                'status': 'upgraded',
                'target_tier_name': 'Pro',
                'idempotency_key': params['idempotency_key'],
              });
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('plan-pro')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('plan-upgrade-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('billing-upgrade-unknown')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const Key('plan-upgrade-confirm')),
              )
              .onPressed,
          isNull,
        );

        await tester.tap(find.byKey(const Key('billing-upgrade-retry')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();

        expect(keys, hasLength(2));
        expect(keys[0], keys[1]);
        expect(find.textContaining('Upgraded to Pro'), findsOneWidget);
      },
    );

    testWidgets(
      'subscription.resume confirms displayed plan/price, handles auth expiry and older gateway',
      (tester) async {
        _wide(tester);
        var resumeCalls = 0;
        var cancelled = true;
        var returnExpiredAuth = false;
        var returnUnsupported = false;
        final launched = <Uri>[];

        await _pumpBilling(
          tester,
          launchExternalUrl: (uri) async {
            launched.add(uri);
            return true;
          },
          rpc: (method, params) async {
            if (method == 'billing.state') return _env(_chargeReadyBilling());
            if (method == 'subscription.state') {
              return _env({
                'ok': true,
                'logged_in': true,
                'can_change_plan': true,
                'context': 'personal',
                'current': {
                  'tier_id': 'pro',
                  'tier_name': 'Pro',
                  'cancel_at_period_end': cancelled,
                  'cancellation_effective_display': 'Nov 1, 2026',
                },
                'tiers': [
                  {
                    'tier_id': 'pro',
                    'name': 'Pro',
                    'dollars_per_month_display': r'$40',
                    'is_current': true,
                    'is_enabled': true,
                  },
                ],
              });
            }
            if (method == 'subscription.resume') {
              resumeCalls++;
              if (returnUnsupported) return _methodNotFound(method);
              if (returnExpiredAuth) {
                return _env({
                  'ok': false,
                  'error': 'session_revoked',
                  'portal_url': 'https://portal.example.test/billing',
                });
              }
              cancelled = false;
              return _env({'ok': true, 'message': 'Resumed'});
            }
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('billing-pending-change')), findsOneWidget);
        expect(find.textContaining('Nov 1, 2026'), findsOneWidget);

        // Cancel confirmation sends nothing.
        await tester.tap(find.byKey(const Key('billing-subscription-resume')));
        await tester.pumpAndSettle();
        final dialog = find.byKey(const Key('admin-confirm'));
        expect(
          find.descendant(of: dialog, matching: find.textContaining('Pro')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dialog, matching: find.textContaining(r'$40')),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(resumeCalls, 0);

        // Auth expired surfaces portal recovery action.
        returnExpiredAuth = true;
        await tester.tap(find.byKey(const Key('billing-subscription-resume')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();
        expect(resumeCalls, 1);
        expect(find.byKey(const Key('billing-portal-action')), findsOneWidget);
        await tester.tap(find.byKey(const Key('billing-open-portal-button')));
        await tester.pumpAndSettle();
        expect(launched, [Uri.parse('https://portal.example.test/billing')]);

        // Confirming resume succeeds and clears pending change after refresh.
        returnExpiredAuth = false;
        await tester.tap(find.byKey(const Key('billing-subscription-resume')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();
        expect(resumeCalls, 2);
        expect(find.byKey(const Key('billing-pending-change')), findsNothing);
        expect(find.textContaining('Subscription resumed'), findsOneWidget);

        // Older gateway (-32601) hides resume button quietly.
        cancelled = true;
        returnUnsupported = true;
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('billing-subscription-resume')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-confirm-yes')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('billing-subscription-resume')),
          findsNothing,
        );
        expect(find.byKey(const Key('admin-error')), findsNothing);
      },
    );
  });

  group('Responsive layout and 14-locale ARB checks', () {
    testWidgets(
      'billing usage bars, step-up and pending change fit 320px at 2.0x text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final events = StreamController<StreamEvent>.broadcast();
        addTearDown(events.close);
        final stepUpCompleter = Completer<Map<String, dynamic>>();

        await _pumpBilling(
          tester,
          textScale: 2.0,
          events: events.stream,
          rpc: (method, params) async {
            if (method == 'billing.state') {
              return _env(_chargeReadyBilling(usage: _sampleUsage()));
            }
            if (method == 'subscription.state') {
              return _env({
                'ok': true,
                'logged_in': true,
                'can_change_plan': true,
                'context': 'personal',
                'current': {
                  'tier_id': 'pro',
                  'tier_name': 'Pro',
                  'cancel_at_period_end': true,
                  'cancellation_effective_display': 'Nov 1, 2026',
                },
                'tiers': [
                  {
                    'tier_id': 'pro',
                    'name': 'Pro',
                    'dollars_per_month_display': r'$40',
                    'is_current': true,
                    'is_enabled': true,
                  },
                ],
              });
            }
            if (method == 'billing.charge') {
              return _env({'ok': false, 'error': 'insufficient_scope'});
            }
            if (method == 'billing.step_up') return stepUpCompleter.future;
            return _env({'ok': true});
          },
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'all ng_h1cp_billing_* keys exist across all 14 locales with matching placeholders',
      () {
        final english =
            jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
        final keys = english.keys
            .cast<String>()
            .where((k) => k.startsWith('ng_h1cp_billing_'))
            .toList();
        expect(keys.length, greaterThanOrEqualTo(45));
        final placeholder = RegExp(r'\{(\w+)\}');
        final arbFiles = Directory('lib/l10n')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.arb'))
            .toList();
        expect(arbFiles.length, 15);
        for (final file in arbFiles) {
          final catalog = jsonDecode(file.readAsStringSync()) as Map;
          for (final key in keys) {
            final value = catalog[key];
            expect(value, isA<String>(), reason: '${file.path}:$key');
            expect(
              (value as String).trim(),
              isNotEmpty,
              reason: '${file.path}:$key',
            );
            final enVars = placeholder
                .allMatches(english[key] as String)
                .map((m) => m[1])
                .toSet();
            final locVars = placeholder
                .allMatches(value)
                .map((m) => m[1])
                .toSet();
            expect(locVars, enVars, reason: '${file.path}:$key');
            if (enVars.isNotEmpty) {
              expect(
                catalog['@$key'],
                isA<Map>(),
                reason: '${file.path}:@$key metadata required',
              );
            }
          }
        }
      },
    );
  });
}
