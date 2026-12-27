/// A relay's translation entries, as the docking station reads them, with
/// the types they are made of.
///
/// For the docking station: it reads entries, so this library leaves out
/// the translated event's own encoder and decoder, and the identity check a
/// relay's tests run.
library;

export 'src/call_settings.dart';
export 'src/refusal.dart';
export 'src/relayed_event.dart';
export 'src/relayed_translation.dart'
    show
        EntryFormatNewerThanThisReads,
        EntryRead,
        EntryRefused,
        ReadOfRelayedTranslation,
        RelayedTranslation,
        RelayedTranslationPart,
        TranslationFormat;
export 'src/translated_event.dart';
export 'src/whether_for_the_agent.dart';
export 'src/whether_said_by_a_person.dart';
