// The docking station switches over what RelayedTranslation.read returns
// and catches nothing, so read must never throw, whatever an entry holds:
// anything wrong is an EntryRefused. Random bytes rarely get past the JSON
// parse, so this mutates real entries, at every depth, and their bytes.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart' show JsonObject;

import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

final _entry = ObjectId.parse('a' * 64)!;
final _kind = RelayedEventSource.parse('teams')!.kind;

/// Every entry a relay writes from the fixtures, as plain JSON.
final _entries = [
  for (final (_, body) in entriesOf(
    encodeRelayedTranslations(
      RelayedEvent(
        source: RelayedEventSource.parse('teams')!,
        bytes: Uint8List(0),
      ),
      Translations.of([
        for (final event in everyAddressedEvent) Translated(event),
      ])!,
    ),
  ))
    jsonDecode(jsonEncode(JsonObject.decode(utf8.decode(body)))),
];

const _strings = [
  '',
  'x',
  'teams:',
  'teams:t/p',
  '19:x;messageid=1|1',
  'a',
  '2026-12-15T00:00:00.000Z',
  'not-known',
  'UserSaid',
  'Edited',
  'ApprovedVerdict',
  'message-said',
  'nothing-to-admit',
  'high',
  'https://example.com',
  '/',
  '\u0000',
  '\u202e',
  'é',
];

Object? _anyValue(Random random, int depth) => switch (random.nextInt(
  depth > 2 ? 6 : 8,
)) {
  0 => null,
  1 => random.nextBool(),
  2 => [0, 1, -1, 1 << 53, 1.5, double.maxFinite][random.nextInt(6)],
  3 || 4 => _strings[random.nextInt(_strings.length)],
  5 => 'a' * random.nextInt(700),
  6 => [
    for (var i = random.nextInt(3); i > 0; i--) _anyValue(random, depth + 1),
  ],
  _ => {
    for (var i = random.nextInt(3); i > 0; i--)
      _strings[random.nextInt(_strings.length)]: _anyValue(random, depth + 1),
  },
};

/// [json] with one change somewhere inside it: a value replaced, a key
/// dropped, or a key added.
Object? _mutated(Random random, Object? json) {
  switch (json) {
    case final Map<String, Object?> map when map.isNotEmpty:
      final copy = {...map};
      final key = copy.keys.elementAt(random.nextInt(copy.length));
      switch (random.nextInt(4)) {
        case 0:
          copy[key] = _anyValue(random, 0);
        case 1:
          copy.remove(key);
        case 2:
          copy[_strings[random.nextInt(_strings.length)]] = _anyValue(
            random,
            0,
          );
        default:
          copy[key] = _mutated(random, copy[key]);
      }
      return copy;
    case final List<Object?> list when list.isNotEmpty:
      final copy = [...list];
      final i = random.nextInt(copy.length);
      switch (random.nextInt(3)) {
        case 0:
          copy[i] = _anyValue(random, 0);
        case 1:
          copy.removeAt(i);
        default:
          copy[i] = _mutated(random, copy[i]);
      }
      return copy;
    default:
      return _anyValue(random, 0);
  }
}

/// Reads [body] as an entry; fails the test, naming it as [what], if read
/// throws.
void _readsWithoutThrowing(Uint8List body, String what) {
  try {
    final read = RelayedTranslation.read(_entry, _kind, body);
    expect(read, isNotNull, reason: what);
  } on Object catch (thrown) {
    fail('read threw ${thrown.runtimeType} for $what');
  }
}

void main() {
  test('read never throws on an entry mutated at any depth', () {
    final random = Random(20261215);
    var refused = 0;
    for (var i = 0; i < 20000; i++) {
      var entry = _entries[random.nextInt(_entries.length)];
      for (var n = 1 + random.nextInt(3); n > 0; n--) {
        entry = _mutated(random, entry);
      }
      final text = jsonEncode(entry);
      final body = Uint8List.fromList(utf8.encode(text));
      _readsWithoutThrowing(body, text);
      if (RelayedTranslation.read(_entry, _kind, body) is EntryRefused) {
        refused++;
      }
    }
    // Most mutations break an entry; if none did, the mutator is broken.
    expect(refused, greaterThan(10000));
  });

  test('read never throws on an entry whose bytes are corrupted', () {
    final random = Random(1215);
    for (var i = 0; i < 20000; i++) {
      final bytes = <int>[
        ...utf8.encode(jsonEncode(_entries[random.nextInt(_entries.length)])),
      ];
      for (var n = 1 + random.nextInt(4); n > 0; n--) {
        final at = random.nextInt(bytes.length);
        switch (random.nextInt(3)) {
          case 0:
            bytes[at] = random.nextInt(256);
          case 1:
            bytes.removeAt(at);
          default:
            bytes.insert(at, random.nextInt(256));
        }
      }
      _readsWithoutThrowing(Uint8List.fromList(bytes), base64Encode(bytes));
    }
  });
}
