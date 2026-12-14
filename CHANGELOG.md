Each version is tagged `is_relayed_event_vocabulary-vX.Y.Z` on the commit it
is published from.

## 0.8.0

- Takes in the translated event from is_docking_station_api 0.30.0,
  unchanged in shape and wire: `TranslatesRelayedEvents`, `StepTaken` and
  its cases, `TranslatedEvent` and its cases, `WhetherForTheAgent`,
  `WhetherSaidByAPerson`, `encodeTranslatedEvent`, `decodeTranslatedEvent`
  and `translatedEventNodeShapes`. Also `HowCallSettingsWereChosen` and its
  cases, and `encodeCallSettings` and `decodeCallSettings`, which a
  translated event's settings choice carries.
- Takes in the refusal mechanism: `RefusalHoldingNoSentText`, `refused`,
  `parsedOrRefused` and `replacingForeignRefusal`, now typed on
  `RefusablePart`, an interface only an enum can implement.
  `TranslatedEventPart` names the parts of a translated event; a package
  that decodes other fields keeps its own enum implementing
  `RefusablePart`. is_docking_station_api's single `RefusedPart` enum is
  split in two this way.
- Three narrow libraries for code that must not load a decoder of what
  strangers sent, such as a follower of trajectories:
  `translated_event_case.dart` (`TranslatedEventCase`, now public),
  `call_settings.dart` and `refusal.dart`. None reaches the translated
  event's decoder or the relayed event's, and a test walks their imports to
  hold that.
- Requires is_annotation_shapes ^0.8.0, is_conversation_vocabulary ^0.11.0,
  is_model_vocabulary ^0.7.0 and is_shapes ^0.8.0, and is_content_id
  ^0.2.1.

## 0.7.0

- Requires is_logbook_format ^0.6.0. Nothing this package exports changes;
  the major-range move of a dependency is what makes this breaking, since a
  package taking both can only resolve one is_logbook_format.

## 0.6.0

- `EventKey.parse` accepts only 1 to 600 printable ASCII characters (`!` to
  `~`), where it accepted any non-empty text with no whitespace. Control,
  bidi and other invisible characters, non-ASCII text and keys longer than
  600 characters are now null.

## 0.5.0

- Requires checked_json ^0.6.0. Nothing this package exports changes, and
  `RelayedEvent.read` accepts and refuses the same bodies; the major-range
  move of a dependency is what makes this breaking, since a package taking
  both can only resolve one checked_json.

## 0.4.0

- Requires is_logbook_format ^0.5.0. Nothing this package exports changes;
  the major-range move of a dependency is what makes this breaking, since a
  package taking both can only resolve one is_logbook_format.

## 0.3.0

- Requires is_logbook_format ^0.4.0. Nothing this package exports changes;
  the major-range move of a dependency is what makes this breaking, since a
  package taking both can only resolve one is_logbook_format.

## 0.2.0

- Requires is_logbook_format ^0.3.0. Nothing this package exports changes;
  the major-range move of a dependency is what makes this breaking, since a
  package taking both can only resolve one is_logbook_format.

## 0.1.0

The relay wire, moved out of is_docking_station_api 0.18.0, so a relay
depends on this alone. Its wire is unchanged; one thing is stricter:
`RelayedEvent.bytes` is now a view no one can write through, so what a
relay recorded can't be changed under the entry that names it.

- `RelayedEventSource`, where an event came from, and the kind its relay
  records it as, `<source>-event`.
- `RelayedEvent`, an event as its relay recorded it, `{"at", "bytes"}`,
  made only by `RelayedEvent.read` from an entry's kind and body.
- `encodeRelayedEvent`, the kind and body a relay records.
- `EventKey`, one event's key within its address.

Depends on checked_json and the leaf type packages is_logbook_format ^0.2.0
(an entry's kind) and is_content_id ^0.2.0 (its hash, imported directly since
is_logbook_format 0.2.0 no longer re-exports it).
