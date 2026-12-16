/// A relayed delivery's whole entry: its head, its learnt line and its
/// evidence, as a relay writes it and a checker reads it.
///
/// The entry's kind is `<source>-event`. Its body is three parts:
///
///     {"headFormat": 1, "receivedAt": <UTC time>, "translations": [...]}\n
///     {...what the translator learnt...}\n
///     <evidence: the bytes the relay keeps of the delivery>
///
/// The two lines are compact JSON, which never holds a raw line end, so the
/// first line end ends the head and the second ends the learnt line. The
/// docking station reads the head alone (`RelayedTranslation.read`), a
/// relay its learnt line alone (`readRelayedLearnt`), and only a checker
/// reads the evidence, here.
library;

import 'dart:convert' show jsonEncode, utf8;
import 'dart:typed_data' show BytesBuilder, Uint8List;

import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_format/is_logbook_format.dart'
    show Kind, SenderWritableKind;

import 'delivery_lines.dart';
import 'refusal.dart';
import 'relayed_event.dart';
import 'relayed_translation.dart';
import 'translated_event.dart';

/// One delivery's whole entry: its [translation], what its translator
/// [learnt], and the [event] the translator read, evidence and all, so a
/// checker can translate it again and compare.
final class RelayedDelivery {
  const RelayedDelivery._({
    required this.translation,
    required this.learnt,
    required this.event,
  });

  final RelayedTranslation translation;

  /// The learnt line, for the translator's `learntFromJson`.
  final JsonObject learnt;

  /// The delivery as the translator read it.
  final RelayedEvent event;

  /// The delivery recorded at [entry], from its [kind] and [body]. Null when
  /// [kind] is no relayed delivery's. Its head reads as
  /// [RelayedTranslation.read] reads it; past a head that reads, a learnt
  /// line that is not one JSON object is [EntryRefused].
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
      final (_, afterHead) = splitLine(body, RelayedDeliveryPart.head);
      final (learnt, evidence) = splitLine(
        afterHead,
        RelayedDeliveryPart.learnt,
      );
      return EntryRead(
        RelayedDelivery._(
          translation: translation,
          learnt: jsonObjectLine(learnt, RelayedDeliveryPart.learnt),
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

/// The entry a relay records for [event], translated as [translations],
/// having taught its translator [learnt]: its kind, `<source>-event`, and
/// its body, as [RelayedDelivery.read] reads it back.
(SenderWritableKind, Uint8List) encodeRelayedDelivery(
  RelayedEvent event, {
  required Translations translations,
  required JsonObject learnt,
}) {
  final body = BytesBuilder(copy: false)
    ..add(
      utf8.encode(
        '${jsonEncode(encodeDeliveryHead(event.receivedAt, translations))}\n',
      ),
    )
    ..add(utf8.encode('${jsonEncode(learnt)}\n'))
    ..add(event.bytes);
  return (event.source.kind, body.takeBytes());
}
