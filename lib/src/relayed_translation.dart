/// A relay's entry for one translated event, as the relay writes it and the
/// docking station reads it.
///
/// The entry's kind is `<source>-event`, and its body is one JSON object:
///
///     {"event": <translated event>, "relayedEventBytesSha256": <hex>,
///      "translationFormat": 5}
///
/// A relay writes one for each [Translated] item of a delivery, and nothing
/// for the rest. It records no bytes a stranger sent and no clock, so the
/// same delivery translated again writes the same entries.
library;

import 'dart:convert' show jsonEncode, utf8;
import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart'
    show
        JsonObject,
        decodeJsonRefusingDuplicateKeysAndUnsafeIntegers,
        wholeNumber;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart'
    show Kind, SenderWritableKind;
import 'package:is_refusal_vocabulary/is_refusal_vocabulary.dart'
    show RefusablePart, Refusal;

import 'relayed_event.dart';
import 'translated_event.dart';
import 'translated_event_wire.dart';

/// The formats of a translation's entry this package reads, oldest first.
///
/// Any change to what an entry may hold bumps the format: a new or changed
/// field, a new translated-event case or field, a new value of a field that
/// takes a fixed set. A reader then tells an entry it can't read because it
/// is broken from one written by a newer vocabulary.
/// test/translation_format_test.dart pins what each format holds, so a
/// change that doesn't bump it fails there.
///
/// What never changes, in any format: the body is one JSON object, with an
/// integer `translationFormat`.
///
/// A reader reads every format of the current logbook lifetime, since
/// relays update after the docking station, so a new station meets older
/// entries. A new lifetime may drop formats no relay writes any more.
enum TranslationFormat {
  fifth(5);

  const TranslationFormat(this.number);

  /// The format as an entry names it.
  final int number;

  /// The format [encodeRelayedTranslations] writes.
  static const written = fifth;

  /// The format numbered [number]; null for none this package reads.
  static TranslationFormat? ofNumber(int number) {
    for (final format in values) {
      if (format.number == number) return format;
    }
    return null;
  }
}

/// The parts of a translation's entry its reader can refuse, beside the
/// translated event's own.
enum RelayedTranslationPart implements RefusablePart {
  body('entry', 'one JSON object'),
  translationFormat(
    'translationFormat',
    'a translation format: one this package reads, or a newer one',
  ),
  fields(
    'entry',
    'exactly `event`, `relayedEventBytesSha256` and `translationFormat`',
  ),
  relayedEventBytesSha256(
    'relayedEventBytesSha256',
    'a sha256 in lower-case hex',
  ),
  event('event', 'a translated event'),
  platform(
    'event',
    "a translated event naming only addresses and actors on the entry's "
        'own platform',
  );

  const RelayedTranslationPart(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}

/// What reading a translation's entry found: [EntryRead], with what was
/// read; [EntryRefused], an entry broken under a format this package reads;
/// or [EntryFormatNewerThanThisReads], an entry written by a newer
/// vocabulary, which only a newer reader can decide.
sealed class ReadOfRelayedTranslation {
  const ReadOfRelayedTranslation();
}

/// The entry, read.
final class EntryRead extends ReadOfRelayedTranslation {
  const EntryRead(this.value);

  final RelayedTranslation value;
}

/// The entry is broken under a format this package reads. A refusal is
/// final: no newer reader reads it either.
final class EntryRefused extends ReadOfRelayedTranslation {
  const EntryRefused(this.refusal);

  final Refusal refusal;
}

/// The entry is in [format], newer than any this package reads. It may be
/// perfectly good, so a reader decides nothing from it: it waits for a
/// newer vocabulary.
final class EntryFormatNewerThanThisReads extends ReadOfRelayedTranslation {
  const EntryFormatNewerThanThisReads(this.format);

  /// The format the entry names.
  final int format;

  /// The newest format this package reads.
  int get newestThisReads => TranslationFormat.values.last.number;
}

/// One translated event as a reader of the logbook gets it: its entry's
/// hash, its source, read from the entry's kind, the sha256 of the bytes
/// it was translated from, and the [event].
final class RelayedTranslation {
  const RelayedTranslation._({
    required this.entry,
    required this.source,
    required this.relayedEventBytesSha256,
    required this.event,
  });

  /// The entry's hash: what an admission and the turn made from it name
  /// the event by.
  final ObjectId entry;

  /// Where it came from, as its entry's kind says.
  final RelayedEventSource source;

  /// The sha256 of the delivery's bytes, as its translator read them.
  /// Several entries name the same one when a delivery held several events.
  final RelayedEventBytesSha256 relayedEventBytesSha256;

  final AddressedEvent event;

  /// The translation recorded at [entry], from its [kind] and [body]. Null
  /// when [kind] is no relayed event's.
  ///
  /// The entry's `translationFormat` is read first. A format newer than any
  /// this package reads is [EntryFormatNewerThanThisReads], whatever else
  /// the entry holds. A body that is not one JSON object with a whole number
  /// `translationFormat`, that names an older format this package no longer
  /// reads, that is broken under its format, or whose event names an
  /// address or actor of another platform than [kind]'s, is
  /// [EntryRefused].
  static ReadOfRelayedTranslation? read(
    ObjectId entry,
    Kind kind,
    Uint8List body,
  ) {
    final source = RelayedEventSource.ofKind(kind);
    if (source == null) return null;
    try {
      final json = _jsonObjectOf(body);
      final number =
          wholeNumber(json.raw(_translationFormatField)) ??
          (throw Refusal.of(RelayedTranslationPart.translationFormat));
      if (number > TranslationFormat.values.last.number) {
        return EntryFormatNewerThanThisReads(number);
      }
      final (bytesSha256, event) = switch (TranslationFormat.ofNumber(number)) {
        TranslationFormat.fifth => _decodeFifthFormat(json),
        null => throw Refusal.of(RelayedTranslationPart.translationFormat),
      };
      if (!_namesOnlyItsSource(event, source)) {
        throw Refusal.of(RelayedTranslationPart.platform);
      }
      return EntryRead(
        RelayedTranslation._(
          entry: entry,
          source: source,
          relayedEventBytesSha256: bytesSha256,
          event: event,
        ),
      );
    } on Refusal catch (refusal) {
      return EntryRefused(refusal);
    }
  }
}

/// What encoding a delivery's translations gave: [EntriesToWrite], or
/// [TranslationNamesAnotherPlatform], a translator bug, for which nothing is
/// written.
sealed class EncodedRelayedTranslations {
  const EncodedRelayedTranslations();
}

/// The entries a relay records, in the delivery's order: one for each
/// [Translated] item, each of kind `<source>-event`. Empty when the
/// delivery held no event.
///
/// A relay writes each as the start of a chain of its own, naming no
/// previous entry, and takes the logbook's refusal of a duplicate as
/// success with that entry's id. An entry's id covers its kind, previous
/// and body, so only then is the same delivery, sent again, the same
/// entry.
final class EntriesToWrite extends EncodedRelayedTranslations {
  EntriesToWrite._(List<(SenderWritableKind, Uint8List)> entries)
    : entries = List.unmodifiable(entries);

  final List<(SenderWritableKind, Uint8List)> entries;
}

/// The translated event at [item] names an address or actor on another
/// platform than the delivery's source, which [RelayedTranslation.read]
/// would refuse. The translator is wrong, and no entry of the delivery is
/// written.
final class TranslationNamesAnotherPlatform extends EncodedRelayedTranslations {
  const TranslationNamesAnotherPlatform._(this.item);

  /// The item's position in the delivery's translations.
  final int item;
}

/// The entries a relay records for [event], translated as [translations],
/// as [RelayedTranslation.read] reads each back. A [NothingToAdmit] or
/// [Unreadable] item leaves no entry. If any translated event fails the
/// check the reader applies, nothing is encoded.
EncodedRelayedTranslations encodeRelayedTranslations(
  RelayedEvent event,
  Translations translations,
) {
  final entries = <(SenderWritableKind, Uint8List)>[];
  for (final (item, translation) in translations.items.indexed) {
    if (translation case Translated(event: final translated)) {
      if (!_namesOnlyItsSource(translated, event.source)) {
        return TranslationNamesAnotherPlatform._(item);
      }
      entries.add((
        event.source.kind,
        utf8.encode(
          jsonEncode(
            JsonObject.of({
              _eventField: encodeTranslatedEvent(translated),
              _bytesSha256Field: event.bytesSha256.hex,
              _translationFormatField: TranslationFormat.written.number,
            }),
          ),
        ),
      ));
    }
  }
  return EntriesToWrite._(entries);
}

/// The platform check both the encoder and the reader apply: a relay
/// vouches only for its own platform's addresses and actors.
bool _namesOnlyItsSource(AddressedEvent event, RelayedEventSource source) =>
    event.namesOnly(source.platform);

const _translationFormatField = 'translationFormat';
const _bytesSha256Field = 'relayedEventBytesSha256';
const _eventField = 'event';

/// [body] as one JSON object; a refusal for anything else.
JsonObject _jsonObjectOf(Uint8List body) {
  final Object? json;
  try {
    json = decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(utf8.decode(body));
  } on FormatException {
    throw Refusal.of(RelayedTranslationPart.body);
  }
  return JsonObject.parse(json) ??
      (throw Refusal.of(RelayedTranslationPart.body));
}

/// [entry], in [TranslationFormat.fifth], read back; a [Refusal] for
/// anything that format doesn't hold.
(RelayedEventBytesSha256, AddressedEvent) _decodeFifthFormat(JsonObject entry) {
  const fields = {_translationFormatField, _bytesSha256Field, _eventField};
  if (entry.keys.length != fields.length || !fields.every(entry.has)) {
    throw Refusal.of(RelayedTranslationPart.fields);
  }
  final bytesSha256 = switch (entry.raw(_bytesSha256Field)) {
    final String hex => RelayedEventBytesSha256.parse(hex),
    _ => null,
  };
  final event = switch (JsonObject.parse(entry.raw(_eventField))) {
    final json? => decodeTranslatedEvent(json),
    null => throw Refusal.of(RelayedTranslationPart.event),
  };
  return (
    bytesSha256 ??
        (throw Refusal.of(RelayedTranslationPart.relayedEventBytesSha256)),
    event,
  );
}
