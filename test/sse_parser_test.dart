import 'package:astrbot_console/core/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a single complete frame', () {
    final parser = SseParser();
    final events = parser.add('id: 1699999999\ndata: {"type":"log"}\n\n');
    expect(events, hasLength(1));
    expect(events.single['id'], '1699999999');
    expect(events.single['data'], '{"type":"log"}');
  });

  test('reassembles frames split across chunks', () {
    final parser = SseParser();
    expect(parser.add('id: 42\ndata: {"a"'), isEmpty);
    expect(parser.add(':1}\n'), isEmpty);
    final events = parser.add('\n');
    expect(events.single['data'], '{"a":1}');
  });

  test('handles CRLF line endings', () {
    final parser = SseParser();
    final events = parser.add('id: 7\r\ndata: hello\r\n\r\n');
    expect(events.single['id'], '7');
    expect(events.single['data'], 'hello');
  });

  test('supports multiple frames in one chunk', () {
    final parser = SseParser();
    final events = parser.add('data: one\n\ndata: two\n\n');
    expect(events.map((e) => e['data']), ['one', 'two']);
  });

  test('joins multi-line data and ignores comments', () {
    final parser = SseParser();
    final events = parser.add(': keep-alive\ndata: line1\ndata: line2\n\n');
    expect(events.single['data'], 'line1\nline2');
  });

  test('drops frames without data', () {
    final parser = SseParser();
    final events = parser.add('id: 1\n\n: comment only\n\n');
    expect(events, isEmpty);
  });
}
