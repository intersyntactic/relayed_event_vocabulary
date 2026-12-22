// A relay's entry for one delivery is a wire contract: the relay writes
// it, the docking station reads its head, and a checker reads it all.
// These pin its bytes, hold each reader to the part it needs, and hold the
// head strict.
import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show
        AddressInExternalSystem,
        KnownAuthor,
        PinName,
        PlatformName,
        PostEndpoint,
        Quote,
        SourceMessageId,
        UserSaid;
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show ActorId;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart' show Kind;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

final _entry = ObjectId.parse('a' * 64)!;
final _teams = RelayedEventSource.parse('teams')!;
final _receivedAt = DateTime.utc(2026, 12, 14, 12, 34, 56);
final _evidence = Uint8List.fromList(utf8.encode('{"type":"message"}'));

RelayedEvent _event([Uint8List? bytes]) => RelayedEvent(
  source: _teams,
  receivedAt: _receivedAt,
  bytes: bytes ?? _evidence,
);

(Kind, Uint8List) _written(Translations translations, {Uint8List? evidence}) =>
    encodeRelayedDelivery(_event(evidence), translations: translations);

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

/// A body of [head] as a line, then [_evidence].
Uint8List _body(String head) =>
    Uint8List.fromList([...utf8.encode('$head\n'), ..._evidence]);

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

/// [said] with each address given, and the rest as [said] has them.
MessageSaid _saidAt({
  AddressInExternalSystem? address,
  AddressInExternalSystem? containing,
  PostEndpoint? endpoint,
  ActorId? author,
  ActorId? addressedTo,
  ActorId? quoted,
}) => MessageSaid(
  addressInExternalSystem: address ?? said.addressInExternalSystem,
  containingAddress: containing ?? said.containingAddress,
  addressedTo: addressedTo ?? said.addressedTo,
  postEndpoint: endpoint ?? said.postEndpoint,
  key: said.key,
  node: UserSaid(
    author: author ?? said.node.author,
    source: said.node.source,
    text: said.node.text,
    quotes: Quote(
      source: SourceMessageId.parse('earlier|1')!,
      author: KnownAuthor(quoted ?? said.node.author),
    ),
  ),
  conversationKind: said.conversationKind,
  forTheAgent: said.forTheAgent,
  byAPerson: said.byAPerson,
);

final _slackAddress = AddressInExternalSystem.parse('slack:C1/1.2')!;
final _slackChannel = AddressInExternalSystem.parse('slack:C1')!;
final _slackPerson = ActorId.parse('slack:T1/U1')!;
final _slackBot = ActorId.parse('slack:T1/B1')!;
final _slackEndpoint = PostEndpoint.of(PlatformName.parse('slack')!, {
  PinName.parse('channel')!: 'C1',
})!;

/// Matches an [EntryRefused] whose refusal's message contains [why].
Matcher _refusedWith(String why) => isA<EntryRefused<Object?>>().having(
  (r) => r.refusal.message,
  'refusal',
  contains(why),
);

void main() {
  test('a delivery is written as a head line, then the evidence as it '
      'came', () {
    final (kind, body) = _written(Translations.one(const NothingToAdmit()));
    expect(kind, Kind.parse('teams-event'));
    expect(
      body,
      _bytes(
        '{"headFormat":4,"receivedAt":"2026-12-14T12:34:56.000Z",'
        '"translations":["nothing-to-admit"]}\n'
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

    final delivery = _read(RelayedDelivery.read(_entry, kind, body));
    expect(
      _encoded(delivery.translation.translations),
      _encoded(_everyTranslation),
    );
    expect(delivery.event.source, _teams);
    expect(delivery.event.receivedAt, _receivedAt);
    expect(delivery.event.bytes, _evidence);
  });

  test('evidence of any bytes reads back exactly, and the head reads the '
      'same whatever it holds', () {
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
    }
  });

  test('the evidence read back cannot be changed through the delivery', () {
    final (kind, body) = _written(Translations.one(const Unreadable()));
    final delivery = _read(RelayedDelivery.read(_entry, kind, body));
    expect(() => delivery.event.bytes[0] = 0, throwsUnsupportedError);
  });

  test('the docking station reads the head without the evidence', () {
    expect(
      RelayedTranslation.read(_entry, _teams.kind, _bytes('$_goodHead\n{')),
      isA<EntryRead<RelayedTranslation>>(),
    );
  });

  test('a head-only entry is a delivery with no evidence', () {
    final delivery = _read(
      RelayedDelivery.read(_entry, _teams.kind, _bytes('$_goodHead\n')),
    );
    expect(delivery.event.bytes, isEmpty);
  });

  test('a kind that is no relayed delivery\'s is none of these', () {
    final body = _body(_goodHead);
    final kind = Kind.parse('event-admitted-to-mission')!;
    expect(RelayedTranslation.read(_entry, kind, body), isNull);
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

  group('a relay vouches only for its own platform', () {
    test('a translation naming another platform\'s address or actor '
        'anywhere is refused', () {
      for (final event in [
        _saidAt(address: _slackAddress),
        _saidAt(containing: _slackChannel),
        _saidAt(endpoint: _slackEndpoint),
        _saidAt(author: _slackPerson),
        _saidAt(addressedTo: _slackBot),
        _saidAt(quoted: _slackPerson),
        ActorsJoinedAddress.of(
          addressInExternalSystem: joined.addressInExternalSystem,
          containingAddress: null,
          addressedTo: null,
          postEndpoint: null,
          from: joined.from,
          key: joined.key,
          joiners: [...joined.joiners, _slackPerson],
        )!,
      ]) {
        final (kind, body) = _written(
          Translations.of([Translated(said), Translated(event)])!,
        );
        expect(
          RelayedTranslation.read(_entry, kind, body),
          _refusedWith("the delivery's own platform"),
          reason: '$event',
        );
      }
    });

    test('the same translation from that platform\'s relay reads', () {
      final slack = RelayedEventSource.parse('slack')!;
      final (kind, body) = encodeRelayedDelivery(
        RelayedEvent(source: slack, receivedAt: _receivedAt, bytes: _evidence),
        translations: Translations.one(
          Translated(
            _saidAt(
              address: _slackAddress,
              containing: _slackChannel,
              endpoint: _slackEndpoint,
              author: _slackPerson,
              addressedTo: _slackBot,
              quoted: _slackPerson,
            ),
          ),
        ),
      );
      final read = _read(RelayedTranslation.read(_entry, kind, body));
      expect(read.source, slack);
      expect(read.source.platform, PlatformName.parse('slack'));
    });
  });
}
