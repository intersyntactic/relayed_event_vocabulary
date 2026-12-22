/// Where a relayed delivery came from, the delivery as its relay took it
/// in, and the key an event is decided once by.
library;

import 'dart:typed_data' show Uint8List;

import 'package:is_conversation_vocabulary/post_endpoint.dart'
    show PlatformName;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart'
    show Kind, SenderWritableKind;

/// Where relayed events come from: the [platform] whose relay records them,
/// such as `teams`.
///
/// Its relay records each event as an entry of [kind], `<source>-event`. The
/// logbook's sender table lets one user write each kind, so an event's
/// source is vouched for by who may write its kind, never by its body.
final class RelayedEventSource {
  const RelayedEventSource._(this.platform);

  /// The source of [platform]'s relay.
  const RelayedEventSource.of(PlatformName platform) : this._(platform);

  /// The platform whose relay records these events. Every address a
  /// translation of one names is on it.
  final PlatformName platform;

  /// The source, as text.
  String get value => platform.value;

  /// [s] as a source; null unless it is a platform's name.
  static RelayedEventSource? parse(String s) => switch (PlatformName.parse(s)) {
    final platform? => RelayedEventSource._(platform),
    null => null,
  };

  /// The source whose relay records entries of [kind]; null when [kind] is
  /// not a relayed event's.
  static RelayedEventSource? ofKind(Kind kind) {
    final name = kind.name;
    if (!name.endsWith(_suffix)) return null;
    return parse(name.substring(0, name.length - _suffix.length));
  }

  /// The kind its relay records each delivery as, one a sender may write:
  /// no kind only the logbook service writes ends in `-event`.
  SenderWritableKind get kind => Kind.parse('$value$_suffix')!;

  static const _suffix = '-event';

  @override
  bool operator ==(Object other) =>
      other is RelayedEventSource && other.platform == platform;

  @override
  int get hashCode => platform.hashCode;

  @override
  String toString() => value;
}

/// One delivery as its relay took it in, which its translator reads: where
/// it came from, when the relay received it, and what the relay keeps of
/// it.
final class RelayedEvent {
  RelayedEvent({
    required this.source,
    required DateTime receivedAt,
    required Uint8List bytes,
  }) : receivedAt = receivedAt.toUtc(),
       bytes = Uint8List.fromList(bytes).asUnmodifiableView();

  /// Where it came from.
  final RelayedEventSource source;

  /// The relay's own clock when it received the delivery, in UTC. Nothing
  /// orders or deduplicates by it: the docking station decides by logbook
  /// order, and each [EventKey] once.
  final DateTime receivedAt;

  /// What the relay keeps of the delivery: the bytes as they came, or the
  /// fields its translator reads, where the rest can carry credentials. Only
  /// the source's translator knows which, and reads them. A copy no one can
  /// write through.
  final Uint8List bytes;
}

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
