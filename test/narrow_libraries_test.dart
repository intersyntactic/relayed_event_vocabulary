// Each narrow library is imported by code that must not load a reader of
// what strangers sent, such as a follower of trajectories. These walk every
// import, export and part in this package to hold that.
import 'dart:io';

import 'package:test/test.dart';

import 'dependency_boundary_test.dart' show directiveUris;

/// The files in this package that decode text a stranger's bytes became:
/// a translated event, and the entry that holds one.
const _decoders = {
  'lib/src/translated_event_wire.dart',
  'lib/src/relayed_translation.dart',
};

/// Each narrow library, and the files it must never reach.
final _mustNotReach = <String, Set<String>>{
  // For a follower of trajectories, which decodes nothing a stranger sent.
  'lib/translated_event_case.dart': _decoders,
  'lib/call_settings.dart': _decoders,
  'lib/refusal.dart': _decoders,
};

/// Every file in this package [start] reaches by import, export or part,
/// [start] included. A `package:is_relayed_event_vocabulary/` URI is
/// followed into `lib/`; another package's is not.
Set<String> _reached(String start) {
  final reached = <String>{};
  final pending = [start];
  while (pending.isNotEmpty) {
    final path = pending.removeLast();
    if (!reached.add(path)) continue;
    for (final literal in directiveUris(File(path).readAsStringSync())) {
      final target = Uri.parse(literal.stringValue!);
      final next = switch (target.scheme) {
        '' => File(path).parent.uri.resolveUri(target).path,
        'package'
            when target.pathSegments.first == 'is_relayed_event_vocabulary' =>
          'lib/${target.pathSegments.skip(1).join('/')}',
        _ => null,
      };
      if (next != null) pending.add(next);
    }
  }
  return reached;
}

void main() {
  for (final MapEntry(key: library, value: forbidden)
      in _mustNotReach.entries) {
    test('$library reaches none of $forbidden', () {
      expect(_reached(library).intersection(forbidden), isEmpty);
    });
  }

  test('the walk finds every reader from the whole package\'s library', () {
    expect(
      _reached('lib/is_relayed_event_vocabulary.dart'),
      containsAll(_decoders),
    );
  });

  test('the station\'s library reaches its own reader', () {
    expect(
      _reached('lib/relayed_translation.dart'),
      contains('lib/src/relayed_translation.dart'),
    );
  });
}
