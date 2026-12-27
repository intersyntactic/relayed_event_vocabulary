// The docking station decides once for each address and key, so a relay's
// translator must name both from the delivered bytes alone. These hold that
// compareEventIdentities finds a translator that doesn't, such as one that
// learns an address from an earlier delivery.
import 'dart:convert';
import 'dart:typed_data';

import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show AddressInExternalSystem;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

final _teams = RelayedEventSource.parse('teams')!;

/// [said], at [address] and under [key] when given.
MessageSaid _saidAt({AddressInExternalSystem? address, EventKey? key}) =>
    MessageSaid(
      addressInExternalSystem: address ?? said.addressInExternalSystem,
      containingAddress: said.containingAddress,
      addressedTo: said.addressedTo,
      postEndpoint: said.postEndpoint,
      key: key ?? said.key,
      node: said.node,
      conversationKind: said.conversationKind,
      forTheAgent: said.forTheAgent,
      byAPerson: said.byAPerson,
    );

/// A translator that names a chat by an alias once an earlier delivery has
/// told it the alias: what a translator must never do.
final class _LearningTranslator implements TranslatesRelayedEvents {
  final _aliases = <String, AddressInExternalSystem>{};

  @override
  RelayedEventSource get source => _teams;

  @override
  Translations translate(RelayedEvent event) {
    final text = utf8.decode(event.bytes);
    if (text.startsWith('alias ')) {
      final [chat, alias] = text.substring(6).split('=');
      _aliases[chat] = AddressInExternalSystem.parse(alias)!;
      return Translations.one(const NothingToAdmit());
    }
    return Translations.one(Translated(_saidAt(address: _aliases[text])));
  }
}

RelayedEvent _delivered(String text) =>
    RelayedEvent(source: _teams, bytes: Uint8List.fromList(utf8.encode(text)));

void main() {
  test('the same events at the same addresses and keys compare equal, '
      'whatever else differs', () {
    final first = Translations.of([
      Translated(said),
      const NothingToAdmit(),
      Translated(joined),
    ])!;
    final second = Translations.of([
      Translated(saidWith(forTheAgent: WhetherForTheAgent.notForTheAgent)),
      const Unreadable(),
      Translated(joined),
    ])!;
    expect(compareEventIdentities(first, second), isEmpty);
    expect(compareEventIdentities(first, first), isEmpty);
  });

  test('a different address or key at an item is found there', () {
    final other = AddressInExternalSystem.parse('teams:19:y')!;
    final otherKey = EventKey.parse('message:2')!;
    final first = Translations.of([Translated(said), Translated(said)])!;
    final second = Translations.of([
      Translated(_saidAt(address: other)),
      Translated(_saidAt(key: otherKey)),
    ])!;
    expect(compareEventIdentities(first, second), [
      (
        item: 0,
        first: (address: said.addressInExternalSystem, key: said.key),
        second: (address: other, key: said.key),
      ),
      (
        item: 1,
        first: (address: said.addressInExternalSystem, key: said.key),
        second: (address: said.addressInExternalSystem, key: otherKey),
      ),
    ]);
  });

  test('an event on one side and none on the other is found, including '
      'past the end of the shorter list', () {
    expect(
      compareEventIdentities(
        Translations.of([Translated(said), Translated(joined)])!,
        Translations.one(const NothingToAdmit()),
      ),
      [
        (
          item: 0,
          first: (address: said.addressInExternalSystem, key: said.key),
          second: null,
        ),
        (
          item: 1,
          first: (address: joined.addressInExternalSystem, key: joined.key),
          second: null,
        ),
      ],
    );
  });

  test('a translator that learns an address from an earlier delivery is '
      'caught: fresh and after learning, the same bytes differ', () {
    final message = _delivered('chat-1');
    final fresh = _LearningTranslator().translate(message);
    final taught = _LearningTranslator()
      ..translate(_delivered('alias chat-1=teams:19:alias'));
    expect(compareEventIdentities(fresh, taught.translate(message)), [
      isA<({int item, EventIdentity? first, EventIdentity? second})>()
          .having((d) => d.item, 'item', 0)
          .having(
            (d) => d.second?.address,
            'learnt address',
            AddressInExternalSystem.parse('teams:19:alias'),
          ),
    ]);
  });
}
