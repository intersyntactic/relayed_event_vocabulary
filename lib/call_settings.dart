/// How a person chose a trajectory's call settings, and the settings
/// field's wire, alone.
///
/// For code that must not load a decoder of what strangers sent, such as a
/// follower of trajectories: this library reaches neither the translated
/// event's decoder nor the relayed event's, which the whole package's
/// library exports.
library;

export 'src/call_settings.dart';
