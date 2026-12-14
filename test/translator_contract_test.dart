// A relay refuses to start on a learnt line its translator can't read
// back, so the contract check must see each way a translator breaks it.
import 'package:checked_json/checked_json.dart' show JsonObject;
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

/// A translator remembering the authors it has seen, broken as asked.
final class _AuthorsTranslator
    implements TranslatesRelayedEvents<Set<String>, List<String>> {
  _AuthorsTranslator({
    this.readsEmpty = true,
    this.readsAny = true,
    this.writesBack = true,
    this.nothingKeepsMemory = true,
  });

  final bool readsEmpty;
  final bool readsAny;
  final bool writesBack;
  final bool nothingKeepsMemory;

  @override
  final RelayedEventSource source = RelayedEventSource.parse('teams')!;

  @override
  final Set<String> start = const {};

  @override
  List<String> get nothingLearnt => const [];

  @override
  (Translations, List<String>) translate(
    Set<String> memory,
    RelayedEvent event,
  ) => (Translations.one(const NothingToAdmit()), const []);

  @override
  Set<String> remember(Set<String> memory, List<String> learnt) =>
      learnt.isEmpty && nothingKeepsMemory ? memory : {...memory, ...learnt};

  @override
  List<String>? learntFromJson(JsonObject json) {
    if (!readsAny) return null;
    final authors = switch (json.raw('authors')) {
      final List<Object?> list => [
        for (final author in list)
          if (author is String) author,
      ],
      _ => null,
    };
    if (authors == null) return null;
    if (authors.isEmpty && !readsEmpty) return null;
    return writesBack ? authors : [...authors, 'extra'];
  }

  @override
  JsonObject learntToJson(List<String> learnt) =>
      JsonObject.of({'authors': learnt});
}

void main() {
  test('a translator keeping its contract has no breaks', () {
    expect(
      translatorContractBreaks(
        _AuthorsTranslator(),
        learnt: [
          ['teams:t/p'],
          ['a', 'b\nc'],
        ],
      ),
      isEmpty,
    );
  });

  test('each way of breaking it is seen', () {
    expect(translatorContractBreaks(_AuthorsTranslator(readsEmpty: false)), [
      'nothingLearnt: learntFromJson does not read back its learnt line',
    ]);
    expect(
      translatorContractBreaks(
        _AuthorsTranslator(readsAny: false),
        learnt: [
          ['a'],
        ],
      ),
      [
        'nothingLearnt: learntFromJson does not read back its learnt line',
        'learnt[0]: learntFromJson does not read back its learnt line',
      ],
    );
    expect(
      translatorContractBreaks(
        _AuthorsTranslator(writesBack: false),
        learnt: [
          ['a'],
        ],
      ),
      [
        'nothingLearnt: read back, it writes a different learnt line',
        'learnt[0]: read back, it writes a different learnt line',
      ],
    );
    expect(
      translatorContractBreaks(_AuthorsTranslator(nothingKeepsMemory: false)),
      ['nothingLearnt: remembering it changes the start'],
    );
  });
}
