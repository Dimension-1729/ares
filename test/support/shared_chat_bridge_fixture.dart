import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'strict_authority_server.dart';

// Exact bridge responses captured by tool/capture_shared_bridge_wire.py from
// reviewed core + isolated native daemon/local model, not invented DTO examples.
Map<String, dynamic> get bridgeWire =>
    jsonDecode(
          File(
            'test/fixtures/shared_chat_bridge_wire_v1.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;
Map<String, dynamic> bridgeFrame(String method, {int occurrence = 0}) =>
    ((bridgeWire['frames'] as List)
                .where((f) => f['method'] == method)
                .elementAt(occurrence)
            as Map)
        .cast<String, dynamic>();
Map<String, dynamic> bridgeResult(String method, {int occurrence = 0}) =>
    (bridgeFrame(method, occurrence: occurrence)['response']['result'] as Map)
        .cast<String, dynamic>();
Map<String, dynamic> bridgeCopy(Object value) =>
    (jsonDecode(jsonEncode(value)) as Map).cast<String, dynamic>();

class SharedBridgeFixture {
  late StrictAuthorityGateway server;
  late NextGenGateway gateway;
  late NgChatController chat;
  late ConnectionManager manager;
  bool enabled = true;
  bool published = false;
  bool waiting = false;
  bool held = false;
  bool paginate = false;
  static const opaqueCursor = 'opaque-fixture-only:keep/+?=verbatim';
  Map<String, dynamic> get currentJob => held
      ? {...queued, 'phase': 'held_user', 'revision': 1, 'change_seq': 2}
      : waiting
      ? queued
      : completed;
  bool incompatibleStage = false;
  bool incompatibleList = false;
  bool oldHost = false;
  bool denied = false;
  bool missingTarget = false;
  bool renderReplies = false;
  Completer<void>? stageGate, listGate;
  final gateReached = Completer<void>();
  String get source =>
      bridgeFrame('chat.bridge.stage')['params']['session_id'] as String;
  Map<String, dynamic> get completed =>
      bridgeCopy(bridgeResult('chat.bridge.get')['value']['job']);
  Map<String, dynamic> get queued =>
      bridgeCopy(bridgeResult('chat.bridge.stage')['value']['jobs'][0]);
  String get child => completed['child_session_id'] as String;
  Map<String, dynamic> get roster => {
    'profiles': [
      {'name': 'work'},
      if (!missingTarget)
        {'name': 'ops', 'model': 'ops-model', 'display_name': 'Operations'},
    ],
  };

  Future<void> start() async {
    server = await StrictAuthorityGateway.start(
      handler: (method, params) async {
        if (method.startsWith('chat.bridge.') && oldHost) {
          return {
            'error': {
              'code': -32601,
              'message': 'unknown_method',
              'data': {'reason': 'unknown_method'},
            },
          };
        }
        if (method.startsWith('chat.bridge.') && denied) {
          return {
            'error': {
              'code': 4001,
              'message': 'permission_denied',
              'data': {'reason': 'permission_denied'},
            },
          };
        }
        switch (method) {
          case 'prompt.submit':
            // Complete canonical admission shape; submission_id is NOT the admission_id.
            return {
              ...(server.standardAnswer(method, params)
                  as Map<String, dynamic>),
              'authority_epoch': 1,
            };
          case 'image.attach_bytes':
            return {
              'attached': true,
              'path': '/work/native-upload.png',
              'mime': 'image/png',
            };
          case 'profiles.list':
            return roster;
          case 'runtime.describe':
            return {
              'capabilities': [if (enabled) 'chat-bridge-v1'],
            };
          case 'session.resume':
            if (server.unknownSessions.contains(params['session_id'])) {
              return null;
            }
            final result = server.snapshot(params['session_id'] as String);
            (result['info'] as Map)['model'] = params['profile'] == 'ops'
                ? 'ops-model'
                : 'selected-main';
            return result;
          case 'chat.bridge.describe':
            final result = bridgeCopy(
              bridgeResult('chat.bridge.describe', occurrence: enabled ? 1 : 0),
            );
            return result;
          case 'chat.bridge.settings':
            enabled = params['enabled'] as bool;
            return {
              'protocol': 1,
              'value': {'enabled': enabled, 'targets': params['targets']},
            };
          case 'chat.bridge.stage':
            if (!gateReached.isCompleted) gateReached.complete();
            await stageGate?.future;
            published = true;
            return incompatibleStage
                ? {'protocol': 2, 'value': {}}
                : bridgeCopy(bridgeResult('chat.bridge.stage'));
          case 'chat.bridge.hold':
            if (params['expected_job_revision'] != currentJob['revision']) {
              return {
                'error': {
                  'code': 4001,
                  'message': 'revision_conflict',
                  'data': {'reason': 'revision_conflict'},
                },
              };
            }
            held = true;
            return {
              'protocol': 1,
              'value': {'job': currentJob},
            };
          case 'chat.bridge.list':
            await listGate?.future;
            if (paginate && published) {
              // Deliberately simulated opaque pagination, NOT a minted core cursor.
              return {
                'protocol': 1,
                'value': {
                  'jobs': params['cursor'] == null
                      ? [currentJob]
                      : [
                          {
                            ...queued,
                            'job_id': 'unit-older-job',
                            'submission_id': 'unit-older-submission',
                            'admission_id': 'unit-older-admission',
                            'phase': 'held_user',
                            'revision': 1,
                            'change_seq': 2,
                          },
                        ],
                  'next_cursor': params['cursor'] == null ? opaqueCursor : null,
                  'change_seq': 7,
                },
              };
            }
            return {
              'protocol': incompatibleList ? 2 : 1,
              'value': {
                'jobs': published ? [currentJob] : [],
                'next_cursor': null,
                'change_seq': published ? currentJob['change_seq'] : 0,
              },
            };
          case 'chat.bridge.get':
            return {
              'protocol': 1,
              'value': {'job': currentJob},
            };
          case 'chat.bridge.attachment':
            return bridgeCopy(
              (bridgeWire['frames'] as List).firstWhere(
                (f) =>
                    f['method'] == method &&
                    f['params']['attachment_id'] == params['attachment_id'],
              )['response']['result'],
            );
        }
        return null;
      },
      http: (request) {
        final parts = request.uri.pathSegments;
        if (parts.length >= 4 &&
            parts[1] == 'sessions' &&
            parts[3] == 'messages') {
          return (
            200,
            {
              'messages': parts[2] == source
                  ? [
                      {
                        'id': 1,
                        'role': 'user',
                        'content': 'BEFORE_PUBLIC_HISTORY',
                      },
                      {
                        'id': 2,
                        'role': 'assistant',
                        'content': 'Earlier public answer',
                      },
                      if (published)
                        {
                          'id': 3,
                          'role': 'user',
                          'content': '@ops TAGGED_CURRENT_REQUEST',
                          'display_metadata': {'submission_id': 'tagged'},
                        },
                      if (renderReplies && published)
                        {
                          'id': 4,
                          'role': 'assistant',
                          'content':
                              'Selected model reply stays in the main chat.',
                        },
                    ]
                  : renderReplies && parts[2] == child
                  ? [
                      {
                        'id': 1,
                        'role': 'assistant',
                        'content':
                            'Operations reply: this dedicated turn has its own shared snapshot.',
                      },
                    ]
                  : [],
            },
          );
        }
        return null;
      },
    );
    manager = ConnectionManager(await SharedPreferences.getInstance());
    await device();
  }

  Future<void> device() async {
    gateway = NextGenGateway(server.connection(profile: 'work'));
    gateway.start();
    await gateway.connected();
    chat = NgChatController(gateway, sessionId: source);
    await chat.open();
    chat.setSharedBotsVisible(true);
  }

  Future<void> closeDevice() async {
    if (!chat.isDisposed) chat.dispose();
    await chat.inlineBotShutdown;
    gateway.dispose();
  }

  Future<void> close() async {
    await closeDevice();
    await server.close();
  }

  void changed() => server.emit(
    'chat.bridge.changed',
    sessionId: source,
    payload: {'change_seq': 7},
    envelope: {'seq': 55, 'replay_epoch': 'strict-epoch'},
  );
  Widget view({Widget? childWidget}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: preferredSupportedLocales(),
    theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
    builder: (_, child) => NgLocalizationScope(child: child!),
    home: NgScope(
      connManager: manager,
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child:
          childWidget ??
          Scaffold(
            body: NgChatView(chat: chat, onOpenSidebar: () {}),
          ),
    ),
  );
}
