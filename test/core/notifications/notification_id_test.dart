import 'package:dijital_dunyam/core/notifications/notification_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fnv1a32', () {
    test('matches reference vectors', () {
      expect(fnv1a32(''), 0x811c9dc5);
      expect(fnv1a32('a'), 0xe40c292c);
      expect(fnv1a32('foobar'), 0xbf9cf968);
    });
  });

  group('notificationId', () {
    final t = DateTime.utc(2026, 12, 1, 9, 30);

    test('is deterministic', () {
      expect(notificationId('reminder:a', t), notificationId('reminder:a', t));
    });

    test('is a positive 31-bit int', () {
      for (var i = 0; i < 1000; i++) {
        final id = notificationId('reminder:$i', t);
        expect(id, inInclusiveRange(0, 0x7fffffff));
      }
    });

    test('ignores seconds and timezone representation', () {
      final withSeconds = DateTime.utc(2026, 12, 1, 9, 30, 45);
      final local = t.toLocal();
      expect(notificationId('x', withSeconds), notificationId('x', t));
      expect(notificationId('x', local), notificationId('x', t));
    });

    test('differs by source and by minute', () {
      final ids = {
        notificationId('a', t),
        notificationId('b', t),
        notificationId('a', t.add(const Duration(minutes: 1))),
        notificationId('a', t.add(const Duration(days: 1))),
      };
      expect(ids, hasLength(4));
    });
  });
}
