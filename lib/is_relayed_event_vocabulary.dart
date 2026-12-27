/// A relay's entries: each event it translated from a delivery, in the
/// docking station's terms.
///
/// [TranslatesRelayedEvents] is what a relay runs on each [RelayedEvent]:
/// it gives [Translations]. [encodeRelayedTranslations] writes one entry
/// for each translated event, naming the delivery by the sha256 of its
/// bytes, and [RelayedTranslation.read] reads one back.
/// [compareEventIdentities] is how a relay's tests check that its
/// translator names each event from the delivered bytes alone.
///
/// A translated event is an [AddressedEvent], written by
/// [encodeTranslatedEvent] and read by [decodeTranslatedEvent].
///
/// A decoder here that refuses by throwing throws is_refusal_vocabulary's
/// `Refusal`, naming a [TranslatedEventPart] or [RelayedTranslationPart], whose
/// message never repeats what the sender wrote.
library;

export 'src/call_settings.dart';
export 'src/event_identity.dart';
export 'src/refusal.dart';
export 'src/relayed_event.dart';
export 'src/relayed_translation.dart';
export 'src/translated_event.dart';
export 'src/translated_event_case.dart';
export 'src/translated_event_wire.dart';
export 'src/whether_for_the_agent.dart';
export 'src/whether_said_by_a_person.dart';
