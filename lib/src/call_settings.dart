/// How a person chose a trajectory's call settings, and the settings field's
/// wire, as a translated event and the docking station's
/// `call-settings-chosen` entry both carry them.
library;

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_model_vocabulary/is_model_vocabulary.dart'
    show Effort, ModelAndAccount;
import 'package:is_refusal_vocabulary/is_refusal_vocabulary.dart'
    show Refusal, replacingForeignRefusal;

import 'refusal.dart';

/// How a person made a settings choice: [ChosenInDialog],
/// [ChosenFromMenuInMessage], or [AcceptedProposal] of settings someone else
/// proposed. It is a record of where the choice came from; the airlock
/// judges the settings alone.
sealed class HowCallSettingsWereChosen {
  const HowCallSettingsWereChosen();

  /// A bare word for a case with no value, a one-key object for a case with
  /// one, as flight_rules spells its cases. The choice entry and the
  /// translated event a module writes for a choice both carry it.
  Object toJson();

  /// [raw] read back as [toJson] wrote it; a [FormatException] for anything
  /// else.
  static HowCallSettingsWereChosen fromJson(Object? raw) {
    if (raw == ChosenInDialog._wire) return const ChosenInDialog();
    if (raw == ChosenFromMenuInMessage._wire) {
      return const ChosenFromMenuInMessage();
    }
    final object = JsonObject.parse(raw);
    if (object != null &&
        object.keys.length == 1 &&
        object.has(AcceptedProposal._wire)) {
      return switch (object.raw(AcceptedProposal._wire)) {
        final String hex? when ObjectId.parse(hex) != null => AcceptedProposal(
          ObjectId.parse(hex)!,
        ),
        _ => throw Refusal.of(TranslatedEventPart.howAccepted),
      };
    }
    throw Refusal.of(TranslatedEventPart.how);
  }
}

/// The person picked the settings in a settings dialog, such as Teams'.
final class ChosenInDialog extends HowCallSettingsWereChosen {
  const ChosenInDialog();

  static const _wire = 'chosenInDialog';

  @override
  Object toJson() => _wire;
}

/// The person picked the settings from menus in a message sent to them,
/// such as the model and effort selects Slack shows after its message
/// shortcut. The effort menu has a default, so the choice still names a
/// level.
final class ChosenFromMenuInMessage extends HowCallSettingsWereChosen {
  const ChosenFromMenuInMessage();

  static const _wire = 'chosenFromMenuInMessage';

  @override
  Object toJson() => _wire;
}

/// The person accepted the settings the entry [proposal] proposed. The
/// choice holds the exact settings accepted, so a yes can't bind settings
/// swapped in after it.
final class AcceptedProposal extends HowCallSettingsWereChosen {
  const AcceptedProposal(this.proposal);

  static const _wire = 'accepted';

  final ObjectId proposal;

  @override
  Object toJson() => {_wire: proposal.hex};
}

/// [settings] and [effort] as a choice's `settings` field writes them: the
/// account and model, and the effort beside them. The choice entry and the
/// translated event a module writes for a choice share it.
Map<String, Object?> encodeCallSettings(
  ModelAndAccount settings,
  Effort effort,
) => {...settings.toJson(), 'effort': effort.wire};

/// `settings` read back as [encodeCallSettings] wrote it; a
/// [FormatException] naming the part for anything else.
(ModelAndAccount, Effort) decodeCallSettings(Object? raw) {
  final object = JsonObject.parse(raw);
  if (object == null) {
    throw Refusal.of(TranslatedEventPart.settings);
  }
  final effort = Effort.parse(object.raw('effort'));
  if (effort == null) {
    throw Refusal.of(TranslatedEventPart.settingsEffort);
  }
  return (
    replacingForeignRefusal(
      Refusal.of(TranslatedEventPart.settingsModel),
      () => ModelAndAccount.fromJson(object.without(const {'effort'})),
    ),
    effort,
  );
}
