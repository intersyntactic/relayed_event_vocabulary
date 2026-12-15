/// A relayed delivery's translations, read from its entry's head alone,
/// with the types they are made of.
///
/// For the docking station: this library reaches neither the reader of a
/// delivery's learnt line nor the reader of its evidence, which the whole
/// package's library exports.
library;

export 'src/call_settings.dart';
export 'src/refusal.dart';
export 'src/relayed_event.dart';
export 'src/relayed_translation.dart'
    show
        DeliveryHeadFormat,
        EntryHeadNewerThanThisReads,
        EntryRead,
        EntryRefused,
        ReadOfRelayedEntry,
        RelayedTranslation;
export 'src/translated_event.dart';
export 'src/whether_for_the_agent.dart';
export 'src/whether_said_by_a_person.dart';
