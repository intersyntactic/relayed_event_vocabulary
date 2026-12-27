// One translated event of each case, for the tests to write and read back.
import 'dart:typed_data';

import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show
        AddressInExternalSystem,
        ApprovalCardSecret,
        CardButton,
        PlatformName,
        ConversationKind,
        Deleted,
        Edited,
        PinName,
        PostEndpoint,
        ReceivedText,
        ServerAssignedMessageId,
        SourceMessageId,
        UserSaid;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart'
    show SenderWritableKind;
import 'package:is_model_vocabulary/is_model_vocabulary.dart'
    show Effort, ModelAndAccount, ModelName;
import 'package:is_account_vocabulary/is_account_vocabulary.dart' show Account;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart'
    show ActorId, TrajectoryId;

final trajectoryHex = 'c' * 64;
final addressInExternalSystem = AddressInExternalSystem.parse(
  'teams:19:x;messageid=1',
)!;
final containingAddress = AddressInExternalSystem.parse('teams:19:x')!;
final key = EventKey.parse('message:1')!;
final from = ActorId.parse('teams:t/p')!;
final bot = ActorId.parse('teams:t/bot:app')!;
final message = SourceMessageId.parse('19:x;messageid=1|1')!;
final postEndpoint = PostEndpoint.of(PlatformName.parse('teams')!, {
  PinName.parse('serviceUrl')!: 'https://smba.trafficmanager.net/amer/',
  PinName.parse('conversation')!: '19:x',
})!;

final said = MessageSaid(
  addressInExternalSystem: addressInExternalSystem,
  containingAddress: containingAddress,
  addressedTo: bot,
  postEndpoint: postEndpoint,
  key: key,
  node: UserSaid(
    author: from,
    source: message,
    text: ReceivedText.withBadCharactersReplaced('hi'),
  ),
  conversationKind: ConversationKind.groupChat,
  forTheAgent: WhetherForTheAgent.mentionsTheAgent,
  byAPerson: WhetherSaidByAPerson.saidByAPerson,
);

/// [said] with each field given, and the rest as [said] has them.
MessageSaid saidWith({
  ConversationKind? conversationKind,
  WhetherForTheAgent? forTheAgent,
  WhetherSaidByAPerson? byAPerson,
}) => MessageSaid(
  addressInExternalSystem: said.addressInExternalSystem,
  containingAddress: said.containingAddress,
  addressedTo: said.addressedTo,
  postEndpoint: said.postEndpoint,
  key: said.key,
  node: said.node,
  conversationKind: conversationKind ?? said.conversationKind,
  forTheAgent: forTheAgent ?? said.forTheAgent,
  byAPerson: byAPerson ?? said.byAPerson,
);

final joined = ActorsJoinedAddress.of(
  addressInExternalSystem: containingAddress,
  containingAddress: null,
  addressedTo: null,
  postEndpoint: null,
  from: from,
  key: key,
  joiners: [from, ActorId.parse('teams:bot')!],
)!;

final choseSettings = PersonChoseCallSettings(
  addressInExternalSystem: addressInExternalSystem,
  containingAddress: containingAddress,
  addressedTo: bot,
  postEndpoint: postEndpoint,
  from: from,
  key: key,
  on: message,
  settings: ModelAndAccount(
    account: Account.parse('cam-chatgpt')!,
    model: ModelName.parse('gpt-6.2-sol')!,
  ),
  effort: Effort.high,
  how: const ChosenInDialog(),
);

/// One translated event of each admissible case.
final translatedEvents = <AdmissibleEvent>[
  said,
  MessageChanged(
    addressInExternalSystem: addressInExternalSystem,
    containingAddress: containingAddress,
    addressedTo: bot,
    postEndpoint: postEndpoint,
    from: from,
    key: key,
    message: message,
    change: Edited(text: ReceivedText.withBadCharactersReplaced('hello')),
  ),
  MessageChanged(
    addressInExternalSystem: addressInExternalSystem,
    containingAddress: null,
    addressedTo: null,
    postEndpoint: null,
    from: null,
    key: key,
    message: message,
    change: const Deleted(),
  ),
  joined,
  ShownMessageJudged(
    addressInExternalSystem: addressInExternalSystem,
    containingAddress: containingAddress,
    addressedTo: bot,
    postEndpoint: postEndpoint,
    from: from,
    key: key,
    to: ServerAssignedMessageId.parse('1700000000000')!,
    approvalCardSecretSha256: ApprovalCardSecret.parse('e' * 64)!.sha256,
    button: CardButton.approve,
  ),
  ShownMessageJudged(
    addressInExternalSystem: addressInExternalSystem,
    containingAddress: containingAddress,
    addressedTo: bot,
    postEndpoint: postEndpoint,
    from: from,
    key: key,
    to: ServerAssignedMessageId.parse('1700000000000')!,
    approvalCardSecretSha256: ApprovalCardSecret.parse('d' * 64)!.sha256,
    button: CardButton.refuse,
  ),
  choseSettings,
];

final closeAsked = PersonAskedToCloseTrajectory(
  addressInExternalSystem: addressInExternalSystem,
  containingAddress: containingAddress,
  addressedTo: bot,
  postEndpoint: postEndpoint,
  from: from,
  key: EventKey.parse('invoke:1')!,
  message: message,
  trajectory: TrajectoryId.parse(trajectoryHex)!,
);

/// Every addressed case: the admissible ones and a close.
final everyAddressedEvent = <AddressedEvent>[...translatedEvents, closeAsked];

/// A proposal's hash, for an [AcceptedProposal].
final proposal = ObjectId.parse('b' * 64)!;

/// The entries [encoded] holds; throws if the encoder refused, which these
/// fixtures never should.
List<(SenderWritableKind, Uint8List)> entriesOf(
  EncodedRelayedTranslations encoded,
) => switch (encoded) {
  EntriesToWrite(:final entries) => entries,
  TranslationNamesAnotherPlatform(:final item) => throw StateError(
    'item $item names another platform',
  ),
};
