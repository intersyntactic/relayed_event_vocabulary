// The translated event is a wire contract: a relay writes it and the
// docking station reads it, so these pin its field names and what it
// refuses.
import 'dart:convert';

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show ConversationKind, encodeReplyEndpoint;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:is_shapes/is_shapes.dart' show TrajectoryId;
import 'package:test/test.dart';

import 'translated_events.dart';

/// [event] written, sent as text, and read back.
AddressedEvent _readBack(AddressedEvent event) => decodeTranslatedEvent(
  JsonObject.decode(jsonEncode(encodeTranslatedEvent(event))),
);

MessageSaid _saidBack(MessageSaid event) =>
    _readBack(event) as MessageSaid; // cast-ok: a message-said decodes as one.

/// That [field] of [said] is refused when missing or any of [wrong].
void _refusedWhenMissingOr(String field, List<Object?> wrong) {
  final good = JsonObject.decode(jsonEncode(encodeTranslatedEvent(said)));
  test('a missing `$field` is refused', () {
    expect(
      () => decodeTranslatedEvent(good.without({field})),
      throwsA(isA<RefusalHoldingNoSentText>()),
    );
  });
  test('a `$field` it does not know is refused, not read as not known', () {
    for (final value in wrong) {
      expect(
        () => decodeTranslatedEvent(good.withFields({field: value})),
        throwsA(isA<RefusalHoldingNoSentText>()),
        reason: '$value',
      );
    }
  });
}

const _conversationEndpointField =
    '"conversationEndpoint":{"case":"under-web-address","addressPrefix":'
    '{"origin":"https://smba.trafficmanager.net",'
    '"pathPrefix":"/amer/v3/conversations/19:x/activities/"}}';

void main() {
  group('the kind of conversation something said was in', () {
    test('every kind reads back as itself', () {
      for (final kind in ConversationKind.values) {
        expect(
          _saidBack(saidWith(conversationKind: kind)).conversationKind,
          kind,
        );
      }
    });
    _refusedWhenMissingOr('conversationKind', ['channel', '', 1, null]);
  });

  group('whether something said is for the agent', () {
    test('every value reads back as itself, and has its own wire name', () {
      expect({
        for (final value in WhetherForTheAgent.values) value.wire,
      }, hasLength(WhetherForTheAgent.values.length));
      for (final value in WhetherForTheAgent.values) {
        expect(_saidBack(saidWith(forTheAgent: value)).forTheAgent, value);
      }
    });
    _refusedWhenMissingOr('forTheAgent', [
      'mentioned',
      '',
      true,
      null,
      // Values no relay may write any more.
      'replies-to-the-agent',
      'neither-mentions-nor-replies-to-the-agent',
    ]);
  });

  group('whether a person or a bot said something', () {
    test('every value reads back as itself, and has its own wire name', () {
      expect({
        for (final value in WhetherSaidByAPerson.values) value.wire,
      }, hasLength(WhetherSaidByAPerson.values.length));
      for (final value in WhetherSaidByAPerson.values) {
        expect(_saidBack(saidWith(byAPerson: value)).byAPerson, value);
      }
    });
    _refusedWhenMissingOr('byAPerson', ['bot', 'person', '', true, null]);
  });

  test('something said is written as agreed with the docking station', () {
    expect(
      jsonEncode(encodeTranslatedEvent(said)),
      '{"case":"message-said",'
      '"addressInExternalSystem":"teams:19:x;messageid=1",'
      '"containingAddress":"teams:19:x","addressedTo":"teams:t/bot:app",'
      '$_conversationEndpointField,'
      '"key":"message:1","node":{"shape":"UserSaid","author":"teams:t/p",'
      '"source":"19:x;messageid=1|1","text":"hi"},'
      '"conversationKind":"group-chat","forTheAgent":"mentions-the-agent",'
      '"byAPerson":"said-by-a-person"}',
    );
  });

  test('every case reads back as what was written', () {
    for (final event in everyAddressedEvent) {
      final written = jsonEncode(encodeTranslatedEvent(event));
      final back = _readBack(event);
      expect(back.runtimeType, event.runtimeType, reason: written);
      expect(jsonEncode(encodeTranslatedEvent(back)), written);
    }
  });

  test('every way a settings choice was made reads back as itself', () {
    for (final how in [
      const ChosenInDialog(),
      const ChosenFromMenuInMessage(),
      AcceptedProposal(proposal),
    ]) {
      final json = encodeTranslatedEvent(choseSettings)
          .withFields({'how': how.toJson()});
      final back = decodeTranslatedEvent(JsonObject.decode(jsonEncode(json)));
      expect(
        jsonEncode(encodeTranslatedEvent(back)),
        jsonEncode(json),
        reason: '$how',
      );
    }
  });

  // A round trip can't catch a renamed word, since the writer and the
  // reader rename together. These are the words the docking station reads.
  test('the wire words are the ones promised to the docking station', () {
    expect(
      [
        for (final event in everyAddressedEvent)
          encodeTranslatedEvent(event).string('case'),
      ],
      [
        'message-said',
        'message-changed',
        'message-changed',
        'actors-joined-address',
        'shown-message-judged',
        'person-chose-call-settings',
        'person-asked-to-close-trajectory',
      ],
    );
    expect([
      for (final event in everyAddressedEvent)
        encodeTranslatedEvent(event).asUncheckedMap(),
    ], everyElement(contains('addressInExternalSystem')));
    expect(
      encodeTranslatedEvent(said).string('containingAddress'),
      'teams:19:x',
    );
    expect(
      encodeTranslatedEvent(said).string('addressedTo'),
      'teams:t/bot:app',
    );
    expect(
      encodeTranslatedEvent(choseSettings).asUncheckedMap(),
      containsPair('settings', {
        'signIn': 'cam-chatgpt',
        'model': 'gpt-6.2-sol',
        'effort': 'high',
      }),
    );
  });

  test('a close names the trajectory it closes, and one that names none is '
      'refused', () {
    final json = encodeTranslatedEvent(closeAsked).asUncheckedMap();
    expect(json['trajectory'], trajectoryHex);
    expect(
      (decodeTranslatedEvent(
            JsonObject.of(json),
          ) as PersonAskedToCloseTrajectory) // cast-ok: a close decodes as one.
          .trajectory,
      TrajectoryId.parse(trajectoryHex),
    );
    for (final bad in [
      {...json}..remove('trajectory'),
      {...json, 'trajectory': 'not-a-trajectory'},
    ]) {
      expect(
        () => decodeTranslatedEvent(JsonObject.of(bad)),
        throwsA(isA<RefusalHoldingNoSentText>()),
        reason: '$bad',
      );
    }
  });

  test('a conversation endpoint with an extra field, on it or in its address '
      'prefix, is refused', () {
    final good = encodeReplyEndpoint(conversationEndpoint);
    final prefix = good.object('addressPrefix');
    for (final endpoint in [
      good.withFields({'extra': 1}),
      good.withFields({
        'addressPrefix': prefix.withFields({'extra': 1}),
      }),
    ]) {
      expect(
        () => decodeTranslatedEvent(
          encodeTranslatedEvent(said)
              .withFields({'conversationEndpoint': endpoint}),
        ),
        throwsA(isA<RefusalHoldingNoSentText>()),
        reason: '$endpoint',
      );
    }
  });

  test('anything else is refused, naming the part', () {
    final good = {
      'case': 'message-said',
      'addressInExternalSystem': 'teams:c',
      'key': 'k',
      'node': {
        'shape': 'UserSaid',
        'author': 'teams:p',
        'source': 'c|1',
        'text': 'hi',
      },
      'conversationKind': 'not-known',
      'forTheAgent': 'not-known',
      'byAPerson': 'not-known',
    };
    expect(decodeTranslatedEvent(JsonObject.of(good)), isA<MessageSaid>());
    final settings = encodeTranslatedEvent(choseSettings);
    final settingsField = settings.object('settings');
    final bad = <Map<String, Object?>, String>{
      {...good, 'extra': 1}: '`translatedEvent` is not free of fields',
      {...good}..remove('key'): '`key` is not an event key',
      {...good, 'case': 'x'}: '`case` is not a translated event',
      // Something said never names who it is from beside its node.
      {...good, 'from': 'teams:p'}: '`translatedEvent` is not free of fields',
      {...good, 'containingAddress': null}: '`containingAddress`',
      {...good, 'addressedTo': null}: '`addressedTo` is not an actor',
      {...good, 'addressedTo': 'not an actor'}: '`addressedTo` is not an actor',
      {
        ...good,
        'node': {'shape': 'Edited', 'text': 'hi'},
      }: '`node` is not something said',
      {
        'case': 'actors-joined-address',
        'addressInExternalSystem': 'teams:c',
        'key': 'k',
        'joiners': <String>[],
      }: '`joiners` is not a list of one or more',
      // A verdict always names who gave it.
      {
        'case': 'shown-message-judged',
        'addressInExternalSystem': 'teams:c',
        'key': 'k',
        'to': 'c|1',
        'verdict': {'shape': 'ApprovedVerdict'},
      }: '`from` is not an actor',
      settings.withFields({'how': 'chosen'}).asUncheckedMap():
          '`how` is not "chosenInDialog"',
      settings.withFields({
        'how': {'accepted': 'x'},
      }).asUncheckedMap(): '`how.accepted` is not an entry hash',
      settings.withFields({'settings': 'opus'}).asUncheckedMap():
          '`settings` is not a JSON object',
      settings.withFields({
        'settings': settingsField.withFields({'effort': 'High'}),
      }).asUncheckedMap(): '`settings.effort` is not an effort level',
      settings.withFields({
        'settings': settingsField.withFields({'temperature': 1}),
      }).asUncheckedMap(): '`settings` is not a model and its sign-in',
    };
    for (final MapEntry(key: json, value: why) in bad.entries) {
      expect(
        () => decodeTranslatedEvent(JsonObject.of(json)),
        throwsA(
          isA<RefusalHoldingNoSentText>().having(
            (r) => r.message,
            'message',
            contains(why),
          ),
        ),
        reason: '$json',
      );
    }
  });
}
