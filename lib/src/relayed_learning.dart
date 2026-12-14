/// What a relay's translator learnt from a delivery, read from its entry's
/// learnt line alone.
///
/// This is what a relay reads to rebuild its translator's memory. It steps
/// over the head without parsing it and never reaches the evidence, so the
/// bytes a stranger sent are not parsed again.
library;

import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_logbook_format/is_logbook_format.dart' show Kind;

import 'delivery_lines.dart';
import 'relayed_event.dart' show RelayedEventSource;

/// The learnt line of the delivery recorded as [kind] and [body], for the
/// translator's `learntFromJson`. Null when [kind] is no relayed delivery's;
/// a `RefusalHoldingNoSentText` when [body] has no head line, or its second
/// line is not exactly one JSON object.
JsonObject? readRelayedLearnt(Kind kind, Uint8List body) {
  if (RelayedEventSource.ofKind(kind) == null) return null;
  final (_, afterHead) = splitLine(body, RelayedDeliveryPart.head);
  final (learnt, _) = splitLine(afterHead, RelayedDeliveryPart.learnt);
  return jsonObjectLine(learnt, RelayedDeliveryPart.learnt);
}
