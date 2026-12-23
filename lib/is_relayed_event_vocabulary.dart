/// A relay's whole entry for one delivery: the delivery as it was taken
/// in, and its translation into the docking station's terms.
///
/// [TranslatesRelayedEvents] is what a relay runs on each [RelayedEvent]:
/// it gives [Translations]. [encodeRelayedDelivery] writes the two as one
/// entry, and two readers read as far into it as each needs:
/// [RelayedTranslation.read] the head the docking station decides from, and
/// [RelayedDelivery.read] all of it, evidence included.
///
/// A translated event is an [AddressedEvent], written by
/// [encodeTranslatedEvent] and read by [decodeTranslatedEvent].
///
/// A decoder here that refuses by throwing throws is_refusal_vocabulary's
/// `Refusal`, naming a [TranslatedEventPart] or [RelayedDeliveryPart], whose
/// message never repeats what the sender wrote.
library;

export 'src/call_settings.dart';
export 'src/delivery_lines.dart' show RelayedDeliveryPart;
export 'src/refusal.dart';
export 'src/relayed_delivery.dart';
export 'src/relayed_event.dart';
export 'src/relayed_translation.dart';
export 'src/translated_event.dart';
export 'src/translated_event_case.dart';
export 'src/translated_event_wire.dart';
export 'src/whether_for_the_agent.dart';
export 'src/whether_said_by_a_person.dart';
