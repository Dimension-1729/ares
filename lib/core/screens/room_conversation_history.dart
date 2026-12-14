import '../services/remote_workspace.dart';

typedef RoomLogReader = Future<RoomLog> Function(int? sinceSeq, int limit);

/// Starts near the newest events instead of repeatedly reading the first page.
/// Subsequent refreshes append from the last receipt sequence. Bounded reads,
/// strict cursor advancement and the owner gate prevent loops and late commits.
Future<RoomLog> readRoomConversation({
  required RoomLogReader read,
  required bool Function() isCurrent,
  List<RoomLogEvent> previous = const [],
}) async {
  var since = previous.isEmpty ? 0 : previous.last.seq;
  var page = await read(since, 60);
  if (!isCurrent()) throw StateError('Room reader superseded');
  if (previous.isEmpty && page.hasMore && page.latestSeq - page.cursor > 180) {
    since = page.latestSeq - 180;
    page = await read(since, 60);
    if (!isCurrent()) throw StateError('Room reader superseded');
  }
  final collected = <RoomLogEvent>[...previous, ...page.events];
  for (var count = 0; page.hasMore && count < 3; count++) {
    if (page.cursor <= since) throw StateError('Room cursor did not advance');
    since = page.cursor;
    page = await read(since, 60);
    if (!isCurrent()) throw StateError('Room reader superseded');
    collected.addAll(page.events);
  }
  final bySequence = <int, RoomLogEvent>{
    for (final event in collected) event.seq: event,
  };
  final events = bySequence.values.toList()
    ..sort((a, b) => a.seq.compareTo(b.seq));
  return RoomLog(
    events: List.unmodifiable(events),
    cursor: page.cursor,
    latestSeq: page.latestSeq,
    hasMore: page.hasMore,
  );
}
