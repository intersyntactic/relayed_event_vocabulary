import 'package:is_refusal_vocabulary/is_refusal_vocabulary.dart'
    show RefusablePart;

/// The parts of a translated event its decoder can refuse.
enum TranslatedEventPart implements RefusablePart {
  translatedEventFields(
    'translatedEvent',
    'free of fields a translated event never has',
  ),
  eventCase('case', 'a translated event'),
  addressInExternalSystem('addressInExternalSystem', 'an address'),
  containingAddress('containingAddress', 'an address'),
  addressedTo('addressedTo', 'an actor'),
  postEndpoint('postEndpoint', 'a post endpoint'),
  key('key', 'an event key'),
  from('from', 'an actor'),
  message('message', 'a source message id'),
  to('to', 'a message id its server assigned'),
  approvalCardSecretSha256(
    'approvalCardSecretSha256',
    'a sha256 in lower-case hex',
  ),
  on('on', 'a source message id'),
  trajectory('trajectory', 'a trajectory id'),
  node('node', 'something said'),
  change('change', 'a change'),
  verdict('verdict', 'an approval or a holding off'),
  joiners('joiners', 'a list of actor ids'),
  joinersNonEmpty('joiners', 'a list of one or more'),
  conversationKind('conversationKind', 'a conversation kind'),
  forTheAgent('forTheAgent', 'whether for the agent'),
  byAPerson('byAPerson', 'whether said by a person'),
  how(
    'how',
    '"chosenInDialog", "chosenFromMenuInMessage" or '
        '{"accepted": <entry hash>}',
  ),
  howAccepted('how.accepted', 'an entry hash'),
  settings('settings', 'a JSON object'),
  settingsEffort('settings.effort', 'an effort level'),
  settingsModel('settings', 'a model and its account');

  const TranslatedEventPart(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}
