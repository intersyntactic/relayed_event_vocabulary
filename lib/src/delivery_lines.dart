/// The head line a relayed delivery's entry starts with, and the evidence
/// after it. Each reader reads only as far as it needs.
library;

import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart'
    show JsonObject, decodeJsonRefusingDuplicateKeysAndUnsafeIntegers;
import 'package:is_refusal_vocabulary/is_refusal_vocabulary.dart'
    show RefusablePart, Refusal;

/// The parts of a relayed delivery's entry its readers can refuse.
enum RelayedDeliveryPart implements RefusablePart {
  head('head', 'one line holding a JSON object'),
  headFormat(
    'headFormat',
    'a head format: one this package reads, or a newer one',
  ),
  headFields('head', 'exactly `headFormat`, `receivedAt` and `translations`'),
  receivedAt('receivedAt', 'a time in UTC'),
  translations('translations', 'a list of one or more translations'),
  translation(
    'translations',
    'translated events, "nothing-to-admit" or "unreadable"',
  ),
  translationPlatform(
    'translations',
    "translated events naming only addresses and actors on the delivery's "
        'own platform',
  );

  const RelayedDeliveryPart(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}

/// The byte that ends the head. Compact JSON never
/// holds one, since it escapes every control character in a string, and
/// no UTF-8 sequence of more than one byte holds one.
const _lineEnd = 0x0a;

/// [bytes] up to its first line end, and what follows it; a refusal of
/// [part] when it has none.
(Uint8List, Uint8List) splitLine(Uint8List bytes, RefusablePart part) {
  final end = bytes.indexOf(_lineEnd);
  if (end < 0) throw Refusal.of(part);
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
    throw Refusal.of(part);
  }
  return JsonObject.parse(json) ?? (throw Refusal.of(part));
}
