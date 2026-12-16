/// A relayed delivery's whole entry: its head and its evidence, as a relay
/// writes it and a checker reads it.
///
/// The entry's kind is `<source>-event`. Its body is two parts:
///
///     {"headFormat": 2, "receivedAt": <UTC time>, "translations": [...]}\n
///     <evidence: the bytes the relay keeps of the delivery>
///
/// The head is compact JSON, which never holds a raw line end, so the first
/// line end ends it. The docking station reads the head alone
/// (`RelayedTranslation.read`), and only a checker reads the evidence,
/// here.
library;

import 'dart:convert' show jsonEncode, utf8;
import 'dart:typed_data' show BytesBuilder, Uint8List;

import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart'
    show Kind, SenderWritableKind;

import 'delivery_lines.dart';
import 'refusal.dart';
import 'relayed_event.dart';
import 'relayed_translation.dart';
import 'translated_event.dart';

/// One delivery's whole entry: its [translation] and the [event] the
/// translator read, evidence and all, so a checker can translate it again
/// and compare.
final class RelayedDelivery {
  const RelayedDelivery._({required this.translation, required this.event});

  final RelayedTranslation translation;

  /// The delivery as the translator read it.
  final RelayedEvent event;

  /// The delivery recorded at [entry], from its [kind] and [body]. Null when
  /// [kind] is no relayed delivery's. Its head reads as
  /// [RelayedTranslation.read] reads it, and everything after the head's
  /// line end is the evidence.
  static ReadOfRelayedEntry<RelayedDelivery>? read(
    ObjectId entry,
    Kind kind,
    Uint8List body,
  ) => switch (RelayedTranslation.read(entry, kind, body)) {
    null => null,
    EntryRead(value: final translation) => _readPastHead(translation, body),
    EntryRefused(:final refusal) => EntryRefused(refusal),
    EntryHeadNewerThanThisReads(:final format) => EntryHeadNewerThanThisReads(
      format,
    ),
  };

  static ReadOfRelayedEntry<RelayedDelivery> _readPastHead(
    RelayedTranslation translation,
    Uint8List body,
  ) {
    try {
      final (_, evidence) = splitLine(body, RelayedDeliveryPart.head);
      return EntryRead(
        RelayedDelivery._(
          translation: translation,
          event: RelayedEvent(
            source: translation.source,
            receivedAt: translation.receivedAt,
            bytes: evidence,
          ),
        ),
      );
    } on RefusalHoldingNoSentText catch (refusal) {
      return EntryRefused(refusal);
    }
  }
}

/// The entry a relay records for [event], translated as [translations]:
/// its kind, `<source>-event`, and its body, as [RelayedDelivery.read]
/// reads it back.
(SenderWritableKind, Uint8List) encodeRelayedDelivery(
  RelayedEvent event, {
  required Translations translations,
}) {
  final body = BytesBuilder(copy: false)
    ..add(
      utf8.encode(
        '${jsonEncode(encodeDeliveryHead(event.receivedAt, translations))}\n',
      ),
    )
    ..add(event.bytes);
  return (event.source.kind, body.takeBytes());
}
