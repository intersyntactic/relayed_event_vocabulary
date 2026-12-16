/// The lines a relayed delivery's entry is made of: a head, a learnt line,
/// then the evidence. Each reader takes only as many lines as it needs.
library;

import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart'
    show JsonObject, decodeJsonRefusingDuplicateKeysAndUnsafeIntegers;

import 'refusal.dart';

/// The parts of a relayed delivery's entry its readers can refuse.
enum RelayedDeliveryPart implements RefusablePart {
  head('head', 'one line holding a JSON object'),
  headFormat('headFormat', 'a head format: an integer of 1 or more'),
  headFields('head', 'exactly `headFormat`, `receivedAt` and `translations`'),
  receivedAt('receivedAt', 'a time in UTC'),
  translations('translations', 'a list of one or more translations'),
  translation(
    'translations',
    'translated events, "nothing-to-admit" or "unreadable"',
  ),
  learnt('learnt', 'one line holding a JSON object');

  const RelayedDeliveryPart(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}

/// The byte that ends the head and the learnt line. Compact JSON never
/// holds one, since it escapes every control character in a string, and
/// no UTF-8 sequence of more than one byte holds one.
const _lineEnd = 0x0a;

/// [bytes] up to its first line end, and what follows it; a refusal of
/// [part] when it has none.
(Uint8List, Uint8List) splitLine(Uint8List bytes, RefusablePart part) {
  final end = bytes.indexOf(_lineEnd);
  if (end < 0) throw refused(part);
  return (
    Uint8List.sublistView(bytes, 0, end),
    Uint8List.sublistView(bytes, end + 1),
  );
}

/// [line] as one JSON object; a refusal of [part] for anything else.
JsonObject jsonObjectLine(Uint8List line, RefusablePart part) {
  final Object? json;
  try {
    json = decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(utf8.decode(line));
  } on FormatException {
    throw refused(part);
  }
  return JsonObject.parse(json) ?? (throw refused(part));
}
