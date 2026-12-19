// /queue retries reuse one submission id per unchanged draft, so a retry
// after a lost reply cannot admit the same prompt twice.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/queue_command.dart';

void main() {
  group('NgQueueSubmissionIds', () {
    late int minted;
    late NgQueueSubmissionIds ids;

    setUp(() {
      minted = 0;
      ids = NgQueueSubmissionIds(newId: () => 'id-${++minted}');
    });

    test('a retry of the same unchanged draft reuses the submission id', () {
      final first = ids.idFor('chat-1', 'summarise the report');
      // The reply was lost: nothing is settled, the user sends again.
      final retry = ids.idFor('chat-1', 'summarise the report');
      expect(retry, first);
      expect(minted, 1);
    });

    test('an edited draft or another chat gets a new id', () {
      final first = ids.idFor('chat-1', 'summarise the report');
      expect(ids.idFor('chat-1', 'summarise the reports'), isNot(first));
      expect(ids.idFor('chat-2', 'summarise the reports'), isNot(first));
      expect(minted, 3);
    });

    test('a settled attempt is forgotten, so a deliberate resend is new', () {
      final first = ids.idFor('chat-1', 'hello');
      ids.settle('chat-1', 'hello');
      expect(ids.idFor('chat-1', 'hello'), isNot(first));
    });

    test('settling another draft keeps the pending id', () {
      final first = ids.idFor('chat-1', 'hello');
      ids.settle('chat-1', 'other');
      expect(ids.idFor('chat-1', 'hello'), first);
    });

    test('the default ids are distinct v4 UUIDs', () {
      final real = NgQueueSubmissionIds();
      final a = real.idFor('chat-1', 'a');
      real.settle('chat-1', 'a');
      final b = real.idFor('chat-1', 'a');
      expect(a, isNot(b));
      expect(a, matches(RegExp(r'^[0-9a-f-]{36}$')));
    });
  });

  group('isQueueDeliveryUnknown', () {
    test('a timeout or a dropped socket after the write is unknown', () {
      expect(isQueueDeliveryUnknown(TimeoutException('slow')), isTrue);
      expect(
        isQueueDeliveryUnknown(JsonRpcError('prompt.submit', 'Timeout')),
        isTrue,
      );
      expect(
        isQueueDeliveryUnknown(
          JsonRpcError('prompt.submit', 'closed', reason: 'connection_closed'),
        ),
        isTrue,
      );
      expect(
        isQueueDeliveryUnknown(
          const WorkspaceException(WorkspaceFailure.stale, socketGone: true),
        ),
        isTrue,
      );
    });

    test('a definite refusal is not unknown', () {
      expect(
        isQueueDeliveryUnknown(
          const WorkspaceException(WorkspaceFailure.unavailable),
        ),
        isFalse,
      );
      expect(
        isQueueDeliveryUnknown(JsonRpcError('prompt.submit', 'refused')),
        isFalse,
      );
      expect(isQueueDeliveryUnknown(const NgQueueCommandError('x')), isFalse);
    });
  });

  test('NgQueueCommandError shows only its message', () {
    const error = NgQueueCommandError('Type /queue followed by the message.');
    expect(error.toString(), 'Type /queue followed by the message.');
    expect(error.toString(), isNot(startsWith('Bad state')));
  });
}
