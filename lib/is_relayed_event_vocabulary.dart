/// A relay's whole entry for one delivery: the delivery as it was taken
/// in, its translation into the docking station's terms, and what the
/// translator learnt from it.
///
/// [TranslatesRelayedEvents] is what a relay runs on each [RelayedEvent]:
/// it gives [Translations] and what it learnt. [encodeRelayedDelivery]
/// writes the three as one entry, and three readers read as far into it as
/// each needs: [RelayedTranslation.read] the head the docking station
/// decides from, [readRelayedLearnt] the learnt line a relay remembers
/// from, and [RelayedDelivery.read] all of it, evidence included.
///
/// A translated event is an [AddressedEvent], written by
/// [encodeTranslatedEvent] and read by [decodeTranslatedEvent].
///
/// A decoder here that refuses by throwing throws a
/// [RefusalHoldingNoSentText], whose message names the [RefusablePart] and
/// never repeats what the sender wrote.
library;

export 'src/call_settings.dart';
export 'src/delivery_lines.dart' show RelayedDeliveryPart;
export 'src/refusal.dart';
export 'src/relayed_delivery.dart';
export 'src/relayed_event.dart';
export 'src/relayed_learning.dart';
export 'src/relayed_translation.dart';
export 'src/translated_event.dart';
export 'src/translated_event_case.dart';
export 'src/translated_event_wire.dart';
export 'src/translator_contract.dart';
export 'src/whether_for_the_agent.dart';
export 'src/whether_said_by_a_person.dart';
