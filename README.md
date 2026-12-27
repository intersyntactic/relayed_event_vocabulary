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
- Hash the secret an approval card's button brings back once, before
  making the `RelayedEvent`, with `ApprovalCardSecret.parse(text)?.sha256`,
  and keep only the hash in its bytes. The translator reads that hash with
  `ApprovalCardSecretSha256.parse`. A hash looks just like a secret, so
  hashing it again fails nowhere, and no press would ever match its card.
  The other way round, `ApprovalCardSecretSha256.parse` on the press itself
  would record the secret. Always compute the hash from the button's
  secret, and never keep one the press supplies: hashes are in the logbook,
  so a press that could bring its own would need no secret.
- When the press has no well-formed secret, write no entry, and log that
  it had none, without the value it had.
- Name each event's address and key from the bytes the relay keeps, after
  any secret in them is hashed, and from nothing else, and
  run `compareEventIdentities` in its tests over every path a delivery can
  take in.
