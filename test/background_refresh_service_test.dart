import 'package:flutter_test/flutter_test.dart';
import 'package:spiritual_companion/services/background_refresh_service.dart';

void main() {
  group('BackgroundRefreshService', () {
    test('uses a stable periodic task identity', () {
      expect(BackgroundRefreshService.uniqueTaskName, isNotEmpty);
      expect(BackgroundRefreshService.taskName, isNotEmpty);
      expect(
        BackgroundRefreshService.uniqueTaskName,
        isNot(BackgroundRefreshService.taskName),
      );
    });

    test('keeps periodic refresh above the platform minimum', () {
      expect(
        BackgroundRefreshService.periodicRefreshFrequency,
        greaterThanOrEqualTo(const Duration(minutes: 15)),
      );
    });
  });
}
