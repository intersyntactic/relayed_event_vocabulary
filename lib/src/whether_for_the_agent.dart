/// Whether a message said is for the agent, as the module that translated it
/// can tell from how it was delivered.
library;

/// Whether a message said is for the agent: what decides whether it starts
/// a turn.
enum WhetherForTheAgent {
  /// Every message delivered where it was said is for the agent: a
  /// one-to-one chat with it, or a place the external system delivers only
  /// what is for the agent, as Teams delivers only what @mentions a bot.
  everyMessageHereIsForTheAgent('every-message-here-is-for-the-agent'),

  /// Said where everyone's messages are delivered, and it mentions the agent.
  mentionsTheAgent('mentions-the-agent'),

  /// Said where everyone's messages are delivered, without mentioning the
  /// agent, and it quotes, or is the platform's own reply to, a message the
  /// agent's account posted, as a WhatsApp reply quotes the message it
  /// answers.
  quotesAPostOfTheAgents('quotes-a-post-of-the-agents'),

  /// Said where everyone's messages are delivered, and the message itself
  /// says nothing that makes it the agent's: no mention, no quote of a
  /// post. Whether it continues an open trajectory is not the module's to
  /// say: the docking station decides that from its open trajectories.
  notForTheAgent('not-for-the-agent'),

  /// The module can't tell which of the others it is.
  notKnown('not-known');

  const WhetherForTheAgent(this.wire);

  /// The value as its JSON writes it.
  final String wire;

  static final _byWire = {for (final w in values) w.wire: w};

  /// The value whose [wire] is [s]; null unless one is.
  static WhetherForTheAgent? parse(String s) => _byWire[s];
}
