Each version is tagged `is_relayed_event_vocabulary-vX.Y.Z` on the commit it
is published from.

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
