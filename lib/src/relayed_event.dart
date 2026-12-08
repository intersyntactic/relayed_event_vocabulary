/// The relay wire: where an event came from, what its relay recorded of it,
/// and the key it is decided once by.
///
/// A relay writes each event it takes in as a logbook entry with
/// [encodeRelayedEvent]; whoever reads the logbook gets it back with
/// [RelayedEvent.read]. Only the entry's kind says where it came from.
library;

import 'dart:convert' show base64Decode, base64Encode, jsonEncode, utf8;
import 'dart:typed_data' show Uint8List;

import 'package:checked_json/checked_json.dart'
    show decodeJsonRefusingDuplicateKeysAndUnsafeIntegers;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_format/is_logbook_format.dart' show Kind;

/// Where relayed events come from, such as `teams`: a lowercase letter, then
/// lowercase letters, digits and `-`, as an address in an external system
/// starts.
///
/// Its relay records each event as an entry of [kind], `<source>-event`. The
/// logbook's sender table lets one user write each kind, so an event's
/// source is vouched for by who may write its kind, never by its body.
final class RelayedEventSource {
  const RelayedEventSource._(this.value);

  /// The source, as text.
  final String value;

  /// [s] as a source; null unless it is one.
  static RelayedEventSource? parse(String s) =>
      _name.hasMatch(s) ? RelayedEventSource._(s) : null;

  /// The source whose relay records entries of [kind]; null when [kind] is
  /// not a relayed event's.
  static RelayedEventSource? ofKind(Kind kind) {
    final name = kind.name;
    if (!name.endsWith(_suffix)) return null;
    return parse(name.substring(0, name.length - _suffix.length));
  }

  /// The kind its relay records each event as.
  Kind get kind => Kind.parse('$value$_suffix')!;

  static final _name = RegExp(r'^[a-z][a-z0-9-]*$');
  static const _suffix = '-event';

  @override
  bool operator ==(Object other) =>
      other is RelayedEventSource && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// One event, as a reader of the logbook gets it: its entry's hash, its
/// source, read from the entry's kind, and what its relay recorded,
/// `{"at", "bytes"}`.
///
/// Only [RelayedEvent.read] makes one, from the entry's kind and body as
/// recorded. A relay writes one with [encodeRelayedEvent].
final class RelayedEvent {
  const RelayedEvent._({
    required this.entry,
    required this.at,
    required this.source,
    required this.bytes,
  });

  /// The entry's hash: what an admission and the turn made from it name
  /// the event by.
  final ObjectId entry;

  /// The time its relay recorded with the event: the relay's own clock when
  /// it took the event in, or a time the source gave. Nothing here orders or
  /// deduplicates by it. A redelivery may be a new entry, and the docking
  /// station decides each [EventKey] once.
  final DateTime at;

  /// Where it came from, as its entry's kind says.
  final RelayedEventSource source;

  /// What the source's relay recorded of the event: the bytes as they came,
  /// or the fields its translator reads, where the rest can carry
  /// credentials. Only that source's translator knows which, and reads them.
  /// A view no one can write through, so they stay what [entry] recorded.
  final Uint8List bytes;

  /// The event recorded at [entry], from its [kind] and [body] as the relay
  /// recorded them. Null for anything else: a kind that is no relayed
  /// event's, or a body that isn't exactly `{"at", "bytes"}`. It is our own
  /// wire, read strictly.
  static RelayedEvent? read(ObjectId entry, Kind kind, Uint8List body) {
    final source = RelayedEventSource.ofKind(kind);
    if (source == null) return null;
    final Object? json;
    try {
      json = decodeJsonRefusingDuplicateKeysAndUnsafeIntegers(
        utf8.decode(body),
      );
    } on FormatException {
      return null;
    }
    if (json case {'at': final String at, 'bytes': final String bytes}
        when json.length == 2) {
      final when = DateTime.tryParse(at);
      final Uint8List raw;
      try {
        raw = base64Decode(bytes);
      } on FormatException {
        return null;
      }
      if (when == null) return null;
      return RelayedEvent._(
        entry: entry,
        at: when,
        source: source,
        bytes: raw.asUnmodifiableView(),
      );
    }
    return null;
  }
}

/// The entry a relay records for [bytes] from [source], taken in [at]: its
/// kind, `<source>-event`, and its body, `{"at", "bytes"}`, as
/// [RelayedEvent.read] reads them back.
(Kind, Uint8List) encodeRelayedEvent(
  RelayedEventSource source, {
  required DateTime at,
  required Uint8List bytes,
}) => (
  source.kind,
  utf8.encode(
    jsonEncode({
      'at': at.toUtc().toIso8601String(),
      'bytes': base64Encode(bytes),
    }),
  ),
);

/// One event's key within its address, in the module's own terms. Not
/// a message's id: an edit is a second event about the same message.
final class EventKey {
  const EventKey._(this.value);

  /// The key, as text.
  final String value;

  /// [s] as an event key; null unless it is 1 to 600 printable ASCII
  /// characters, `!` to `~`. A key is built from ids the sender supplies, so
  /// this keeps control, bidi and other invisible characters, and text of
  /// any size, out of everything that stores or prints it. 600 fits a kind
  /// prefix before a 512-character id.
  static EventKey? parse(String s) => _key.hasMatch(s) ? EventKey._(s) : null;

  static final _key = RegExp(r'^[\x21-\x7e]{1,600}$');

  @override
  bool operator ==(Object other) => other is EventKey && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
