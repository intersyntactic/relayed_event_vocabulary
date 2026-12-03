// An event's key is any text with no whitespace, compared by value.
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  test('a key is any text with no whitespace in it', () {
    for (final s in ['a', 'chat|1700000000.123', '19:abc@thread.v2;msg=1']) {
      expect(EventKey.parse(s)?.value, s, reason: s);
    }
    for (final s in ['', ' ', 'a b', 'a\tb', 'a\nb', ' a']) {
      expect(EventKey.parse(s), isNull, reason: s);
    }
  });

  test('two keys with the same text are the same key', () {
    expect(EventKey.parse('k'), EventKey.parse('k'));
    expect(EventKey.parse('k').hashCode, EventKey.parse('k').hashCode);
    expect(EventKey.parse('k'), isNot(EventKey.parse('K')));
  });
}
