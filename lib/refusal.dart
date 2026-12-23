/// The parts of a translated event a decoder can refuse, alone. The refusal
/// itself, which holds none of the sender's text, is is_refusal_vocabulary's
/// `Refusal`.
///
/// For code that must not load a decoder of what strangers sent, such as a
/// follower of trajectories: this library reaches neither the translated
/// event's decoder nor the relayed event's, which the whole package's
/// library exports.
library;

export 'src/refusal.dart';
