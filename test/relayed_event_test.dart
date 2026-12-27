// A relayed event's source is its entry's kind, never its body: the
// logbook's sender table lets one user write each kind, so that is what
// vouches for where an event came from.
import 'dart:typed_data';

import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart' show Kind;
import 'package:test/test.dart';

final _teams = RelayedEventSource.parse('teams')!;

void main() {
  test('a source records its events as <source>-event', () {
    expect(_teams.kind, Kind.parse('teams-event'));
    expect(RelayedEventSource.ofKind(Kind.parse('teams-event')!), _teams);
    expect(
      RelayedEventSource.ofKind(Kind.parse('slack-event')!),
      RelayedEventSource.parse('slack'),
    );
  });

  test('a kind that is no relay\'s names no source', () {
    for (final name in [
      'event',
      'arrived',
      '-event',
      'Teams-event',
      'event-admitted-to-mission',
      'trajectory-closed',
    ]) {
      expect(
        RelayedEventSource.ofKind(Kind.parse(name)!),
        isNull,
        reason: name,
      );
    }
    for (final s in [
      '',
      'Teams',
      '1teams',
      'teams event',
      'teams:x',
      'teams-',
      'teams--x',
      'a' * 33,
    ]) {
      expect(RelayedEventSource.parse(s), isNull, reason: s);
    }
  });

  test('a delivery as a translator reads it cannot be changed through '
      'it', () {
    final bytes = Uint8List.fromList([1, 2, 3]);
    final event = RelayedEvent(source: _teams, bytes: bytes);
    bytes[0] = 9;
    expect(event.bytes, [1, 2, 3]);
    expect(() => event.bytes[0] = 0, throwsUnsupportedError);
  });

  test('a delivered bytes sha256 reads back from its hex, and nothing else '
      'does', () {
    final hash = RelayedEvent(source: _teams, bytes: Uint8List(0)).bytesSha256;
    expect(
      hash.hex,
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(RelayedEventBytesSha256.parse(hash.hex), hash);
    for (final s in ['', 'A' * 64, 'a' * 63, 'sha256:${'a' * 64}']) {
      expect(RelayedEventBytesSha256.parse(s), isNull, reason: s);
    }
    expect(
      RelayedEventBytesSha256.parse(hash.hex),
      isNot(ObjectId.parse(hash.hex)),
      reason: 'a delivery\'s hash is no entry\'s id',
    );
  });
}
