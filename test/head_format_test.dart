// A delivery's head names its format, so a reader tells a head it can't
// read because it is broken from one a newer vocabulary wrote. These hold
// the reader to that, and pin what each format holds, so a change to the
// head that doesn't bump DeliveryHeadFormat fails here.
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

final _head = encodeDeliveryHead(
  DateTime.utc(2026, 12, 15),
  Translations.one(Translated(said)),
);

ReadOfRelayedEntry<RelayedTranslation>? _readHead(String head) =>
    RelayedTranslation.read(
      _entry,
      _kind,
      Uint8List.fromList(utf8.encode('$head\n{}\n')),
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

/// What a head in [DeliveryHeadFormat.written] can hold, as this package
/// writes it: its fields, its translation markers, each translated-event
/// case's key paths, and every field that takes a fixed set of values.
Map<String, Object?> _writtenShape() {
  final cases = <String, Set<String>>{};
  for (final event in everyAddressedEvent) {
    final json = encodeTranslatedEvent(event);
    (cases[json.string('case')] ??= {}).addAll(
      // A verdict's inputs are the person's own JSON, not the head's shape.
      _paths(jsonDecode(jsonEncode(json)))
          .where((path) => !path.startsWith('verdict.inputs.')),
    );
  }
  final markers = encodeDeliveryHead(
    DateTime.utc(2026),
    Translations.of(const [NothingToAdmit(), Unreadable()])!,
  ).raw('translations');
  List<String> sorted(Iterable<String> words) => [...words]..sort();
  return {
    'head': sorted(_head.keys),
    'markers': sorted([
      if (markers case final List<Object?> items)
        for (final item in items) '$item',
    ]),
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

/// What each head format holds. A test below fails when the written shape
/// differs from the newest one's: bump [DeliveryHeadFormat] and pin the new
/// shape here. Keep reading an older format only while relays of the
/// current logbook lifetime still write it.
const _shapes = <int, Map<String, Object?>>{3: _thirdFormat};

const _thirdFormat = <String, Object?>{
  "head": ["headFormat", "receivedAt", "translations"],
  "markers": ["nothing-to-admit", "unreadable"],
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
      "postEndpoint.addressPrefix",
      "postEndpoint.addressPrefix.origin",
      "postEndpoint.addressPrefix.pathPrefix",
      "postEndpoint.case",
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
      "postEndpoint.addressPrefix",
      "postEndpoint.addressPrefix.origin",
      "postEndpoint.addressPrefix.pathPrefix",
      "postEndpoint.case",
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
      "postEndpoint.addressPrefix",
      "postEndpoint.addressPrefix.origin",
      "postEndpoint.addressPrefix.pathPrefix",
      "postEndpoint.case",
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
      "postEndpoint.addressPrefix",
      "postEndpoint.addressPrefix.origin",
      "postEndpoint.addressPrefix.pathPrefix",
      "postEndpoint.case",
      "settings",
      "settings.account",
      "settings.effort",
      "settings.model",
    ],
    "shown-message-judged": [
      "addressInExternalSystem",
      "addressedTo",
      "case",
      "containingAddress",
      "from",
      "key",
      "postEndpoint",
      "postEndpoint.addressPrefix",
      "postEndpoint.addressPrefix.origin",
      "postEndpoint.addressPrefix.pathPrefix",
      "postEndpoint.case",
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
  test('what a head holds is pinned to its format', () {
    expect(
      DeliveryHeadFormat.written,
      DeliveryHeadFormat.values.last,
      reason: 'a relay writes the newest format this package reads',
    );
    expect(
      jsonEncode(_writtenShape()),
      jsonEncode(_shapes[DeliveryHeadFormat.written.number]),
      reason:
          'what a head may hold changed: bump DeliveryHeadFormat, keep '
          'reading the formats before it, and pin the new shape in _shapes',
    );
    expect(_shapes.keys, [
      for (final format in DeliveryHeadFormat.values) format.number,
    ]);
  });

  test('a head names the format it is written in', () {
    expect(_head.raw('headFormat'), DeliveryHeadFormat.written.number);
    expect(_readHead(jsonEncode(_head)), isA<EntryRead<RelayedTranslation>>());
  });

  test('a format spelt as a whole double reads as that format, as a web '
      'build reads every whole number', () {
    final written = DeliveryHeadFormat.written.number;
    expect(
      _readHead(
        jsonEncode(_head)
            .replaceFirst('"headFormat":$written', '"headFormat":$written.0'),
      ),
      isA<EntryRead<RelayedTranslation>>(),
    );
  });

  test('a head in a newer format is told apart from a broken one, whatever '
      'else it holds', () {
    final newest = DeliveryHeadFormat.values.last.number;
    for (final head in [
      _head.withFields({'headFormat': newest + 1}),
      _head.withFields({'headFormat': newest + 1, 'shape': 'anything'}),
      JsonObject.of({'headFormat': 99}),
    ]) {
      expect(
        _readHead(jsonEncode(head)),
        isA<EntryHeadNewerThanThisReads<RelayedTranslation>>()
            .having((n) => n.format, 'format', head.raw('headFormat'))
            .having((n) => n.newestThisReads, 'newestThisReads', newest),
        reason: '$head',
      );
      expect(
        RelayedDelivery.read(
          _entry,
          _kind,
          Uint8List.fromList(utf8.encode('${jsonEncode(head)}\n{}\n')),
        ),
        isA<EntryHeadNewerThanThisReads<RelayedDelivery>>(),
        reason: '$head',
      );
    }
  });

  test('a head with no format, one that is no format, or one from an '
      'earlier lifetime, is refused', () {
    for (final head in [
      _head.without({'headFormat'}),
      _head.withFields({'headFormat': 1}),
      _head.withFields({'headFormat': 2}),
      _head.withFields({'headFormat': '1'}),
      _head.withFields({'headFormat': 1.5}),
      _head.withFields({'headFormat': 0}),
      _head.withFields({'headFormat': -1}),
      _head.withFields({'headFormat': null}),
    ]) {
      expect(
        _readHead(jsonEncode(head)),
        isA<EntryRefused<RelayedTranslation>>().having(
          (r) => r.refusal.message,
          'refusal',
          contains('`headFormat` is not a head format'),
        ),
        reason: '$head',
      );
    }
  });
}
