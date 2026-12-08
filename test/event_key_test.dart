// An event's key is 1 to 600 printable ASCII characters, compared by value.
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  test('a key is 1 to 600 printable ASCII characters', () {
    for (final s in [
      'a',
      '!',
      '~',
      'chat|1700000000.123',
      '19:abc@thread.v2;msg=1',
      'message:${'x' * 592}',
    ]) {
      expect(EventKey.parse(s)?.value, s, reason: s);
    }
  });

  test('whitespace, control, bidi and non-ASCII characters are refused', () {
    for (final s in [
      '',
      ' ',
      'a b',
      'a\tb',
      'a\nb',
      ' a',
      'a\n',
      'a\r',
      'a\r\n',
      'a\u0000b',
      'a\u007fb',
      'a${String.fromCharCode(0x202e)}b',
      'a${String.fromCharCode(0x200b)}b',
      'café',
      'a\u{1f600}',
    ]) {
      expect(EventKey.parse(s), isNull, reason: s);
    }
  });

  test('a key longer than 600 characters is refused', () {
    expect(EventKey.parse('k' * 600), isNotNull);
    expect(EventKey.parse('k' * 601), isNull);
  });

  test('two keys with the same text are the same key', () {
    expect(EventKey.parse('k'), EventKey.parse('k'));
    expect(EventKey.parse('k').hashCode, EventKey.parse('k').hashCode);
    expect(EventKey.parse('k'), isNot(EventKey.parse('K')));
  });
}
