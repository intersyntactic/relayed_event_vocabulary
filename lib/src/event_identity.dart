/// What the docking station decides each event once by, and the check that
/// a translator names it from the delivered bytes alone.
library;

import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show AddressInExternalSystem;

import 'relayed_event.dart' show EventKey;
import 'translated_event.dart';

/// An event's address and key: the docking station decides once for each.
typedef EventIdentity = ({AddressInExternalSystem address, EventKey key});

/// The identity of [translation]'s event; null when it is no [Translated],
/// since nothing else is recorded.
EventIdentity? eventIdentityOf(Translation translation) =>
    switch (translation) {
      Translated(:final event) => (
        address: event.addressInExternalSystem,
        key: event.key,
      ),
      NothingToAdmit() || Unreadable() => null,
    };

/// Each item where [first] and [second] name different event identities,
/// by its position in the delivery; empty when they name the same ones.
///
/// For a relay's tests: translate the same delivery twice along every path
/// it can take in, such as by a fresh translator and by one that has seen
/// earlier deliveries, and expect this to be empty. An item past the end of
/// the shorter list has a null identity.
List<({int item, EventIdentity? first, EventIdentity? second})>
compareEventIdentities(Translations first, Translations second) {
  final length = first.items.length > second.items.length
      ? first.items.length
      : second.items.length;
  EventIdentity? at(Translations translations, int item) =>
      item < translations.items.length
      ? eventIdentityOf(translations.items[item])
      : null;
  return [
    for (var item = 0; item < length; item++)
      if (at(first, item) case final a when a != at(second, item))
        (item: item, first: a, second: at(second, item)),
  ];
}
