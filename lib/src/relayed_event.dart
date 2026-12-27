/// Where a relayed delivery came from, the delivery as its relay took it
/// in, its bytes' sha256, and the key an event is decided once by.
library;

import 'dart:typed_data' show Uint8List;

import 'package:is_content_id/is_content_id.dart' show Sha256Name, sha256;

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
/// it came from and what the relay keeps of it.
///
/// It holds no clock: a relay may give a translator the same delivery
/// again, from its store of what it received, and must get the same
/// translations back.
final class RelayedEvent {
  RelayedEvent({required this.source, required Uint8List bytes})
    : bytes = Uint8List.fromList(bytes).asUnmodifiableView();

  /// Where it came from.
  final RelayedEventSource source;

  /// What the relay keeps of the delivery: the bytes as they came, or the
  /// fields its translator reads, where the rest can carry credentials. Only
  /// the source's translator knows which, and reads them. A press on an
  /// approval card is never kept as it came: the relay puts the sha256 of
  /// its button's secret in the secret's place first, since the card may
  /// still be open while these are kept. A copy no one can write through.
  final Uint8List bytes;

  /// The sha256 of [bytes], which each of its translations' entries names.
  late final RelayedEventBytesSha256 bytesSha256 = RelayedEventBytesSha256._(
    sha256(bytes),
  );
}

/// The sha256 of a [RelayedEvent]'s bytes: how a translation's entry names
/// the delivery it was made from. A relay keeps those bytes for a while
/// under it, so a translation can be checked by translating them again.
final class RelayedEventBytesSha256 extends Sha256Name {
  RelayedEventBytesSha256._(super.digest);

  /// [s] read back from text; null unless it is a sha256 in lower-case hex.
  static RelayedEventBytesSha256? parse(String s) =>
      switch (Sha256Name.digestOfHex(s)) {
        final digest? => RelayedEventBytesSha256._(digest),
        null => null,
      };
}

/// One event's key within its address, in the module's own terms. Not
/// a message's id: an edit is a second event about the same message.
///
/// An event's address and key are made from the delivered bytes alone,
/// never from what the translator learnt from earlier deliveries or looked
/// up elsewhere: the docking station decides once for each address and key,
/// so the same event delivered twice must name the same pair both times.
/// `compareEventIdentities` is how a relay's tests check that.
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
