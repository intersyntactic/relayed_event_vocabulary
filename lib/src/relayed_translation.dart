/// A relayed delivery's translations, read from its entry's head alone.
///
/// This is what the docking station reads. It never reaches the evidence,
/// so the bytes a stranger sent never pass through it.
library;

import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart' show JsonObject, wholeNumber;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart' show Kind;
import 'package:is_refusal_vocabulary/is_refusal_vocabulary.dart' show Refusal;

import 'delivery_lines.dart';
import 'relayed_event.dart' show RelayedEventSource;
import 'translated_event.dart';
import 'translated_event_wire.dart';

/// The formats of a delivery's head this package reads, oldest first.
///
/// Any change to what a head may hold bumps the format: a new or changed
/// field, a new translated-event case or field, a new value of a field that
/// takes a fixed set, a new translation marker. So does any change to what
/// follows the head in the entry. A reader then tells a head
/// it can't read because it is broken from one written by a newer
/// vocabulary. test/head_format_test.dart pins what each format holds, so
/// a change that doesn't bump it fails there.
///
/// What never changes, in any format: the head is the entry's first line,
/// one JSON object, with an integer `headFormat`.
///
/// A reader reads every format of the current logbook lifetime, since
/// relays update after the docking station, so a new station meets older
/// heads. A new lifetime may drop formats no relay writes any more: one
/// whose relays all start on the new vocabulary reads only its format.
enum DeliveryHeadFormat {
  fourth(4);

  const DeliveryHeadFormat(this.number);

  /// The format as a head names it.
  final int number;

  /// The format [encodeDeliveryHead] writes.
  static const written = fourth;

  /// The format numbered [number]; null for none this package reads.
  static DeliveryHeadFormat? ofNumber(int number) {
    for (final format in values) {
      if (format.number == number) return format;
    }
    return null;
  }
}

/// What reading a relayed delivery's entry found: [EntryRead], with what
/// was read; [EntryRefused], an entry broken under a format
/// this package reads; or [EntryHeadNewerThanThisReads], a head written by
/// a newer vocabulary, which only a newer reader can decide.
sealed class ReadOfRelayedEntry<T> {
  const ReadOfRelayedEntry();
}

/// The entry, read.
final class EntryRead<T> extends ReadOfRelayedEntry<T> {
  const EntryRead(this.value);

  final T value;
}

/// The entry is broken under a format this package reads. A refusal is
/// final: no newer reader reads it either.
final class EntryRefused<T> extends ReadOfRelayedEntry<T> {
  const EntryRefused(this.refusal);

  final Refusal refusal;
}

/// The entry's head is in [format], newer than any this package reads. It
/// may be perfectly good, so a reader decides nothing from it: it waits
/// for a newer vocabulary.
final class EntryHeadNewerThanThisReads<T> extends ReadOfRelayedEntry<T> {
  const EntryHeadNewerThanThisReads(this.format);

  /// The format the head names.
  final int format;

  /// The newest format this package reads.
  int get newestThisReads => DeliveryHeadFormat.values.last.number;
}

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
  /// relayed delivery's.
  ///
  /// The head's `headFormat` is read first. A format newer than any this
  /// package reads is [EntryHeadNewerThanThisReads], whatever else the head
  /// holds. A head that is not one line holding a JSON object with a whole
  /// number `headFormat`, that names an older format this package no longer
  /// reads, or that is broken under its format, is [EntryRefused].
  static ReadOfRelayedEntry<RelayedTranslation>? read(
    ObjectId entry,
    Kind kind,
    Uint8List body,
  ) {
    final source = RelayedEventSource.ofKind(kind);
    if (source == null) return null;
    try {
      final (head, _) = splitLine(body, RelayedDeliveryPart.head);
      final json = jsonObjectLine(head, RelayedDeliveryPart.head);
      final number =
          wholeNumber(json.raw(_headFormatField)) ??
          (throw Refusal.of(RelayedDeliveryPart.headFormat));
      if (number > DeliveryHeadFormat.values.last.number) {
        return EntryHeadNewerThanThisReads(number);
      }
      final (receivedAt, translations) = switch (DeliveryHeadFormat.ofNumber(
        number,
      )) {
        DeliveryHeadFormat.fourth => _decodeFourthFormat(json),
        null => throw Refusal.of(RelayedDeliveryPart.headFormat),
      };
      if (!translations.items.every(
        (t) =>
            t is! Translated || t.event.namesOnlyAddressesOn(source.platform),
      )) {
        throw Refusal.of(RelayedDeliveryPart.translationPlatform);
      }
      return EntryRead(
        RelayedTranslation._(
          entry: entry,
          source: source,
          receivedAt: receivedAt,
          translations: translations,
        ),
      );
    } on Refusal catch (refusal) {
      return EntryRefused(refusal);
    }
  }
}

const _headFormatField = 'headFormat';
const _receivedAtField = 'receivedAt';
const _translationsField = 'translations';
const _nothingToAdmit = 'nothing-to-admit';
const _unreadable = 'unreadable';

/// The head of a delivery's entry, in [DeliveryHeadFormat.written], as one
/// line:
///
///     {"headFormat": 4, "receivedAt": <UTC time>,
///      "translations": [<translation>, ...]}
///
/// where each translation is a translated event as [encodeTranslatedEvent]
/// writes it, `"nothing-to-admit"` or `"unreadable"`.
JsonObject encodeDeliveryHead(DateTime receivedAt, Translations translations) =>
    JsonObject.of({
      _headFormatField: DeliveryHeadFormat.written.number,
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

/// [head], in [DeliveryHeadFormat.fourth], read back; a
/// [Refusal] for anything that format doesn't hold.
(DateTime, Translations) _decodeFourthFormat(JsonObject head) {
  const fields = {_headFormatField, _receivedAtField, _translationsField};
  if (head.keys.length != fields.length || !fields.every(head.has)) {
    throw Refusal.of(RelayedDeliveryPart.headFields);
  }
  final receivedAt = switch (head.raw(_receivedAtField)) {
    final String text => DateTime.tryParse(text),
    _ => null,
  };
  if (receivedAt == null || !receivedAt.isUtc) {
    throw Refusal.of(RelayedDeliveryPart.receivedAt);
  }
  final translations = switch (head.raw(_translationsField)) {
    final List<Object?> items => Translations.of([
      for (final item in items) _decodeTranslation(item),
    ]),
    _ => null,
  };
  return (
    receivedAt,
    translations ?? (throw Refusal.of(RelayedDeliveryPart.translations)),
  );
}

Translation _decodeTranslation(Object? raw) {
  if (raw == _nothingToAdmit) return const NothingToAdmit();
  if (raw == _unreadable) return const Unreadable();
  return switch (JsonObject.parse(raw)) {
    final event? => Translated(decodeTranslatedEvent(event)),
    null => throw Refusal.of(RelayedDeliveryPart.translation),
  };
}
