# is_relayed_event_vocabulary

A relay's entries: each event its translator made of a delivery, in the
docking station's terms, naming the delivery by the sha256 of its bytes,
with the reader the docking station uses and the identity check a relay's
tests run.

## What a relay must do

- Treat `TranslationNamesAnotherPlatform` from `encodeRelayedTranslations`
  as its translator's bug: log it where someone will see it, since the
  station would refuse what it names.
- Write each entry `encodeRelayedTranslations` gives as the start of a
  chain of its own: no previous entry. A logbook entry's id is the sha256
  of its kind, previous and body, so only a chain start makes the same
  delivery, sent again, the same entry.
- Take the logbook's refusal of a duplicate (`AlreadyRecorded` from the
  client) as success, with that entry's id. That is how a retry is held
  once: the logbook refuses the second, it never stores it.
- Hash the secret an approval card's button brings back before keeping
  anything of the press, so neither its store nor its entry holds the
  secret. A press with no well-formed secret is no verdict: log it, without
  the value, and give `NothingToAdmit`.
- Name each event's address and key from the delivered bytes alone, and
  run `compareEventIdentities` in its tests over every path a delivery can
  take in.
