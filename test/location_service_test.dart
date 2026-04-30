import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:spiritual_companion/services/location_service.dart';

void main() {
  group('LocationService significant movement detection', () {
    final now = DateTime(2026, 4, 30, 12);

    test('triggers when there is no previous position', () {
      final shouldRefresh =
          LocationService.shouldTriggerSignificantLocationUpdate(
        previousLatitude: null,
        previousLongitude: null,
        nextLatitude: 6.5244,
        nextLongitude: 3.3792,
        lastSignificantUpdate: null,
        now: now,
      );

      expect(shouldRefresh, isTrue);
    });

    test('ignores small movement', () {
      final shouldRefresh =
          LocationService.shouldTriggerSignificantLocationUpdate(
        previousLatitude: 6.5244,
        previousLongitude: 3.3792,
        nextLatitude: 6.5250,
        nextLongitude: 3.3796,
        lastSignificantUpdate: now.subtract(const Duration(hours: 1)),
        now: now,
      );

      expect(shouldRefresh, isFalse);
    });

    test('waits for the cooldown before another significant refresh', () {
      final shouldRefresh =
          LocationService.shouldTriggerSignificantLocationUpdate(
        previousLatitude: 6.5244,
        previousLongitude: 3.3792,
        nextLatitude: 6.5444,
        nextLongitude: 3.3992,
        lastSignificantUpdate: now.subtract(const Duration(minutes: 5)),
        now: now,
      );

      expect(shouldRefresh, isFalse);
    });

    test('triggers for a large move after the cooldown', () {
      final shouldRefresh =
          LocationService.shouldTriggerSignificantLocationUpdate(
        previousLatitude: 6.5244,
        previousLongitude: 3.3792,
        nextLatitude: 6.5444,
        nextLongitude: 3.3992,
        lastSignificantUpdate: now.subtract(const Duration(minutes: 30)),
        now: now,
      );

      expect(shouldRefresh, isTrue);
    });
  });

  group('LocationService permission handling', () {
    test('allows unableToDetermine to continue for foreground lookups', () {
      final canAttempt = LocationService.canAttemptLocationLookup(
        permission: LocationPermission.unableToDetermine,
        requestPermission: true,
      );

      expect(canAttempt, isTrue);
    });

    test('blocks unableToDetermine for background lookups', () {
      final canAttempt = LocationService.canAttemptLocationLookup(
        permission: LocationPermission.unableToDetermine,
        requestPermission: false,
      );

      expect(canAttempt, isFalse);
    });

    test('denied permissions still block location lookup', () {
      expect(
        LocationService.canAttemptLocationLookup(
          permission: LocationPermission.denied,
          requestPermission: true,
        ),
        isFalse,
      );
      expect(
        LocationService.canAttemptLocationLookup(
          permission: LocationPermission.deniedForever,
          requestPermission: true,
        ),
        isFalse,
      );
    });
  });
}
