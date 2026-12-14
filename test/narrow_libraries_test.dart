// A follower of trajectories imports the narrow libraries so that it never
// loads a decoder of what strangers sent. These hold that each one reaches,
// through every import and export in this package, neither decoder.
import 'dart:io';

import 'package:test/test.dart';

import 'dependency_boundary_test.dart' show directiveUris;

/// The libraries made for code that must not load a stranger's decoder.
const _narrowLibraries = [
  'lib/translated_event_case.dart',
  'lib/call_settings.dart',
  'lib/refusal.dart',
];

/// The files in this package that decode what strangers sent.
const _decoders = {
  'lib/src/translated_event_wire.dart',
  'lib/src/relayed_event.dart',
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
  for (final library in _narrowLibraries) {
    test('$library reaches no decoder of what strangers sent', () {
      expect(_reached(library).intersection(_decoders), isEmpty);
    });
  }

  test('the walk finds the decoders from the whole package\'s library', () {
    expect(
      _reached('lib/is_relayed_event_vocabulary.dart'),
      containsAll(_decoders),
    );
  });
}
