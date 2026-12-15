// A relay's entry for one delivery is a wire contract: the relay writes
// it, the docking station reads its head, the relay reads its learnt line
// back, and a checker reads it all. These pin its bytes, hold each reader
// to the lines it needs, and hold the head and the learnt line strict.
import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_format/is_logbook_format.dart' show Kind;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

final _entry = ObjectId.parse('a' * 64)!;
final _teams = RelayedEventSource.parse('teams')!;
final _receivedAt = DateTime.utc(2026, 12, 14, 12, 34, 56);
final _evidence = Uint8List.fromList(utf8.encode('{"type":"message"}'));
final _learnt = JsonObject.of({'author': 'teams:t/p'});

RelayedEvent _event([Uint8List? bytes]) => RelayedEvent(
  source: _teams,
  receivedAt: _receivedAt,
  bytes: bytes ?? _evidence,
);

(Kind, Uint8List) _written(
  Translations translations, {
  JsonObject? learnt,
  Uint8List? evidence,
}) => encodeRelayedDelivery(
  _event(evidence),
  translations: translations,
  learnt: learnt ?? _learnt,
);

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

/// A body of [head] and [learnt] as lines, then [_evidence].
Uint8List _body(String head, [String learnt = '{}']) =>
    Uint8List.fromList([...utf8.encode('$head\n$learnt\n'), ..._evidence]);

final _goodHead = jsonEncode(
  encodeDeliveryHead(_receivedAt, Translations.one(Translated(said))),
);

final _everyTranslation = Translations.of([
  for (final event in everyAddressedEvent) Translated(event),
  const NothingToAdmit(),
  const Unreadable(),
])!;

String _encoded(Translations translations) =>
    jsonEncode(encodeDeliveryHead(_receivedAt, translations));

/// The value [read] read; fails the test for any other outcome.
T _read<T>(ReadOfRelayedEntry<T>? read) => switch (read) {
  EntryRead(:final value) => value,
  _ => fail('expected the entry read, got $read'),
};

/// Matches an [EntryRefused] whose refusal's message contains [why].
Matcher _refusedWith(String why) => isA<EntryRefused<Object?>>().having(
  (r) => r.refusal.message,
  'refusal',
  contains(why),
);

void main() {
  test('a delivery is written as a head line, a learnt line, then the '
      'evidence as it came', () {
    final (kind, body) = _written(Translations.one(const NothingToAdmit()));
    expect(kind, Kind.parse('teams-event'));
    expect(
      body,
      _bytes(
        '{"headFormat":1,"receivedAt":"2026-12-14T12:34:56.000Z",'
        '"translations":["nothing-to-admit"]}\n'
        '{"author":"teams:t/p"}\n'
        '{"type":"message"}',
      ),
    );
  });

  test('each reader reads back what was written', () {
    final (kind, body) = _written(_everyTranslation);

    final translation = _read(RelayedTranslation.read(_entry, kind, body));
    expect(translation.entry, _entry);
    expect(translation.source, _teams);
    expect(translation.receivedAt, _receivedAt);
    expect(_encoded(translation.translations), _encoded(_everyTranslation));

    expect(readRelayedLearnt(kind, body), _learnt);

    final delivery = _read(RelayedDelivery.read(_entry, kind, body));
    expect(
      _encoded(delivery.translation.translations),
      _encoded(_everyTranslation),
    );
    expect(delivery.learnt, _learnt);
    expect(delivery.event.source, _teams);
    expect(delivery.event.receivedAt, _receivedAt);
    expect(delivery.event.bytes, _evidence);
  });

  test('evidence of any bytes reads back exactly, and the head and the '
      'learnt line read the same whatever it holds', () {
    for (final evidence in [
      Uint8List(0),
      _bytes('line one\nline two\n'),
      Uint8List.fromList([0xff, 0x0a, 0x00, 0x0a, 0xfe]),
      _bytes('{"receivedAt":"not a time"}\n{'),
    ]) {
      final (kind, body) = _written(
        Translations.one(Translated(said)),
        evidence: evidence,
      );
      expect(
        _read(RelayedDelivery.read(_entry, kind, body)).event.bytes,
        evidence,
        reason: '$evidence',
      );
      expect(
        _read(RelayedTranslation.read(_entry, kind, body)).receivedAt,
        _receivedAt,
      );
      expect(readRelayedLearnt(kind, body), _learnt);
    }
  });

  test('the evidence read back cannot be changed through the delivery', () {
    final (kind, body) = _written(Translations.one(const Unreadable()));
    final delivery = _read(RelayedDelivery.read(_entry, kind, body));
    expect(() => delivery.event.bytes[0] = 0, throwsUnsupportedError);
  });

  test('a learnt line text holding a line end is still one line', () {
    final (kind, body) = _written(
      Translations.one(const NothingToAdmit()),
      learnt: JsonObject.of({'name': 'two\nlines'}),
    );
    expect(readRelayedLearnt(kind, body), {'name': 'two\nlines'});
    expect(
      _read(RelayedDelivery.read(_entry, kind, body)).event.bytes,
      _evidence,
    );
  });

  test('the docking station reads the head without the learnt line or the '
      'evidence', () {
    final headOnly = _bytes('$_goodHead\n');
    expect(
      RelayedTranslation.read(_entry, _teams.kind, headOnly),
      isA<EntryRead<RelayedTranslation>>(),
    );
    expect(
      RelayedTranslation.read(_entry, _teams.kind, _body(_goodHead, '{')),
      isA<EntryRead<RelayedTranslation>>(),
    );
    expect(
      RelayedDelivery.read(_entry, _teams.kind, headOnly),
      _refusedWith('`learnt` is not one line'),
    );
  });

  test('a relay reads its learnt line without parsing the head', () {
    expect(readRelayedLearnt(_teams.kind, _body('not json', '{"a":1}')), {
      'a': 1,
    });
  });

  test('a kind that is no relayed delivery\'s is none of these', () {
    final body = _body(_goodHead);
    final kind = Kind.parse('event-admitted-to-mission')!;
    expect(RelayedTranslation.read(_entry, kind, body), isNull);
    expect(readRelayedLearnt(kind, body), isNull);
    expect(RelayedDelivery.read(_entry, kind, body), isNull);
  });

  test('a head that is not exactly what a relay writes is refused, naming '
      'the part', () {
    final good = JsonObject.decode(_goodHead);
    final translated = encodeTranslatedEvent(said);
    String head(JsonObject json) => jsonEncode(json);
    final bad = <String, String>{
      head(good.withFields({'extra': 1})): '`head` is not exactly',
      head(good.without({'receivedAt'})): '`head` is not exactly',
      head(good.without({'translations'})): '`head` is not exactly',
      head(good.withFields({'receivedAt': 'yesterday'})):
          '`receivedAt` is not a time',
      head(good.withFields({'receivedAt': '2026-12-14T12:34:56'})):
          '`receivedAt` is not a time',
      head(good.withFields({'receivedAt': 1})): '`receivedAt` is not a time',
      head(good.withFields({'translations': <Object?>[]})):
          '`translations` is not a list of one or more',
      head(good.withFields({'translations': translated})):
          '`translations` is not a list of one or more',
      head(
        good.withFields({
          'translations': ['found-nothing'],
        }),
      ): '`translations` is not translated events',
      head(
        good.withFields({
          'translations': [null],
        }),
      ): '`translations` is not translated events',
      head(
        good.withFields({
          'translations': [
            translated.withFields({'case': 'x'}),
          ],
        }),
      ): '`case` is not a translated event',
      // Pretty-printed, so its first line is only `{`.
      const JsonEncoder.withIndent(' ').convert(good):
          '`head` is not one line holding a JSON object',
      '[]': '`head` is not one line holding a JSON object',
      '"$_goodHead"': '`head` is not one line holding a JSON object',
      '$_goodHead $_goodHead': '`head` is not one line holding a JSON object',
      _goodHead.replaceFirst('{', '{"receivedAt":"x",'):
          '`head` is not one line holding a JSON object',
    };
    for (final MapEntry(key: text, value: why) in bad.entries) {
      for (final read in [
        (Uint8List body) => RelayedTranslation.read(_entry, _teams.kind, body),
        (Uint8List body) => RelayedDelivery.read(_entry, _teams.kind, body),
      ]) {
        expect(read(_body(text)), _refusedWith(why), reason: text);
      }
    }
    expect(
      RelayedTranslation.read(_entry, _teams.kind, _bytes(_goodHead)),
      _refusedWith('`head`'),
      reason: 'a head with no line end',
    );
    expect(
      RelayedTranslation.read(
        _entry,
        _teams.kind,
        Uint8List.fromList([0xff, 0x0a]),
      ),
      _refusedWith('`head`'),
      reason: 'a head that is not UTF-8',
    );
  });

  test('a learnt line that is not one JSON object is refused', () {
    for (final learnt in [
      '[]',
      '1',
      '"learnt"',
      '{',
      '{"a":1,"a":1}',
      '{} {}',
    ]) {
      const why = '`learnt` is not one line holding a JSON object';
      expect(
        () => readRelayedLearnt(_teams.kind, _body(_goodHead, learnt)),
        throwsA(
          isA<RefusalHoldingNoSentText>().having(
            (r) => r.message,
            'message',
            contains(why),
          ),
        ),
        reason: learnt,
      );
      expect(
        RelayedDelivery.read(_entry, _teams.kind, _body(_goodHead, learnt)),
        _refusedWith(why),
        reason: learnt,
      );
    }
    expect(
      () => readRelayedLearnt(_teams.kind, _bytes('$_goodHead\n{}')),
      throwsA(isA<RefusalHoldingNoSentText>()),
      reason: 'a learnt line with no line end',
    );
  });

  test('a delivery has one or more translations', () {
    expect(Translations.of(const []), isNull);
    expect(
      Translations.of(const [NothingToAdmit(), Unreadable()])!.items,
      hasLength(2),
    );
    expect(
      () =>
          Translations.one(const Unreadable()).items
              .add(const NothingToAdmit()),
      throwsUnsupportedError,
    );
  });
}
