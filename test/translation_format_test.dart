// A translation's entry names its format, so a reader tells an entry it
// can't read because it is broken from one a newer vocabulary wrote. These
// hold the reader to that, and pin what each format holds, so a change to
// the entry that doesn't bump TranslationFormat fails here.
import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show ConversationKind;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

final _entry = ObjectId.parse('a' * 64)!;
final _kind = RelayedEventSource.parse('teams')!.kind;

final _written = JsonObject.decode(
  utf8.decode(
    entriesOf(
      encodeRelayedTranslations(
        RelayedEvent(
          source: RelayedEventSource.parse('teams')!,
          bytes: Uint8List(0),
        ),
        Translations.one(Translated(said)),
      ),
    ).single.$2,
  ),
);

ReadOfRelayedTranslation? _readEntry(String entry) => RelayedTranslation.read(
  _entry,
  _kind,
  Uint8List.fromList(utf8.encode(entry)),
);

/// Every key path in [json], a list's items under `[]`.
Set<String> _paths(Object? json, [String at = '']) => switch (json) {
  final Map<String, Object?> map => {
    for (final MapEntry(:key, :value) in map.entries) ...{
      '$at$key',
      ..._paths(value, '$at$key.'),
    },
  },
  final List<Object?> list => {
    for (final item in list) ..._paths(item, '$at[].'),
  },
  _ => const {},
};

/// What an entry in [TranslationFormat.written] can hold, as this package
/// writes it: its fields, each translated-event case's key paths, and every
/// field that takes a fixed set of values.
Map<String, Object?> _writtenShape() {
  final cases = <String, Set<String>>{};
  for (final event in everyAddressedEvent) {
    final json = encodeTranslatedEvent(event);
    (cases[json.string('case')] ??= {}).addAll(
      // A verdict's inputs are the person's own JSON, not the entry's shape.
      _paths(jsonDecode(jsonEncode(json)))
          .where((path) => !path.startsWith('verdict.inputs.')),
    );
  }
  List<String> sorted(Iterable<String> words) => [...words]..sort();
  return {
    'entry': sorted(_written.keys),
    'cases': {
      for (final name in sorted(cases.keys)) name: sorted(cases[name]!),
    },
    'caseNames': sorted(TranslatedEventCase.values.map((c) => c.wire)),
    'conversationKind': sorted(ConversationKind.values.map((k) => k.wire)),
    'forTheAgent': sorted(WhetherForTheAgent.values.map((w) => w.wire)),
    'byAPerson': sorted(WhetherSaidByAPerson.values.map((w) => w.wire)),
    'how': sorted([
      for (final how in [
        const ChosenInDialog(),
        const ChosenFromMenuInMessage(),
        AcceptedProposal(proposal),
      ])
        switch (how.toJson()) {
          final String word => word,
          final Map<String, Object?> one => one.keys.single,
          _ => '$how',
        },
    ]),
    'nodeShapes': {
      for (final MapEntry(:key, :value) in translatedEventNodeShapes.entries)
        key: sorted(value),
    },
  };
}

/// What each translation format holds. A test below fails when the written
/// shape differs from the newest one's: bump [TranslationFormat] and pin the
/// new shape here. Keep reading an older format only while relays of the
/// current logbook lifetime still write it.
const _shapes = <int, Map<String, Object?>>{5: _fifthFormat};

const _fifthFormat = <String, Object?>{
  "entry": ["event", "relayedEventBytesSha256", "translationFormat"],
  "cases": {
    "actors-joined-address": [
      "addressInExternalSystem",
      "case",
      "from",
      "joiners",
      "key",
    ],
    "message-changed": [
      "addressInExternalSystem",
      "addressedTo",
      "case",
      "change",
      "change.shape",
      "change.text",
      "containingAddress",
      "from",
      "key",
      "message",
      "postEndpoint",
      "postEndpoint.pinned",
      "postEndpoint.pinned.conversation",
      "postEndpoint.pinned.serviceUrl",
      "postEndpoint.platform",
    ],
    "message-said": [
      "addressInExternalSystem",
      "addressedTo",
      "byAPerson",
      "case",
      "containingAddress",
      "conversationKind",
      "forTheAgent",
      "key",
      "node",
      "node.author",
      "node.shape",
      "node.source",
      "node.text",
      "postEndpoint",
      "postEndpoint.pinned",
      "postEndpoint.pinned.conversation",
      "postEndpoint.pinned.serviceUrl",
      "postEndpoint.platform",
    ],
    "person-asked-to-close-trajectory": [
      "addressInExternalSystem",
      "addressedTo",
      "case",
      "containingAddress",
      "from",
      "key",
      "message",
      "postEndpoint",
      "postEndpoint.pinned",
      "postEndpoint.pinned.conversation",
      "postEndpoint.pinned.serviceUrl",
      "postEndpoint.platform",
      "trajectory",
    ],
    "person-chose-call-settings": [
      "addressInExternalSystem",
      "addressedTo",
      "case",
      "containingAddress",
      "from",
      "how",
      "key",
      "on",
      "postEndpoint",
      "postEndpoint.pinned",
      "postEndpoint.pinned.conversation",
      "postEndpoint.pinned.serviceUrl",
      "postEndpoint.platform",
      "settings",
      "settings.account",
      "settings.effort",
      "settings.model",
    ],
    "shown-message-judged": [
      "addressInExternalSystem",
      "addressedTo",
      "approvalCardSecretSha256",
      "case",
      "containingAddress",
      "from",
      "key",
      "postEndpoint",
      "postEndpoint.pinned",
      "postEndpoint.pinned.conversation",
      "postEndpoint.pinned.serviceUrl",
      "postEndpoint.platform",
      "to",
      "verdict",
      "verdict.inputs",
      "verdict.shape",
    ],
  },
  "caseNames": [
    "actors-joined-address",
    "message-changed",
    "message-said",
    "person-asked-to-close-trajectory",
    "person-chose-call-settings",
    "shown-message-judged",
  ],
  "conversationKind": [
    "group-chat",
    "not-known",
    "one-to-one",
    "private-channel",
    "public-channel",
  ],
  "forTheAgent": [
    "every-message-here-is-for-the-agent",
    "mentions-the-agent",
    "not-for-the-agent",
    "not-known",
    "quotes-a-post-of-the-agents",
  ],
  "byAPerson": ["not-known", "said-by-a-bot", "said-by-a-person"],
  "how": ["accepted", "chosenFromMenuInMessage", "chosenInDialog"],
  "nodeShapes": {
    "node": ["UserSaid"],
    "change": ["Deleted", "Edited", "Restored"],
    "verdict": [
      "ApprovedVerdict",
      "HeldOffVerdict",
      "ProposedCorrectionVerdict",
    ],
  },
};

void main() {
  test('what an entry holds is pinned to its format', () {
    expect(
      TranslationFormat.written,
      TranslationFormat.values.last,
      reason: 'a relay writes the newest format this package reads',
    );
    expect(
      jsonEncode(_writtenShape()),
      jsonEncode(_shapes[TranslationFormat.written.number]),
      reason:
          'what an entry may hold changed: bump TranslationFormat, keep '
          'reading the formats before it, and pin the new shape in _shapes',
    );
    expect(_shapes.keys, [
      for (final format in TranslationFormat.values) format.number,
    ]);
  });

  test('an entry names the format it is written in', () {
    expect(_written.raw('translationFormat'), TranslationFormat.written.number);
    expect(_readEntry(jsonEncode(_written)), isA<EntryRead>());
  });

  test('a format spelt as a whole double reads as that format, as a web '
      'build reads every whole number', () {
    final written = TranslationFormat.written.number;
    expect(
      _readEntry(
        jsonEncode(_written).replaceFirst(
          '"translationFormat":$written',
          '"translationFormat":$written.0',
        ),
      ),
      isA<EntryRead>(),
    );
  });

  test('an entry in a newer format is told apart from a broken one, '
      'whatever else it holds', () {
    final newest = TranslationFormat.values.last.number;
    for (final entry in [
      _written.withFields({'translationFormat': newest + 1}),
      _written.withFields({'translationFormat': newest + 1, 'shape': 'any'}),
      JsonObject.of({'translationFormat': 99}),
    ]) {
      expect(
        _readEntry(jsonEncode(entry)),
        isA<EntryFormatNewerThanThisReads>()
            .having((n) => n.format, 'format', entry.raw('translationFormat'))
            .having((n) => n.newestThisReads, 'newestThisReads', newest),
        reason: '$entry',
      );
    }
  });

  test('an entry with no format, one that is no format, or one from an '
      'earlier lifetime, is refused', () {
    for (final entry in [
      _written.without({'translationFormat'}),
      for (final earlier in [1, 2, 3, 4])
        _written.withFields({'translationFormat': earlier}),
      _written.withFields({'translationFormat': '5'}),
      _written.withFields({'translationFormat': 1.5}),
      _written.withFields({'translationFormat': 0}),
      _written.withFields({'translationFormat': -1}),
      _written.withFields({'translationFormat': null}),
    ]) {
      expect(
        _readEntry(jsonEncode(entry)),
        isA<EntryRefused>().having(
          (r) => r.refusal.message,
          'refusal',
          contains('`translationFormat` is not a translation format'),
        ),
        reason: '$entry',
      );
    }
  });

  test('a delivery-head entry, the shape before this one, is refused', () {
    expect(
      _readEntry(
        '{"headFormat":4,"receivedAt":"2026-12-14T00:00:00.000Z",'
        '"translations":["nothing-to-admit"]}\n{}',
      ),
      isA<EntryRefused>(),
    );
  });
}
