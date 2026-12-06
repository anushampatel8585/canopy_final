import 'package:canopy/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('exact id resolves', () {
    expect(
      NotificationService.resolveLocation('Europe/London').name,
      'Europe/London',
    );
  });

  test(
    'Asia/Calcutta (legacy Indian id) resolves to Asia/Kolkata, not UTC',
    () {
      final loc = NotificationService.resolveLocation('Asia/Calcutta');
      expect(loc.name, 'Asia/Kolkata');
      expect(
        loc.timeZone(DateTime.now().millisecondsSinceEpoch).offset,
        const Duration(hours: 5, minutes: 30).inMilliseconds,
      );
    },
  );

  test('every alias target exists in the database', () {
    for (final target in NotificationService.timeZoneAliases.values) {
      expect(() => tz.getLocation(target), returnsNormally, reason: target);
    }
  });

  test('unknown id falls back to a zone with the given offset', () {
    final loc = NotificationService.resolveLocation(
      'Mars/Olympus',
      fallbackOffset: const Duration(hours: 9),
    );
    expect(
      loc.timeZone(DateTime.now().millisecondsSinceEpoch).offset,
      const Duration(hours: 9).inMilliseconds,
    );
  });

  test('unknown id with unmatched offset falls back to UTC', () {
    final loc = NotificationService.resolveLocation(
      'Mars/Olympus',
      fallbackOffset: const Duration(hours: 99),
    );
    expect(loc, tz.UTC);
  });
}
