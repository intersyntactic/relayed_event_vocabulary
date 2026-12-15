import 'package:checked_json/checked_json.dart' show JsonObject;

/// A part of an entry or a translated event a decoder can refuse, as the
/// field it is in and what that field should have been.
///
/// Only an enum can implement this, since it implements [Enum], and an
/// enum's values are constants. So a refusal's words are fixed when the
/// package naming the part is compiled, and nothing read at run time can
/// become part of them. Each package that decodes keeps its own enum of
/// the parts it reads.
abstract interface class RefusablePart implements Enum {
  /// The field refused, as the wire names it.
  String get field;

  /// What [field] should have been, as a phrase: `an entry hash`.
  String get wanted;
}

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
  conversationEndpoint('conversationEndpoint', 'a conversation endpoint'),
  key('key', 'an event key'),
  from('from', 'an actor'),
  message('message', 'a source message id'),
  to('to', 'a source message id'),
  on('on', 'a source message id'),
  trajectory('trajectory', 'a trajectory id'),
  node('node', 'something said'),
  change('change', 'a change'),
  verdict('verdict', 'a verdict'),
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
  settingsModel('settings', 'a model and its sign-in');

  const TranslatedEventPart(this.field, this.wanted);

  @override
  final String field;

  @override
  final String wanted;
}

/// A refusal of [part], whose message says `` `field` is not wanted ``.
/// Only [refused] makes one, from a [RefusablePart], so its message holds
/// none of the sender's text: what an entry or a module holds is a
/// stranger's, and a refusal's message ends up in logs. A reader may pass
/// this one's message on; a [FormatException] of any other type, it
/// replaces with words of its own.
final class RefusalHoldingNoSentText extends FormatException {
  RefusalHoldingNoSentText._(this.part)
    : super('`${part.field}` is not ${part.wanted}');

  /// What was refused.
  final RefusablePart part;
}

/// A refusal of [part].
RefusalHoldingNoSentText refused(RefusablePart part) =>
    RefusalHoldingNoSentText._(part);

/// What [decode] returns, where [decode] is another package's decoder for
/// [part]. Its refusal may repeat what it was given, so one is replaced
/// with a refusal of [part]; a [RefusalHoldingNoSentText] passes through.
T replacingForeignRefusal<T>(RefusablePart part, T Function() decode) {
  try {
    return decode();
  } on RefusalHoldingNoSentText {
    rethrow;
  } on FormatException {
    throw refused(part);
  }
}

/// [json]'s field for [part], read by [parse] when it is a string; a refusal
/// of [part] when it is absent, isn't a string, or [parse] refuses it.
/// [part]'s field is looked up as a key of [json] itself, so it must be one
/// of [json]'s own keys, never a dotted label such as `settings.effort`.
T parsedOrRefused<T extends Object>(
  JsonObject json,
  RefusablePart part,
  T? Function(String) parse,
) =>
    switch (json.raw(part.field)) {
      final String text => parse(text),
      _ => null,
    } ??
    (throw refused(part));
