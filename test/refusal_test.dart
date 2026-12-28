// What a translated event holds is a stranger's text, and a refusal's
// message ends up in logs. is_lint_rules' no_format_exception_but_refusal
// holds where a FormatException is built. These hold what the lints allow: a
// JsonFieldException built or caught here, whose message can name a key the
// sender wrote, any other exception bound, a type declared as a refusal, and
// a lint waved through. They also plant a marker in places a sender writes
// to find it in no refusal.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

import 'translated_events.dart';

/// Where [source] breaks the rules on refusals that no lint reports, one
/// line per break: a `JsonFieldException` built anywhere, a catch that binds
/// anything but a `Refusal`, so could pass its message on, and any type
/// declared as a `FormatException`, a `JsonFieldException` or a `Refusal`.
List<String> refusalBreaks(String source) {
  final parsed = parseString(content: source, throwIfDiagnostics: true);
  final found = <String>[];
  parsed.unit.accept(_RefusalBreakFinder(found));
  return found;
}

/// The clauses through which a declared type takes on a supertype.
enum _Clause {
  extended('extends'),
  mixedIn('with'),
  implemented('implements'),
  constrained('on');

  const _Clause(this.keyword);

  final String keyword;
}

final class _RefusalBreakFinder extends RecursiveAstVisitor<void> {
  _RefusalBreakFinder(this.found);

  final List<String> found;

  static const _refusalTypes = {
    'FormatException',
    'JsonFieldException',
    'Refusal',
  };

  static String _within(AstNode node) =>
      switch (node.thisOrAncestorOfType<FunctionDeclaration>()) {
        final FunctionDeclaration f => f.name.lexeme,
        null => '<outside a function>',
      };

  void _built(String type, AstNode node) {
    if (type == 'JsonFieldException') {
      found.add('$type built in ${_within(node)}');
    }
  }

  // Without `new` or `const`, the unresolved tree holds the class as an
  // identifier, in a call (`JsonFieldException.at(...)`, `checked.X.at(...)`) or
  // a tear-off (`X.new`), so any use of the name counts, except where it
  // declares a constructor, names an import, or is a doc reference.
  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final declares = switch (node.parent) {
      ConstructorDeclaration(:final typeName) => typeName == node,
      CommentReference() || Combinator() => true,
      _ => false,
    };
    if (!declares) _built(node.name, node);
    super.visitSimpleIdentifier(node);
  }

  // Unresolved, `const JsonFieldException.at(...)` reads the class as an
  // import prefix and `at` as the type, so the prefix is checked too.
  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    if (type.importPrefix case final prefix?) _built(prefix.name.lexeme, node);
    _built(type.name.lexeme, node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    final caught = node.exceptionType?.toSource();
    if (node.exceptionParameter != null && caught != 'Refusal') {
      found.add('catch binds a ${caught ?? 'anything'} in ${_within(node)}');
    }
    super.visitCatchClause(node);
  }

  // A type is a refusal whichever clause names one, so each is read.
  void _declared(String name, List<(_Clause, NamedType?)> supertypes) {
    for (final (clause, type) in supertypes) {
      final supertype = type?.name.lexeme;
      if (supertype == null || !_refusalTypes.contains(supertype)) continue;
      found.add('$name ${clause.keyword} $supertype');
    }
  }

  static List<(_Clause, NamedType?)> _clauses({
    NamedType? extended,
    WithClause? withClause,
    ImplementsClause? implemented,
    MixinOnClause? on,
  }) => [
    (_Clause.extended, extended),
    for (final type in withClause?.mixinTypes ?? <NamedType>[])
      (_Clause.mixedIn, type),
    for (final type in implemented?.interfaces ?? <NamedType>[])
      (_Clause.implemented, type),
    for (final type in on?.superclassConstraints ?? <NamedType>[])
      (_Clause.constrained, type),
  ];

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _declared(
      node.namePart.typeName.lexeme,
      _clauses(
        extended: node.extendsClause?.superclass,
        withClause: node.withClause,
        implemented: node.implementsClause,
      ),
    );
    super.visitClassDeclaration(node);
  }

  @override
  void visitClassTypeAlias(ClassTypeAlias node) {
    _declared(
      node.name.lexeme,
      _clauses(
        extended: node.superclass,
        withClause: node.withClause,
        implemented: node.implementsClause,
      ),
    );
    super.visitClassTypeAlias(node);
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    _declared(
      node.name.lexeme,
      _clauses(implemented: node.implementsClause, on: node.onClause),
    );
    super.visitMixinDeclaration(node);
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    _declared(
      node.namePart.typeName.lexeme,
      _clauses(withClause: node.withClause, implemented: node.implementsClause),
    );
    super.visitEnumDeclaration(node);
  }

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) {
    _declared(
      node.namePart.typeName.lexeme,
      _clauses(implemented: node.implementsClause),
    );
    super.visitExtensionTypeDeclaration(node);
  }
}

final _entry = ObjectId.parse('a' * 64)!;
final _kind = RelayedEventSource.parse('teams')!.kind;
final _written = JsonObject.decode(
  utf8.decode(
    entriesOf(
      encodeRelayedTranslations(
        RelayedEvent(
          source: RelayedEventSource.parse('teams')!,
          bytes: Uint8List(0),
        ),
        Translations.one(Translated(said)),
      ),
    ).single.$2,
  ),
);

/// [entry] read as the docking station reads it.
ReadOfRelayedTranslation? _readEntry(JsonObject entry) =>
    RelayedTranslation.read(
      _entry,
      _kind,
      Uint8List.fromList(utf8.encode(jsonEncode(entry))),
    );

const _sent = 'SENT-TEXT-7f3a';

/// The message of what [decode] throws or the refusal it returns; null
/// when it reads.
String? _refusal(Object? Function() decode) {
  try {
    return switch (decode()) {
      EntryRefused(:final refusal) => refusal.message,
      _ => null,
    };
  } on FormatException catch (e) {
    return e.message;
  }
}

void main() {
  final sources = {
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        file.path: file.readAsStringSync(),
  };

  test('lib/ builds no JsonFieldException, binds no exception but a Refusal '
      'and declares no refusal type', () {
    expect([
      for (final MapEntry(key: path, value: source) in sources.entries)
        for (final b in refusalBreaks(source)) '$path: $b',
    ], isEmpty);
  });

  test('lib/ waves no refusal lint through', () {
    expect([
      for (final MapEntry(key: path, value: source) in sources.entries)
        if (source.contains('refusal-ok:')) path,
    ], isEmpty);
  });

  test('the finder sees each catch that binds an exception but a Refusal', () {
    expect(
      refusalBreaks('''
        a() { try {} on FormatException catch (e) {} }
        b() { try {} on JsonFieldException catch (e) {} }
        c() { try {} catch (e) {} }
        d() { try {} on Refusal catch (e) {} }
        e() { try {} on FormatException {} }
      '''),
      [
        'catch binds a FormatException in a',
        'catch binds a JsonFieldException in b',
        'catch binds a anything in c',
      ],
    );
  });

  test('the finder sees each way a type becomes a refusal', () {
    expect(
      refusalBreaks('''
        class A implements FormatException {}
        class B extends Object with JsonFieldException {}
        class C extends Refusal {}
        class D = Object with M implements FormatException;
        mixin E on FormatException {}
        mixin F implements JsonFieldException {}
        enum G implements FormatException { g }
        extension type H(FormatException e) implements FormatException {}
        class J implements Exception {}
        final class Refusal extends FormatException {}
      '''),
      [
        'A implements FormatException',
        'B with JsonFieldException',
        'C extends Refusal',
        'D implements FormatException',
        'E on FormatException',
        'F implements JsonFieldException',
        'G implements FormatException',
        'H implements FormatException',
        'Refusal extends FormatException',
      ],
    );
  });

  test('the finder sees every spelling that names the exception it builds or '
      'tears off', () {
    final spellings = [
      for (final keyword in ['', 'new ', 'const '])
        for (final prefix in ['', 'checked.'])
          for (final constructor in ['', '.at'])
            '$keyword${prefix}JsonFieldException$constructor(a, b)',
    ];
    spellings.addAll([
      'JsonFieldException.at',
      'checked.JsonFieldException.at',
      'JsonFieldException.new',
    ]);
    expect([
      for (final spelling in spellings)
        if (!refusalBreaks('f() => $spelling;')
            .contains('JsonFieldException built in f'))
          spelling,
    ], isEmpty);
  });

  test('no refusal repeats what a sender wrote', () {
    final translated = encodeTranslatedEvent(said);
    final settings = encodeTranslatedEvent(choseSettings);
    final settingsField = settings.object('settings');
    JsonObject about<T extends AdmissibleEvent>() =>
        encodeTranslatedEvent(translatedEvents.whereType<T>().first);

    final refusals = <String, String?>{
      'event case': _refusal(
        () => decodeTranslatedEvent(translated.withFields({'case': _sent})),
      ),
      'said by a person': _refusal(
        () =>
            decodeTranslatedEvent(translated.withFields({'byAPerson': _sent})),
      ),
      'event key': _refusal(
        () => decodeTranslatedEvent(translated.withFields({_sent: 1})),
      ),
      'said node shape': _refusal(
        () => decodeTranslatedEvent(
          translated.withFields({
            'node': {'shape': _sent},
          }),
        ),
      ),
      'said node key': _refusal(
        () => decodeTranslatedEvent(
          translated.withFields({
            'node': translated.object('node').withFields({_sent: 1}),
          }),
        ),
      ),
      'change shape': _refusal(
        () => decodeTranslatedEvent(
          about<MessageChanged>().withFields({
            'change': {'shape': _sent},
          }),
        ),
      ),
      'verdict shape': _refusal(
        () => decodeTranslatedEvent(
          about<ShownMessageJudged>().withFields({
            'verdict': {'shape': _sent},
          }),
        ),
      ),
      'event post endpoint': _refusal(
        () => decodeTranslatedEvent(
          translated.withFields({
            'postEndpoint': {_sent: 1},
          }),
        ),
      ),
      'choice how': _refusal(
        () => decodeTranslatedEvent(settings.withFields({'how': _sent})),
      ),
      'choice how object': _refusal(
        () => decodeTranslatedEvent(
          settings.withFields({
            'how': {_sent: 1},
          }),
        ),
      ),
      'choice account': _refusal(
        () => decodeTranslatedEvent(
          settings.withFields({
            'settings': settingsField.withFields({'account': _sent}),
          }),
        ),
      ),
      'choice model': _refusal(
        () => decodeTranslatedEvent(
          settings.withFields({
            'settings': settingsField.withFields({
              'model': '$_sent with spaces',
            }),
          }),
        ),
      ),
      'choice settings key': _refusal(
        () => decodeTranslatedEvent(
          settings.withFields({
            'settings': settingsField.withFields({_sent: 1}),
          }),
        ),
      ),
      'verdict card secret': _refusal(
        () => decodeTranslatedEvent(
          about<ShownMessageJudged>().withFields({
            'approvalCardSecretSha256': _sent,
          }),
        ),
      ),
      'entry key': _refusal(() => _readEntry(_written.withFields({_sent: 1}))),
      'entry bytes sha256': _refusal(
        () =>
            _readEntry(_written.withFields({'relayedEventBytesSha256': _sent})),
      ),
      'entry event word': _refusal(
        () => _readEntry(_written.withFields({'event': _sent})),
      ),
      'entry translated event': _refusal(
        () => _readEntry(
          _written.withFields({
            'event': translated.withFields({'case': _sent}),
          }),
        ),
      ),
      'entry not JSON': _refusal(
        () => RelayedTranslation.read(
          _entry,
          _kind,
          Uint8List.fromList(utf8.encode('{"$_sent"')),
        ),
      ),
    };
    expect(
      refusals.entries.where((r) => r.value == null).map((r) => r.key),
      isEmpty,
      reason: 'each of these must be refused for the test to mean anything',
    );
    expect({
      for (final MapEntry(:key, :value) in refusals.entries)
        if (value!.contains(_sent)) key: value,
    }, isEmpty);
  });
}
