/// A relayed delivery's translations, read from its entry's head alone.
///
/// This is what the docking station reads. It never reaches the learnt line
/// or the evidence, so the bytes a stranger sent never pass through it.
library;

import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_format/is_logbook_format.dart' show Kind;

import 'delivery_lines.dart';
import 'refusal.dart';
import 'relayed_event.dart' show RelayedEventSource;
import 'translated_event.dart';
import 'translated_event_wire.dart';

/// One delivery's translations as a reader of the logbook gets them: its
/// entry's hash, its source, read from the entry's kind, when its relay
/// received it, and its [Translations].
final class RelayedTranslation {
  const RelayedTranslation._({
    required this.entry,
    required this.source,
    required this.receivedAt,
    required this.translations,
  });

  /// The entry's hash: what an admission and the turn made from it name
  /// the delivery by.
  final ObjectId entry;

  /// Where it came from, as its entry's kind says.
  final RelayedEventSource source;

  /// The relay's own clock when it received the delivery, in UTC. Nothing
  /// orders or deduplicates by it.
  final DateTime receivedAt;

  final Translations translations;

  /// The translations recorded at [entry], from its [kind] and [body], read
  /// up to the head's line end and no further. Null when [kind] is no
  /// relayed delivery's; a [RefusalHoldingNoSentText] when the head is not
  /// exactly one line of `{"receivedAt", "translations"}`.
  static RelayedTranslation? read(ObjectId entry, Kind kind, Uint8List body) {
    final source = RelayedEventSource.ofKind(kind);
    if (source == null) return null;
    final (head, _) = splitLine(body, RelayedDeliveryPart.head);
    final (receivedAt, translations) = decodeDeliveryHead(
      jsonObjectLine(head, RelayedDeliveryPart.head),
    );
    return RelayedTranslation._(
      entry: entry,
      source: source,
      receivedAt: receivedAt,
      translations: translations,
    );
  }
}

const _receivedAtField = 'receivedAt';
const _translationsField = 'translations';
const _nothingToAdmit = 'nothing-to-admit';
const _unreadable = 'unreadable';

/// The head of a delivery's entry, as one line:
///
///     {"receivedAt": <UTC time>, "translations": [<translation>, ...]}
///
/// where each translation is a
/// translated event as [encodeTranslatedEvent] writes it,
/// `"nothing-to-admit"` or `"unreadable"`.
JsonObject encodeDeliveryHead(DateTime receivedAt, Translations translations) =>
    JsonObject.of({
      _receivedAtField: receivedAt.toUtc().toIso8601String(),
      _translationsField: [
        for (final translation in translations.items)
          switch (translation) {
            Translated(:final event) => encodeTranslatedEvent(event),
            NothingToAdmit() => _nothingToAdmit,
            Unreadable() => _unreadable,
          },
      ],
    });

/// [head] read back as [encodeDeliveryHead] wrote it; a
/// [RefusalHoldingNoSentText] for anything else.
(DateTime, Translations) decodeDeliveryHead(JsonObject head) {
  if (head.keys.length != 2 ||
      !head.has(_receivedAtField) ||
      !head.has(_translationsField)) {
    throw refused(RelayedDeliveryPart.headFields);
  }
  final receivedAt = switch (head.raw(_receivedAtField)) {
    final String text => DateTime.tryParse(text),
    _ => null,
  };
  if (receivedAt == null || !receivedAt.isUtc) {
    throw refused(RelayedDeliveryPart.receivedAt);
  }
  final translations = switch (head.raw(_translationsField)) {
    final List<Object?> items => Translations.of([
      for (final item in items) _decodeTranslation(item),
    ]),
    _ => null,
  };
  return (
    receivedAt,
    translations ?? (throw refused(RelayedDeliveryPart.translations)),
  );
}

Translation _decodeTranslation(Object? raw) {
  if (raw == _nothingToAdmit) return const NothingToAdmit();
  if (raw == _unreadable) return const Unreadable();
  return switch (JsonObject.parse(raw)) {
    final event? => Translated(decodeTranslatedEvent(event)),
    null => throw refused(RelayedDeliveryPart.translation),
  };
}
