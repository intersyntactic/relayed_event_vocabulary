// A relay's entry for each translated event is a wire contract: the relay
// writes it and the docking station reads it. These pin its bytes, hold
// that a delivery's other items leave no entry and its bytes never reach
// the logbook, and hold the reader strict.
import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show
        AddressInExternalSystem,
        Edited,
        KnownAuthor,
        PinName,
        PlatformName,
        PostEndpoint,
        Quote,
        ReceivedText,
        SourceMessageId,
        UserSaid;
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show ActorId;
import 'package:is_content_id/is_content_id.dart' show ObjectId, sha256;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart' show Kind;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

final _entry = ObjectId.parse('a' * 64)!;
final _teams = RelayedEventSource.parse('teams')!;
final _delivered = Uint8List.fromList(utf8.encode('{"type":"message"}'));

/// The sha256 of [_delivered], as `shasum -a 256` prints it.
const _deliveredSha256 =
    '1cd04d809247aae0b9a332699a0f75bf75ab11ec13039bd3931a26f58fc9a805';

List<(Kind, Uint8List)> _written(
  Translations translations, {
  Uint8List? delivered,
}) => entriesOf(
  encodeRelayedTranslations(
    RelayedEvent(source: _teams, bytes: delivered ?? _delivered),
    translations,
  ),
);

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

final _good = JsonObject.decode(
  utf8.decode(_written(Translations.one(Translated(said))).single.$2),
);

/// The translation [read] read; fails the test for any other outcome.
RelayedTranslation _read(ReadOfRelayedTranslation? read) => switch (read) {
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
Matcher _refusedWith(String why) => isA<EntryRefused>().having(
  (r) => r.refusal.message,
  'refusal',
  contains(why),
);

void main() {
  test('a translated event is written as one JSON object naming the sha256 '
      'of the delivered bytes', () {
    final [(kind, body)] = _written(Translations.one(Translated(joined)));
    expect(kind, Kind.parse('teams-event'));
    expect(
      utf8.decode(body),
      '{"event":${jsonEncode(encodeTranslatedEvent(joined))},'
      '"relayedEventBytesSha256":"$_deliveredSha256","translationFormat":5}',
    );
  });

  test('the sha256 named is of the bytes the translator read', () {
    expect(
      RelayedEvent(source: _teams, bytes: _delivered).bytesSha256.bytes,
      sha256(_delivered),
    );
  });

  test('each translated item is one entry, in order, and nothing else of '
      'the delivery is recorded', () {
    final written = _written(
      Translations.of([
        const NothingToAdmit(),
        Translated(said),
        const Unreadable(),
        Translated(joined),
      ])!,
    );
    expect(
      [
        for (final (kind, body) in written)
          _read(RelayedTranslation.read(_entry, kind, body)).event.key,
      ],
      [said.key, joined.key],
    );
    final marked = _written(
      Translations.one(Translated(said)),
      delivered: _bytes('{"text":"DELIVERED-7f3a"}'),
    );
    expect(
      utf8.decode(marked.single.$2),
      isNot(contains('DELIVERED-7f3a')),
      reason: 'the delivered bytes never reach the logbook',
    );
    expect(
      _written(Translations.of(const [NothingToAdmit(), Unreadable()])!),
      isEmpty,
    );
  });

  test('the same delivery translated again writes the same bytes', () {
    final translations = Translations.of([
      for (final event in everyAddressedEvent) Translated(event),
    ])!;
    expect(_written(translations), [
      for (final (kind, body) in _written(translations))
        isA<(Kind, Uint8List)>()
            .having((w) => w.$1, 'kind', kind)
            .having((w) => w.$2, 'body', body),
    ]);
  });

  test('the reader reads back every translated event', () {
    for (final event in everyAddressedEvent) {
      final [(kind, body)] = _written(Translations.one(Translated(event)));
      final read = _read(RelayedTranslation.read(_entry, kind, body));
      expect(read.entry, _entry);
      expect(read.source, _teams);
      expect(read.relayedEventBytesSha256.hex, _deliveredSha256);
      expect(
        jsonEncode(encodeTranslatedEvent(read.event)),
        jsonEncode(encodeTranslatedEvent(event)),
      );
    }
  });

  test('a kind that is no relayed event\'s is none of these', () {
    expect(
      RelayedTranslation.read(
        _entry,
        Kind.parse('event-admitted-to-mission')!,
        _bytes(jsonEncode(_good)),
      ),
      isNull,
    );
  });

  test('an entry that is not exactly what a relay writes is refused, naming '
      'the part', () {
    final translated = encodeTranslatedEvent(said);
    final bad = <String, String>{
      jsonEncode(_good.withFields({'extra': 1})): '`entry` is not exactly',
      jsonEncode(_good.without({'event'})): '`entry` is not exactly',
      jsonEncode(_good.without({'relayedEventBytesSha256'})):
          '`entry` is not exactly',
      jsonEncode(_good.withFields({'receivedAt': '2026-12-14T00:00:00Z'})):
          '`entry` is not exactly',
      for (final hash in <Object?>[
        'A' * 64,
        'a' * 63,
        'a' * 65,
        'g' * 64,
        1,
        null,
      ])
        jsonEncode(_good.withFields({'relayedEventBytesSha256': hash})):
            '`relayedEventBytesSha256` is not a sha256',
      for (final event in <Object?>['message-said', null, <Object?>[]])
        jsonEncode(_good.withFields({'event': event})):
            '`event` is not a translated event',
      jsonEncode(
        _good.withFields({
          'event': translated.withFields({'case': 'x'}),
        }),
      ): '`case` is not a translated event',
      '[]': '`entry` is not one JSON object',
      '"x"': '`entry` is not one JSON object',
      '${jsonEncode(_good)} ${jsonEncode(_good)}':
          '`entry` is not one JSON object',
      jsonEncode(_good).replaceFirst('{', '{"translationFormat":5,'):
          '`entry` is not one JSON object',
    };
    for (final MapEntry(key: text, value: why) in bad.entries) {
      expect(
        RelayedTranslation.read(_entry, _teams.kind, _bytes(text)),
        _refusedWith(why),
        reason: text,
      );
    }
    expect(
      RelayedTranslation.read(_entry, _teams.kind, Uint8List.fromList([0xff])),
      _refusedWith('`entry`'),
      reason: 'an entry that is not UTF-8',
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
        'anywhere is refused, by the encoder and by the reader', () {
      for (final event in [
        _saidAt(address: _slackAddress),
        _saidAt(containing: _slackChannel),
        _saidAt(endpoint: _slackEndpoint),
        _saidAt(author: _slackPerson),
        _saidAt(addressedTo: _slackBot),
        _saidAt(quoted: _slackPerson),
        MessageChanged(
          addressInExternalSystem: said.addressInExternalSystem,
          containingAddress: said.containingAddress,
          addressedTo: said.addressedTo,
          postEndpoint: said.postEndpoint,
          from: said.from,
          key: said.key,
          message: SourceMessageId.parse('earlier|1')!,
          change: Edited(
            text: ReceivedText.withBadCharactersReplaced('hello'),
            quotes: Quote(
              source: SourceMessageId.parse('earlier|0')!,
              author: KnownAuthor(_slackPerson),
            ),
          ),
        ),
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
        expect(
          encodeRelayedTranslations(
            RelayedEvent(source: _teams, bytes: _delivered),
            Translations.of([Translated(said), Translated(event)])!,
          ),
          isA<TranslationNamesAnotherPlatform>().having(
            (r) => r.item,
            'item',
            1,
          ),
          reason: 'the encoder refuses it, so the relay finds its own bug',
        );
        final body = _bytes(
          jsonEncode(_good.withFields({'event': encodeTranslatedEvent(event)})),
        );
        expect(
          RelayedTranslation.read(_entry, _teams.kind, body),
          _refusedWith("the entry's own platform"),
          reason: 'and the reader refuses one written anyway: $event',
        );
      }
    });

    test('the same translation from that platform\'s relay reads', () {
      final slack = RelayedEventSource.parse('slack')!;
      final [(kind, body)] = entriesOf(
        encodeRelayedTranslations(
          RelayedEvent(source: slack, bytes: _delivered),
          Translations.one(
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
        ),
      );
      final read = _read(RelayedTranslation.read(_entry, kind, body));
      expect(read.source, slack);
      expect(read.source.platform, PlatformName.parse('slack'));
    });
  });
}
