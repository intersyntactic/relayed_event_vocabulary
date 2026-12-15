/// The translation contract: what a relay's translator makes of each
/// delivery, and all it makes.
///
/// A relay runs its source's [TranslatesRelayedEvents] on each delivery it
/// takes in and records the delivery, its [Translations] and what the
/// translator learnt from it as one entry. The docking station reads only
/// the translations, and never the bytes a stranger sent.
library;

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_annotation_shapes/is_annotation_shapes.dart'
    show VerdictOnShownMessage;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show
        AddressInExternalSystem,
        ConversationKind,
        ReplyEndpoint,
        SourceMessageId,
        UserSaid,
        WhatChanged;
import 'package:is_model_vocabulary/is_model_vocabulary.dart'
    show Effort, ModelAndSignIn;
import 'package:is_shapes/is_shapes.dart' show ActorId, TrajectoryId;

import 'call_settings.dart' show HowCallSettingsWereChosen;
import 'relayed_event.dart' show EventKey, RelayedEvent, RelayedEventSource;
import 'whether_for_the_agent.dart';
import 'whether_said_by_a_person.dart';

/// A source's translator of its relay's deliveries into the docking
/// station's terms, with a memory of earlier deliveries in [S] and what one
/// delivery taught it in [L].
///
/// [translate] runs once, when the relay takes a delivery in. Its memory
/// moves on only through [remember], which the relay calls with each
/// entry's [L] as the logbook hands its own kind back, from [start], live
/// and on catching up alike. So the memory is a fold over the log in log
/// order, and the bytes a stranger sent are parsed once, at receipt, and
/// never replayed.
///
/// [S] and [L] are the translator's own, and no one else looks inside them.
/// [S] is there for what a translation needs from earlier deliveries: a
/// quote's author, the message an edit is of, the threads the bot posted
/// in. Anything a later translation needs goes in [L], including what
/// [translate] learnt from its own delivery's translation.
abstract interface class TranslatesRelayedEvents<S, L> {
  /// The source whose deliveries this translates.
  RelayedEventSource get source;

  /// The memory before any delivery.
  S get start;

  /// [event] translated against [memory], and what it taught. A pure
  /// function of its arguments, which never changes [memory].
  ///
  /// A translator that needs what [event] teaches to translate [event]
  /// itself, as Teams names a person quoting themselves the first time the
  /// logbook hears of them, applies its own [L] to [memory] before
  /// translating, and still returns that [L], since [memory] does not keep
  /// it.
  ///
  /// [Unreadable] is how it says it can't read [event]. A throw is a bug in
  /// the translator, which the relay records as [Unreadable] too, with
  /// [nothingLearnt], so the source's retry of the same bytes is decided
  /// once rather than refused again.
  (Translations, L) translate(S memory, RelayedEvent event);

  /// What a delivery that taught nothing taught: what the relay records
  /// when [translate] throws. [remember] leaves any memory as it was for
  /// it, and [learntFromJson] reads it back, as [translatorContractBreaks]
  /// checks.
  L get nothingLearnt;

  /// [memory] after a delivery that taught [learnt].
  S remember(S memory, L learnt);

  /// [json] read back as [learntToJson] wrote it; null for anything else.
  L? learntFromJson(JsonObject json);

  /// [learnt] as the entry's learnt line holds it.
  JsonObject learntToJson(L learnt);
}

/// What a translator made of one item of a delivery: an event to decide
/// ([Translated]), nothing to admit ([NothingToAdmit]), or bytes it can't
/// read ([Unreadable]).
sealed class Translation {
  const Translation();
}

/// An event the docking station decides once.
final class Translated extends Translation {
  const Translated(this.event);

  final AddressedEvent event;
}

/// Nothing to admit: a typing indicator, a reaction the source does not
/// carry, the bot's own echo.
final class NothingToAdmit extends Translation {
  const NothingToAdmit();
}

/// Bytes this translator does not read. It carries no reason, so nothing of
/// the delivery reaches the docking station through it.
final class Unreadable extends Translation {
  const Unreadable();
}

/// One or more [Translation]s, one for each item of a delivery, in the
/// delivery's order. A delivery whose envelope can't be read is one
/// [Unreadable], since its items can't be counted.
final class Translations {
  const Translations._(this.items);

  /// A delivery of one item.
  Translations.one(Translation translation)
    : this._(List.unmodifiable([translation]));

  /// [items] in order; null when there are none.
  static Translations? of(List<Translation> items) =>
      items.isEmpty ? null : Translations._(List.unmodifiable(items));

  /// The translations, in the delivery's order, never empty.
  final List<Translation> items;
}

/// An event at an address, under a key: what the docking station decides
/// once. Either an [AdmissibleEvent], which goes under a trajectory, or a
/// [PersonAskedToCloseTrajectory], which closes one and is admitted under
/// none.
sealed class AddressedEvent {
  const AddressedEvent({
    required this.addressInExternalSystem,
    required this.containingAddress,
    required this.addressedTo,
    required this.conversationEndpoint,
    required this.key,
  });

  /// The address in an external system it belongs to.
  final AddressInExternalSystem addressInExternalSystem;

  /// The address [addressInExternalSystem] sits inside, such as the channel a
  /// thread is in. Null when it sits inside none, as a chat or a channel
  /// itself does.
  ///
  /// It is what the outside groups its addresses by: a channel is a
  /// mission and each of its threads a trajectory. The translator names it so
  /// the docking station never reads a module's ids to find it.
  final AddressInExternalSystem? containingAddress;

  /// The bot the event was sent to, as the external system verified it, such
  /// as the audience of the token Teams signed it with. Null when the module
  /// can't verify who it was sent to. A fact of the event, not which pool or
  /// sign-in the bot is: those belong to whoever keeps the pools.
  final ActorId? addressedTo;

  /// Where the agent's posts in answer to it go, such as a Teams
  /// conversation's activities on the Bot Connector that sent it, or null
  /// when the module can't name one. The module vouches for it, as the
  /// external system verified the event; the airlock grants a trajectory's
  /// posts to the one its start entry names.
  final ReplyEndpoint? conversationEndpoint;

  /// Who it comes from, or null for no one the module can name.
  ActorId? get from;

  /// What "not decided twice" compares, within [addressInExternalSystem]: the
  /// same for two events that record one thing, as a redelivery does, and
  /// different for two things, including two changes to one message.
  final EventKey key;
}

/// An event the docking station may admit, and what it needs to decide
/// whether to.
sealed class AdmissibleEvent extends AddressedEvent {
  const AdmissibleEvent({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required super.key,
  });
}

/// Something said, as [node], the node the trajectory's crux appends.
/// Whether it starts a turn is the docking station's decision, under the
/// trajectory's rules.
///
/// The translator builds [node] because only its state holds what that
/// takes, such as who wrote a message it quotes. Someone the module can't
/// name has said nothing it can admit, since a [UserSaid] always has an
/// author.
final class MessageSaid extends AdmissibleEvent {
  const MessageSaid({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required super.key,
    required this.node,
    required this.conversationKind,
    required this.forTheAgent,
    required this.byAPerson,
  });

  /// What was said.
  final UserSaid node;

  /// What kind of conversation it was said in, as the module that
  /// translated it can tell: an agent answers only where its owner can see,
  /// so the place is always stated, [ConversationKind.notKnown] included.
  final ConversationKind conversationKind;

  /// Whether it is for the agent, as the module that translated it can tell
  /// from how it was delivered: what decides whether it starts a turn. Not
  /// read from [conversationKind], since one kind of conversation delivers
  /// differently in different external systems.
  final WhetherForTheAgent forTheAgent;

  /// Whether a person or a bot said it, as the module that translated it can
  /// tell from the external system's own flag. Each reader decides what
  /// [WhetherSaidByAPerson.notKnown] counts as, never this type.
  final WhetherSaidByAPerson byAPerson;

  @override
  ActorId get from => node.author;

  /// The message, as [node] names it.
  SourceMessageId get message => node.source;
}

/// An event about a message said earlier, [earlierMessage]: a change to it
/// ([MessageChanged]) or a verdict on it ([ShownMessageJudged]). It goes on
/// the trajectory that message is on, and never starts one.
sealed class EventAboutEarlierMessage extends AdmissibleEvent {
  const EventAboutEarlierMessage({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required super.key,
  });

  /// The message changed or judged.
  SourceMessageId get earlierMessage;
}

/// A change to [message], said earlier: an edit, a delete or a restore, as
/// [change] says. It is matched to the event that said [message].
///
/// It is admitted whoever made it. Whether it counts is for whatever reads
/// it: a change counts only when [from] is who said [message], the rule
/// `Withdrawal` keeps.
final class MessageChanged extends EventAboutEarlierMessage {
  const MessageChanged({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required this.from,
    required super.key,
    required this.message,
    required this.change,
  });

  @override
  final ActorId? from;

  /// The message changed.
  final SourceMessageId message;

  /// What [message] became: what it says now, or that it was deleted or
  /// restored, in message terms, before anything maps it to a turn.
  final WhatChanged change;

  @override
  SourceMessageId get earlierMessage => message;
}

/// [joiners] joined [addressInExternalSystem]. One event may bring in several.
final class ActorsJoinedAddress extends AdmissibleEvent {
  const ActorsJoinedAddress._({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required this.from,
    required super.key,
    required this.joiners,
  });

  @override
  final ActorId? from;

  /// Who joined; never empty.
  final List<ActorId> joiners;

  /// A join of [joiners]; null when there are none, which is
  /// [NothingToAdmit].
  static ActorsJoinedAddress? of({
    required AddressInExternalSystem addressInExternalSystem,
    required AddressInExternalSystem? containingAddress,
    required ActorId? addressedTo,
    required ReplyEndpoint? conversationEndpoint,
    required ActorId? from,
    required EventKey key,
    required Iterable<ActorId> joiners,
  }) {
    final list = List<ActorId>.unmodifiable(joiners);
    if (list.isEmpty) return null;
    return ActorsJoinedAddress._(
      addressInExternalSystem: addressInExternalSystem,
      containingAddress: containingAddress,
      addressedTo: addressedTo,
      conversationEndpoint: conversationEndpoint,
      from: from,
      key: key,
      joiners: list,
    );
  }
}

/// A person's [verdict] on [to], something the agent showed them, such as
/// Approve, Not yet or a proposed correction on a card. Named for what the
/// person said, not for the button, so a Slack button reads the same.
///
/// It names the message, never a turn: the trajectory's crux builds the
/// annotation, a `NodeApproval`, a `NodeSeenMark` or a `NodeCorrection`,
/// once it knows which turn [to] showed. A verdict always names who gave
/// it, since a verdict from no one approves nothing.
final class ShownMessageJudged extends EventAboutEarlierMessage {
  const ShownMessageJudged({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required this.from,
    required super.key,
    required this.to,
    required this.verdict,
  });

  @override
  final ActorId from;

  /// The message judged, such as the card, as it was sent.
  final SourceMessageId to;

  final VerdictOnShownMessage verdict;

  @override
  SourceMessageId get earlierMessage => to;
}

/// [from] chose [settings] at [effort] for the model calls of the
/// trajectory open at the address, from [on], the message they chose it on,
/// in the way [how] says: a Slack message shortcut, or a Teams dialog. It goes
/// on that trajectory as a verdict does, starting no turn and never a
/// trajectory, and the docking station then writes the choice as a
/// `CallSettingsChosen` naming this event, which the airlock judges.
///
/// Built by a module from what the person submitted, so it is a stranger's
/// word until the docking station has read it. A choice always names who
/// made it and always an effort level, which a dialog always shows.
final class PersonChoseCallSettings extends EventAboutEarlierMessage {
  const PersonChoseCallSettings({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required this.from,
    required super.key,
    required this.on,
    required this.settings,
    required this.effort,
    required this.how,
  });

  @override
  final ActorId from;

  /// The message the person chose the settings on, as it was sent.
  final SourceMessageId on;

  final ModelAndSignIn settings;

  final Effort effort;

  final HowCallSettingsWereChosen how;

  @override
  SourceMessageId get earlierMessage => on;
}

/// [from] asked to close [trajectory], on [message], a post the agent sent
/// in it, such as the Close in the menu of a Teams card the agent posted.
/// Anyone at the address may ask, and nothing of it goes to the agent.
///
/// [trajectory] is the one [message] was sent in, as the post itself
/// carries it, so a close on an old post closes that post's trajectory,
/// never whichever is open at the address now. The person's client sends it
/// back, so it is not vouched for: the docking station closes it only when
/// it is the trajectory open at [addressInExternalSystem], which anyone
/// there may close anyway. [message] is kept to say where the person asked.
/// A close always names who asked, since one asked by no one closes
/// nothing.
final class PersonAskedToCloseTrajectory extends AddressedEvent {
  const PersonAskedToCloseTrajectory({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.conversationEndpoint,
    required this.from,
    required super.key,
    required this.message,
    required this.trajectory,
  });

  @override
  final ActorId from;

  /// The message the person picked the close on, as it was sent.
  final SourceMessageId message;

  /// The trajectory [message] was sent in, as the post carries it.
  final TrajectoryId trajectory;
}
