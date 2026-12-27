/// The translation contract: what a relay's translator makes of each
/// delivery, and all it makes.
///
/// A relay runs its source's [TranslatesRelayedEvents] on each delivery it
/// takes in and records an entry for each event it [Translated]. The
/// docking station reads only those, and never the bytes a stranger sent.
library;

import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show
        AddressInExternalSystem,
        ApprovalCardSecretSha256,
        ApprovedVerdict,
        CardButton,
        ConversationKind,
        HeldOffVerdict,
        Edited,
        PlatformName,
        PostEndpoint,
        ServerAssignedMessageId,
        SourceMessageId,
        KnownAuthor,
        Quote,
        UserSaid,
        VerdictOnShownMessage,
        WhatChanged;
import 'package:is_model_vocabulary/is_model_vocabulary.dart'
    show Effort, ModelAndAccount;
import 'package:is_node_vocabulary/is_node_vocabulary.dart'
    show ActorId, ActorIdSource, TrajectoryId;

import 'call_settings.dart' show HowCallSettingsWereChosen;
import 'relayed_event.dart' show EventKey, RelayedEvent, RelayedEventSource;
import 'whether_for_the_agent.dart';
import 'whether_said_by_a_person.dart';

/// A source's translator of its relay's deliveries into the docking
/// station's terms.
///
/// [translate] reads one delivery alone. A relay runs it when it takes the
/// delivery in, and may run it again on the same bytes, from its store of
/// what it received, to check what it recorded.
abstract interface class TranslatesRelayedEvents {
  /// The source whose deliveries this translates.
  RelayedEventSource get source;

  /// [event] translated. A pure function of [event]'s bytes: given the
  /// same bytes, it gives the same translations, so a source's retry writes
  /// the same entries again and the logbook holds them once. In particular
  /// each event's address and key come from those bytes alone, never from
  /// earlier deliveries or a lookup (see [EventKey]).
  ///
  /// [Unreadable] is how it says it can't read [event]. A throw is a bug in
  /// the translator, which the relay treats as [Unreadable] too. Neither is
  /// recorded.
  Translations translate(RelayedEvent event);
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
    required this.postEndpoint,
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
  /// account the bot is: those belong to whoever keeps the pools.
  final ActorId? addressedTo;

  /// Where the agent's posts in answer to it go, such as a Teams
  /// conversation's activities on the Bot Connector that sent it, or null
  /// when the module can't name one. The module vouches for it, as the
  /// external system verified the event; the airlock grants a trajectory's
  /// posts to the one its start entry names.
  final PostEndpoint? postEndpoint;

  /// Who it comes from, or null for no one the module can name.
  ActorId? get from;

  /// Every actor it names: who it was sent to, who it comes from, who
  /// joined, and the author of a message it or its edit quotes, when the
  /// relay knows them.
  Iterable<ActorId> get actors => [
    ?addressedTo,
    ?from,
    ...switch (this) {
      ActorsJoinedAddress(:final joiners) => joiners,
      MessageSaid(
        node: UserSaid(quotes: Quote(author: KnownAuthor(:final actor))),
      ) =>
        [actor],
      MessageChanged(
        change: Edited(quotes: Quote(author: KnownAuthor(:final actor))),
      ) =>
        [actor],
      MessageSaid() ||
      MessageChanged() ||
      ShownMessageJudged() ||
      PersonChoseCallSettings() ||
      PersonAskedToCloseTrajectory() => const <ActorId>[],
    },
  ];

  /// Whether every address and actor it names is [platform]'s: its address,
  /// the address containing it, its post endpoint and its [actors]. A relay
  /// vouches only for its own platform, so a reader refuses an event naming
  /// another's.
  bool namesOnly(PlatformName platform) {
    final actorSource = ActorIdSource.parse(platform.value);
    return addressInExternalSystem.platform == platform &&
        (containingAddress?.platform ?? platform) == platform &&
        (postEndpoint?.platform ?? platform) == platform &&
        actors.every((actor) => actor.source == actorSource);
  }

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
    required super.postEndpoint,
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
    required super.postEndpoint,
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
/// ([MessageChanged]) or a settings choice made from it
/// ([PersonChoseCallSettings]). It never starts a trajectory.
sealed class EventAboutEarlierMessage extends AdmissibleEvent {
  const EventAboutEarlierMessage({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.postEndpoint,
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
    required super.postEndpoint,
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
    required super.postEndpoint,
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
    required PostEndpoint? postEndpoint,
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
      postEndpoint: postEndpoint,
      from: from,
      key: key,
      joiners: list,
    );
  }
}

/// A person pressed [button] on [to], an approval card the agent posted.
///
/// It names the post, never a turn: the trajectory's crux builds the
/// annotation, a `NodeApproval` or a `NodeSeenMark`, once it knows which
/// turn [to] showed. It always names who pressed, since a press by no one
/// approves nothing. It goes on the trajectory open at its address and never
/// starts one.
///
/// A press counts only when all of these hold: [to] is the card posted in
/// the conversation of the trajectory this was admitted onto,
/// [approvalCardSecretSha256] is that card's for [button], and [from] may
/// answer it. This holds what a relay read, not that any of them do.
final class ShownMessageJudged extends AdmissibleEvent {
  const ShownMessageJudged({
    required super.addressInExternalSystem,
    required super.containingAddress,
    required super.addressedTo,
    required super.postEndpoint,
    required this.from,
    required super.key,
    required this.to,
    required this.approvalCardSecretSha256,
    required this.button,
  });

  @override
  final ActorId from;

  /// The card, by the id its platform's server gave it when the agent posted
  /// it, as the posting side records it. On some platforms it is unique only
  /// within its conversation, so a reader matches it within the trajectory
  /// this was admitted onto, never by the id alone.
  final ServerAssignedMessageId to;

  /// The sha256 of the secret the pressed button brought back. Each button
  /// of a card has its own secret, so a reader compares this with
  /// [button]'s: matching either one would let a refusal seen going by
  /// approve. A press that brings back no well-formed secret is not one of
  /// these: its relay logs it and records nothing.
  final ApprovalCardSecretSha256 approvalCardSecretSha256;

  final CardButton button;

  /// What pressing [button] says.
  VerdictOnShownMessage get verdict => switch (button) {
    CardButton.approve => const ApprovedVerdict(),
    CardButton.refuse => const HeldOffVerdict(),
  };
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
    required super.postEndpoint,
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

  final ModelAndAccount settings;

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
    required super.postEndpoint,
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
