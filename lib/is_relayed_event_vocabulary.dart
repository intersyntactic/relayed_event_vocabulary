/// A relay's whole entry: the event as its relay recorded it, and the
/// event translated into the docking station's terms.
///
/// As recorded: [RelayedEventSource], [RelayedEvent] and the
/// [encodeRelayedEvent] it is read back from, and [EventKey].
///
/// Translated: [TranslatesRelayedEvents] and the [StepTaken] it gives for
/// each relayed event, the [TranslatedEvent] inside one, and its encoding,
/// [encodeTranslatedEvent] and [decodeTranslatedEvent].
///
/// A decoder here that refuses by throwing throws a
/// [RefusalHoldingNoSentText], whose message names the [RefusablePart] and
/// never repeats what the sender wrote.
library;

export 'src/call_settings.dart';
export 'src/refusal.dart';
export 'src/relayed_event.dart';
export 'src/translated_event.dart';
export 'src/translated_event_case.dart';
export 'src/translated_event_wire.dart';
export 'src/whether_for_the_agent.dart';
export 'src/whether_said_by_a_person.dart';
