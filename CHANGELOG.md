Each version is tagged `is_relayed_event_vocabulary-vX.Y.Z` on the commit it
is published from.

## 0.1.0

The relay wire, moved out of is_docking_station_api 0.18.0 unchanged, so a
relay depends on this alone:

- `RelayedEventSource`, where an event came from, and the kind its relay
  records it as, `<source>-event`.
- `RelayedEvent`, an event as its relay recorded it, `{"at", "bytes"}`,
  made only by `RelayedEvent.read` from an entry's kind and body.
- `encodeRelayedEvent`, the kind and body a relay records.
- `EventKey`, one event's key within its address.

Depends on checked_json and the leaf type packages is_logbook_format and
is_content_id, for an entry's kind and hash.
