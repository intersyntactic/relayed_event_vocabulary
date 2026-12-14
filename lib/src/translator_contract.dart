/// What every translator promises a relay about its learnt line, checked.
///
/// A relay refuses to start on a learnt line its translator can't read
/// back, so a translator that breaks these keeps its relay down. Each
/// translator's own tests run [translatorContractBreaks] and expect none.
library;

import 'dart:convert' show jsonEncode;
import 'dart:typed_data' show Uint8List;

import 'refusal.dart';
import 'relayed_delivery.dart';
import 'relayed_event.dart';
import 'relayed_learning.dart';
import 'translated_event.dart';

/// Where [translator] breaks its contract with a relay, one line per break;
/// empty when it keeps it. [learnt] are the learnt values its own tests
/// can make, besides [TranslatesRelayedEvents.nothingLearnt].
///
/// Each learnt value must read back through the entry a relay writes as a
/// value that writes the same line again. And [TranslatesRelayedEvents.nothingLearnt]
/// must leave [TranslatesRelayedEvents.start] as it was, by `==`, which
/// for a memory type with no `==` of its own means returning it unchanged.
List<String> translatorContractBreaks<S, L>(
  TranslatesRelayedEvents<S, L> translator, {
  Iterable<L> learnt = const [],
}) {
  final breaks = <String>[];
  for (final (name, value) in [
    ('nothingLearnt', translator.nothingLearnt),
    for (final (i, value) in learnt.indexed) ('learnt[$i]', value),
  ]) {
    final line = translator.learntToJson(value);
    final (kind, body) = encodeRelayedDelivery(
      RelayedEvent(
        source: translator.source,
        receivedAt: DateTime.utc(2000),
        bytes: Uint8List(0),
      ),
      translations: Translations.one(const Unreadable()),
      learnt: line,
    );
    final L? back;
    try {
      back = switch (readRelayedLearnt(kind, body)) {
        final json? => translator.learntFromJson(json),
        null => null,
      };
    } on RefusalHoldingNoSentText {
      breaks.add('$name: its learnt line is not one JSON object');
      continue;
    }
    if (back == null) {
      breaks.add('$name: learntFromJson does not read back its learnt line');
    } else if (jsonEncode(translator.learntToJson(back)) != jsonEncode(line)) {
      breaks.add('$name: read back, it writes a different learnt line');
    }
  }
  if (translator.remember(translator.start, translator.nothingLearnt) !=
      translator.start) {
    breaks.add('nothingLearnt: remembering it changes the start');
  }
  return breaks;
}
