Each version is tagged `is_relayed_event_vocabulary-vX.Y.Z` on the commit it
is published from.

## 0.13.0

- A relay records one entry for each event it translated, and nothing
  else: no delivery head, no evidence, no time received. Its kind is still
  `<source>-event`, and its body is one JSON object,
  `{"event": <translated event>, "relayedEventBytesSha256": <hex>,
  "translationFormat": 5}`. `encodeRelayedTranslations(event,
  translations)` returns `EntriesToWrite`, one `(kind, body)` for each
  `Translated` item, in order (`NothingToAdmit` and `Unreadable` items
  leave none), or `TranslationNamesAnotherPlatform` with the item's
  position when any event fails the reader's platform check, so a relay
  finds its translator's bug instead of writing an entry the station
  refuses. Nothing of that delivery is encoded. With no clock
  and no stranger's bytes in it, the same delivery translated again writes
  the same entries. A relay writes each as a chain start and takes the
  logbook's duplicate refusal as success, so a source's retry is held
  once (README, "What a relay must do").
- `RelayedTranslation` is one event: `entry`, `source`,
  `relayedEventBytesSha256` and `event`. `RelayedTranslation.read` returns
  a `ReadOfRelayedTranslation`: `EntryRead`, `EntryRefused` or
  `EntryFormatNewerThanThisReads`. The format is `TranslationFormat`, named
  by `translationFormat`; the first is 5, and every delivery head is
  refused. Refusals name a `RelayedTranslationPart`.
- `RelayedDelivery`, `encodeRelayedDelivery`, `encodeDeliveryHead`,
  `DeliveryHeadFormat`, `RelayedDeliveryPart`, `ReadOfRelayedEntry`,
  `EntryHeadNewerThanThisReads` and `RelayedTranslation.receivedAt` and
  `.translations` are gone. So is `RelayedEvent.receivedAt`: a translator
  reads only the delivered bytes.
- `RelayedEvent.bytesSha256` is a `RelayedEventBytesSha256`, an
  is_content_id `Sha256Name` of the bytes the translator read, and the
  name a relay keeps those bytes under for a later check.
- An event's address and key must be made from the delivered bytes alone,
  never from earlier deliveries or a lookup, since the docking station
  decides once for each pair. `compareEventIdentities(first, second)` lists
  each item where two translations of the same delivery name different
  identities, for a relay's tests to run over every path it takes in.
- Requires is_conversation_vocabulary ^0.17.0 and checked_json ^0.7.7. A translated event's
  `postEndpoint` is that package's one `PostEndpoint`: the conversation's
  platform, an open `PlatformName`, and its pinned values, written
  `{"platform": <source>, "pinned": {<name>: <value>, ...}}`. It names no
  post shape; the address a post may go to is the shape's, checked when a
  post is granted.
- A relay vouches only for its own platform's addresses and actors.
  `RelayedTranslation.read` refuses an entry whose event names an address,
  containing address, post endpoint or actor of a platform other than the
  entry's source, such as a `teams-event` entry naming a `slack:` address
  or author. The actors are `addressedTo`, `from`, the joiners and the
  known author of a message quoted, or quoted by an edit
  (`AddressedEvent.actors`). The refusal is
  `RelayedTranslationPart.platform`; `AddressedEvent.namesOnly` is the
  check.
- Requires is_node_vocabulary ^0.1.1, for `ActorId.source`.
- Requires is_logbook_vocabulary ^0.12.0 and is_model_vocabulary ^0.11.1.
  Nothing this package takes from either has changed.
- `ShownMessageJudged.to` is a `ServerAssignedMessageId`: the id the
  platform's server gave the agent's post, exactly as its posting side
  records it. A reader matches it within the trajectory the verdict was
  admitted onto, never by the id alone, which some platforms repeat across
  conversations. It was a `SourceMessageId`. A verdict is no longer an
  `EventAboutEarlierMessage`: it names a post, not a message someone said,
  and goes on the trajectory open at its address. `TranslatedEventPart.to`
  says "a message id its server assigned".
- `RelayedEventSource` holds the conversation vocabulary's `PlatformName`,
  as `platform`, and `RelayedEventSource.of` makes one from it. A source is
  now parsed as a platform name: words of lowercase letters and digits
  joined by single hyphens, at most 32 characters, so `teams-` and
  `teams--x` are no longer sources.
- `ShownMessageJudged` is a press on an approval card's button. It is built
  from `button`, conversation's `CardButton`, and `verdict` follows from it:
  `ApprovedVerdict` or `HeldOffVerdict`, written as before. A
  `ProposedCorrectionVerdict` is refused: no approval card button makes
  one, and its inputs could carry the button's secret.
- `ShownMessageJudged.approvalCardSecretSha256` is required: the sha256 of
  the secret the pressed button brought back, conversation's
  `ApprovalCardSecretSha256`. Each button of a card has its own secret, and
  a reader accepts a press only when this is the hash of the pressed
  button's. The README says how a relay makes it, once. A press with no
  well-formed secret is no verdict and leaves no entry.
- Refusals come from is_refusal_vocabulary ^0.2.0: every decoder here
  throws its sealed `Refusal`, made by `Refusal.of` from this package's
  `TranslatedEventPart` or `RelayedTranslationPart`, and `RefusablePart`,
  `replacingForeignRefusal` and `parsedOrRefused` are its. This package's
  `RefusalHoldingNoSentText`, `refused` and own copies of those are gone,
  and nothing re-exports them: import is_refusal_vocabulary. The message is
  unchanged (`` `field` is not wanted ``); `toString` now starts
  `Refusal:`, and `parsedOrRefused` also replaces a foreign
  `FormatException` thrown by its parse.
- is_web_address_vocabulary is no longer a dev dependency.

## 0.12.0

- Requires is_conversation_vocabulary ^0.14.0, is_model_vocabulary ^0.10.0
  and checked_json ^0.7.6. A sign-in is now an account: the call settings a
  person chooses are a `ModelAndAccount`, and their wire field is
  `settings.account` (it was `settings.signIn`). The refusal says "a model
  and its account".
- The head is format 3, and format 2 is refused, since its call settings
  name a sign-in. A relay writes format 3 from this version.

## 0.11.0

- Requires checked_json ^0.7.5, is_conversation_vocabulary ^0.13.0,
  is_node_vocabulary ^0.1.0 (in place of is_shapes), is_model_vocabulary
  ^0.8.0 and is_logbook_vocabulary ^0.11.0 (is_logbook_format renamed, in
  its place). A relay moves with all of them, since their types are in
  this package's API.
- is_annotation_shapes is gone: `VerdictOnShownMessage` and its cases come
  from is_conversation_vocabulary, where `ProposedCorrectionVerdict.inputs`
  is `Map<InputFieldId, ReceivedText>`. `UserSaid.text` and `Edited.text`
  are `ReceivedText` there too, built by
  `ReceivedText.withBadCharactersReplaced`, so a translated event holds no
  text that can't be encoded. The agent's outgoing message is a post:
  `ReplyEndpoint` is `PostEndpoint`.
- A translated event's JSON is written with its keys sorted, as checked_json
  0.7 writes every object. Readers are unaffected.
- `headFormat` is read as a whole number, so `2.0` reads as format 2 on the
  VM as it already did on the web.
- A translated event's `conversationEndpoint` field is `postEndpoint`, on
  the wire and as `AddressedEvent.postEndpoint`, of type `PostEndpoint`;
  its refusal part is `TranslatedEventPart.postEndpoint` ("a post
  endpoint").
- Translators are stateless. `TranslatesRelayedEvents` has no type
  parameters: it is `source` and `Translations translate(RelayedEvent
  event)`. `start`, `remember`, `nothingLearnt`, `learntFromJson` and
  `learntToJson` are gone, and so is `translatorContractBreaks`, which
  checked only the learnt line.
- A delivery's entry is its head line, then the evidence: the learnt line
  is gone. `encodeRelayedDelivery(event, translations:)` takes no
  `learnt`. `readRelayedLearnt`, the `relayed_learning.dart` library,
  `RelayedDelivery.learnt` and `RelayedDeliveryPart.learnt` are gone.
- The head is format 2 (`DeliveryHeadFormat.second`), for both changes: it
  holds `postEndpoint` where format 1 held `conversationEndpoint`, and no
  learnt line follows it. Any change to what follows the head now bumps
  the format too. Format 1 is dropped with the new logbook lifetime: a head
  naming it is refused, and a 0.10.0 reader meeting a format-2 head returns
  `EntryHeadNewerThanThisReads` before reading past it.

## 0.10.0

- A delivery's head names its format: `{"headFormat": 1, "receivedAt",
  "translations"}`. `DeliveryHeadFormat` lists the formats this package
  reads, and `encodeDeliveryHead` writes `DeliveryHeadFormat.written`. Any
  change to what a head may hold bumps it; test/head_format_test.dart pins
  what each format holds, so a change that doesn't bump it fails there.
- `RelayedTranslation.read` and `RelayedDelivery.read` return a
  `ReadOfRelayedEntry<T>`: `EntryRead` with what was read, `EntryRefused`
  for an entry broken under a format this package reads, or
  `EntryHeadNewerThanThisReads` for a head in a format newer than it reads,
  which may be perfectly good and must not be decided. They no longer
  throw. A switch over the result is exhaustive, so a reader can't take
  "newer" for "broken". Null still means a kind that is no relayed
  delivery's.
- `decodeDeliveryHead` is no longer public.
- `WhetherForTheAgent`: `repliesToTheAgent` is gone. Its Slack half, a
  message in a thread the agent posted in, is the docking station's to
  decide from its open trajectories. Its WhatsApp half is the new
  `quotesAPostOfTheAgents` (`quotes-a-post-of-the-agents`): the message
  quotes, or is the platform's own reply to, a message the agent's
  account posted. `neitherMentionsNorRepliesToTheAgent` is now
  `notForTheAgent` (`not-for-the-agent`). The agent's own message is a
  post, never a reply, in the docs too.
- A translated event's `replyEndpoint` field is `conversationEndpoint`, on
  the wire and as `AddressedEvent.conversationEndpoint`; its refusal part is
  `TranslatedEventPart.conversationEndpoint`. Its type is still
  is_conversation_vocabulary's `ReplyEndpoint`, whose own rename changes no
  byte of a head.

## 0.9.0

- Requires is_logbook_format ^0.9.0. `RelayedEventSource.kind` is now a
  `SenderWritableKind`, since a relay writes it; no kind only the logbook
  service writes ends in `-event`.
- A relay records one entry per delivery, of kind `<source>-event` as
  before, whose body is a head line, a learnt line, then the evidence:
  `{"receivedAt", "translations"}`, then what the translator learnt as one
  JSON object, then the bytes the relay keeps, raw. `encodeRelayedDelivery`
  writes it.
- Three readers, each reading only as far as it needs:
  `RelayedTranslation.read` the head (the docking station), which never
  reaches the learnt line or the evidence; `readRelayedLearnt` the learnt
  line (a relay rebuilding its memory), which steps over the head without
  parsing it; `RelayedDelivery.read` all of it (a checker). The head and
  the learnt line are read strictly: an unknown or missing key, a line
  that isn't one JSON object, or a head with no line end is a
  `RefusalHoldingNoSentText` naming a `RelayedDeliveryPart`.
- Two narrow libraries, `relayed_translation.dart` and
  `relayed_learning.dart`, with a test walking each one's imports.
- `TranslatesRelayedEvents<S, L>` translates a delivery once, at receipt,
  with `translate(S, RelayedEvent) -> (Translations, L)`, and moves its
  memory only by `remember(S, L)`, over the learnt lines the logbook hands
  back. `learntFromJson` and `learntToJson` are the translator's own.
  `nothingLearnt` is what a relay records when `translate` throws, and
  `translatorContractBreaks` checks that every learnt value reads back
  through the entry and that `nothingLearnt` leaves the start as it was;
  each translator's tests expect it to find none.
  `step`, `StepTaken`, `EventTranslated`, `EventUnreadable` and
  `TranslatorBehindRelay` are gone.
- `Translation` is `Translated(AddressedEvent)`, `NothingToAdmit` or
  `Unreadable`, and `Translations` is one or more of them, in a delivery's
  order. `TranslatedEvent` is gone; `AddressedEvent` is the root of the
  translated event's cases.
- `RelayedEvent` is the delivery as a translator reads it, with a public
  constructor: `source`, `receivedAt` (the relay's own clock, in UTC; was
  `at`) and `bytes`. It no longer names an entry. `RelayedEvent.read` and
  `encodeRelayedEvent` are gone.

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
