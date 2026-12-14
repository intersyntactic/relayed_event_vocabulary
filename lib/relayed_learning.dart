/// What a relay's translator learnt from a delivery, read from its entry's
/// learnt line alone.
///
/// For a relay rebuilding its translator's memory: this library reaches
/// neither the decoder of a delivery's translations nor the reader of its
/// evidence, which the whole package's library exports.
library;

export 'src/refusal.dart';
export 'src/relayed_learning.dart';
