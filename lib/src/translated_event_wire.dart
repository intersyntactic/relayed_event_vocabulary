/// A translated event as the `event-admitted-to-mission` entry carries it, and
/// back, read strictly, since it is our own wire.
///
/// The nodes inside travel in their own packages' map form,
/// `{"shape": <class name>, ...its fields}`, each under a field of its own,
/// so this reads each with its own package's decoder and never looks at a
/// node's fields itself.
library;

import 'package:checked_json/checked_json.dart';
import 'package:is_annotation_shapes/is_annotation_shapes.dart'
    show VerdictOnShownMessage;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show
        AddressInExternalSystem,
        ConversationKind,
        SourceMessageId,
        UserSaid,
        WhatChanged,
        decodeReplyEndpoint,
        encodeReplyEndpoint;
import 'package:is_shapes/is_shapes.dart' show ActorId, TrajectoryId;

import 'call_settings.dart'
    show HowCallSettingsWereChosen, decodeCallSettings, encodeCallSettings;
import 'refusal.dart';
import 'relayed_event.dart' show EventKey;
import 'translated_event.dart';
import 'translated_event_case.dart';
import 'whether_for_the_agent.dart';
import 'whether_said_by_a_person.dart';

/// Every node shape a translated event can carry, by the field it travels in,
/// as each node's package names them. A `shape` is one namespace across every
/// package whose nodes travel in map form, so no two of these may share a
/// name, and this package's tests check that none do.
const translatedEventNodeShapes = <String, Set<String>>{
  'node': {UserSaid.shapeName},
  'change': WhatChanged.shapeNames,
  'verdict': VerdictOnShownMessage.shapeNames,
};

/// [event] as JSON:
///
///     {"case": <case>, "addressInExternalSystem": <id>,
///      "containingAddress": <id>?, "addressedTo": <actor>?,
///      "conversationEndpoint": <conversation endpoint>?, "key": <key>,
///      ...the case's own fields}
///
/// `<conversation endpoint>` is as `encodeReplyEndpoint` writes it.
///
/// `<case>` and its fields are `message-said`, with `"node"`, a
/// [UserSaid], `"conversationKind"`, `"forTheAgent"` and `"byAPerson"`;
/// `message-changed`, with `"from"?`, `"message"` and
/// `"change"`, a [WhatChanged]; `actors-joined-address`, with `"from"?` and
/// `"joiners"`; `shown-message-judged`, with `"from"`, `"to"` and
/// `"verdict"`, a [VerdictOnShownMessage]; `person-chose-call-settings`,
/// with `"from"`, `"on"`, `"settings"` (the sign-in, model and effort, as a
/// `call-settings-chosen` entry writes them) and `"how"`;
/// `person-asked-to-close-trajectory`, with `"from"`, `"message"` and
/// `"trajectory"`.
JsonObject encodeTranslatedEvent(AddressedEvent event) => JsonObject.of({
  'case': _case(event),
  'addressInExternalSystem': event.addressInExternalSystem.value,
  'containingAddress': ?event.containingAddress?.value,
  'addressedTo': ?event.addressedTo?.value,
  if (event.conversationEndpoint case final endpoint?)
    'conversationEndpoint': encodeReplyEndpoint(endpoint),
  'key': event.key.value,
  ...switch (event) {
    MessageSaid(
      :final node,
      :final conversationKind,
      :final forTheAgent,
      :final byAPerson,
    ) =>
      {
        'node': node.toJson(),
        'conversationKind': conversationKind.wire,
        'forTheAgent': forTheAgent.wire,
        'byAPerson': byAPerson.wire,
      },
    MessageChanged(:final from, :final message, :final change) => {
      'from': ?from?.value,
      'message': message.value,
      'change': change.toJson(),
    },
    ActorsJoinedAddress(:final from, :final joiners) => {
      'from': ?from?.value,
      'joiners': [for (final joiner in joiners) joiner.value],
    },
    ShownMessageJudged(:final from, :final to, :final verdict) => {
      'from': from.value,
      'to': to.value,
      'verdict': verdict.toJson(),
    },
    PersonChoseCallSettings(
      :final from,
      :final on,
      :final settings,
      :final effort,
      :final how,
    ) =>
      {
        'from': from.value,
        'on': on.value,
        'settings': encodeCallSettings(settings, effort),
        'how': how.toJson(),
      },
    PersonAskedToCloseTrajectory(
      :final from,
      :final message,
      :final trajectory,
    ) =>
      {
        'from': from.value,
        'message': message.value,
        'trajectory': trajectory.hex,
      },
  },
});

String _case(AddressedEvent event) => switch (event) {
  MessageSaid() => TranslatedEventCase.messageSaid,
  MessageChanged() => TranslatedEventCase.messageChanged,
  ActorsJoinedAddress() => TranslatedEventCase.actorsJoinedAddress,
  ShownMessageJudged() => TranslatedEventCase.shownMessageJudged,
  PersonChoseCallSettings() => TranslatedEventCase.personChoseCallSettings,
  PersonAskedToCloseTrajectory() =>
    TranslatedEventCase.personAskedToCloseTrajectory,
}.wire;

/// [json] read back as the translated event [encodeTranslatedEvent] wrote. A
/// [FormatException] for anything it doesn't write: an unknown case, a
/// field missing, extra or malformed, a node its package won't read.
AddressedEvent decodeTranslatedEvent(JsonObject json) {
  final addressInExternalSystem = parsedOrRefused(
    json,
    TranslatedEventPart.addressInExternalSystem,
    AddressInExternalSystem.parse,
  );
  final containingAddress = json.has('containingAddress')
      ? parsedOrRefused(
          json,
          TranslatedEventPart.containingAddress,
          AddressInExternalSystem.parse,
        )
      : null;
  final addressedTo = json.has('addressedTo')
      ? parsedOrRefused(json, TranslatedEventPart.addressedTo, ActorId.parse)
      : null;
  final conversationEndpoint = json.has('conversationEndpoint')
      ? replacingForeignRefusal(
          TranslatedEventPart.conversationEndpoint,
          () => decodeReplyEndpoint(json.value('conversationEndpoint')),
        )
      : null;
  final key = parsedOrRefused(json, TranslatedEventPart.key, EventKey.parse);
  ActorId? from() => json.has('from')
      ? parsedOrRefused(json, TranslatedEventPart.from, ActorId.parse)
      : null;

  final eventCase = parsedOrRefused(
    json,
    TranslatedEventPart.eventCase,
    TranslatedEventCase.parse,
  );
  final (event, fields) = switch (eventCase) {
    TranslatedEventCase.messageSaid => (
      MessageSaid(
        addressInExternalSystem: addressInExternalSystem,
        containingAddress: containingAddress,
        addressedTo: addressedTo,
        conversationEndpoint: conversationEndpoint,
        key: key,
        node: replacingForeignRefusal(
          TranslatedEventPart.node,
          () => UserSaid.fromJson(json.object('node')),
        ),
        conversationKind: parsedOrRefused(
          json,
          TranslatedEventPart.conversationKind,
          ConversationKind.parse,
        ),
        forTheAgent: parsedOrRefused(
          json,
          TranslatedEventPart.forTheAgent,
          WhetherForTheAgent.parse,
        ),
        byAPerson: parsedOrRefused(
          json,
          TranslatedEventPart.byAPerson,
          WhetherSaidByAPerson.parse,
        ),
      ),
      const {'node', 'conversationKind', 'forTheAgent', 'byAPerson'},
    ),
    TranslatedEventCase.messageChanged => (
      MessageChanged(
        addressInExternalSystem: addressInExternalSystem,
        containingAddress: containingAddress,
        addressedTo: addressedTo,
        conversationEndpoint: conversationEndpoint,
        from: from(),
        key: key,
        message: parsedOrRefused(
          json,
          TranslatedEventPart.message,
          SourceMessageId.parse,
        ),
        change: replacingForeignRefusal(
          TranslatedEventPart.change,
          () => WhatChanged.fromJson(json.object('change')),
        ),
      ),
      const {'from', 'message', 'change'},
    ),
    TranslatedEventCase.actorsJoinedAddress => (
      ActorsJoinedAddress.of(
            addressInExternalSystem: addressInExternalSystem,
            containingAddress: containingAddress,
            addressedTo: addressedTo,
            conversationEndpoint: conversationEndpoint,
            from: from(),
            key: key,
            joiners: [
              for (final joiner in replacingForeignRefusal(
                TranslatedEventPart.joiners,
                () => json.strings('joiners'),
              ))
                ActorId.parse(joiner) ??
                    (throw refused(TranslatedEventPart.joiners)),
            ],
          ) ??
          (throw refused(TranslatedEventPart.joinersNonEmpty)),
      const {'from', 'joiners'},
    ),
    TranslatedEventCase.shownMessageJudged => (
      ShownMessageJudged(
        addressInExternalSystem: addressInExternalSystem,
        containingAddress: containingAddress,
        addressedTo: addressedTo,
        conversationEndpoint: conversationEndpoint,
        from: parsedOrRefused(json, TranslatedEventPart.from, ActorId.parse),
        key: key,
        to: parsedOrRefused(
          json,
          TranslatedEventPart.to,
          SourceMessageId.parse,
        ),
        verdict: replacingForeignRefusal(
          TranslatedEventPart.verdict,
          () => VerdictOnShownMessage.fromJson(json.object('verdict')),
        ),
      ),
      const {'from', 'to', 'verdict'},
    ),
    TranslatedEventCase.personChoseCallSettings => () {
      final (settings, effort) = decodeCallSettings(json.raw('settings'));
      return (
        PersonChoseCallSettings(
          addressInExternalSystem: addressInExternalSystem,
          containingAddress: containingAddress,
          addressedTo: addressedTo,
          conversationEndpoint: conversationEndpoint,
          from: parsedOrRefused(json, TranslatedEventPart.from, ActorId.parse),
          key: key,
          on: parsedOrRefused(
            json,
            TranslatedEventPart.on,
            SourceMessageId.parse,
          ),
          settings: settings,
          effort: effort,
          how: HowCallSettingsWereChosen.fromJson(json.raw('how')),
        ),
        const {'from', 'on', 'settings', 'how'},
      );
    }(),
    TranslatedEventCase.personAskedToCloseTrajectory => (
      PersonAskedToCloseTrajectory(
        addressInExternalSystem: addressInExternalSystem,
        containingAddress: containingAddress,
        addressedTo: addressedTo,
        conversationEndpoint: conversationEndpoint,
        from: parsedOrRefused(json, TranslatedEventPart.from, ActorId.parse),
        key: key,
        message: parsedOrRefused(
          json,
          TranslatedEventPart.message,
          SourceMessageId.parse,
        ),
        trajectory: parsedOrRefused(
          json,
          TranslatedEventPart.trajectory,
          TrajectoryId.parse,
        ),
      ),
      const {'from', 'message', 'trajectory'},
    ),
  };
  for (final field in json.keys) {
    if (!{
      'case',
      'addressInExternalSystem',
      'containingAddress',
      'addressedTo',
      'conversationEndpoint',
      'key',
      ...fields,
    }.contains(field)) {
      throw refused(TranslatedEventPart.translatedEventFields);
    }
  }
  return event;
}
