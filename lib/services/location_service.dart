import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:adhan/adhan.dart';

class LocationService {
  static Position? _currentPosition;
  static Coordinates? _coordinates;
  static StreamSubscription<Position>? _positionSubscription;
  static DateTime? _lastSignificantUpdate;

  static Position? get currentPosition => _currentPosition;
  static Coordinates? get coordinates => _coordinates;

  static Future<void> initialize() async {
    await getCurrentLocation();
  }

  static Future<void> getCurrentLocation() async {
    try {
      final hasAccess = await _ensureLocationAccess();
      if (!hasAccess) return;

      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _setPosition(_currentPosition!);

      if (kDebugMode) {
        print(
            'Location obtained: ${_coordinates!.latitude}, ${_coordinates!.longitude}');
      }
    } catch (e) {
      if (kDebugMode) print('Error getting location: $e');
    }
  }

  static Future<void> startBackgroundTracking({
    Future<void> Function()? onSignificantLocationChange,
  }) async {
    try {
      final hasAccess = await _ensureLocationAccess();
      if (!hasAccess) return;

      _positionSubscription?.cancel();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 1000,
        ),
      ).listen((position) async {
        final previousPosition = _currentPosition;
        _setPosition(position);

        final movedFarEnough = previousPosition == null ||
            Geolocator.distanceBetween(
                  previousPosition.latitude,
                  previousPosition.longitude,
                  position.latitude,
                  position.longitude,
                ) >=
                1000;
        final updateIsFresh = _lastSignificantUpdate == null ||
            DateTime.now().difference(_lastSignificantUpdate!).inMinutes >= 15;

        if (movedFarEnough && updateIsFresh) {
          _lastSignificantUpdate = DateTime.now();
          await onSignificantLocationChange?.call();
        }
      });
    } catch (error) {
      if (kDebugMode) {
        print('Error starting location tracking: $error');
      }
    }
  }

  static Future<void> stopBackgroundTracking() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  static Future<bool> _ensureLocationAccess() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (kDebugMode) print('Location services are disabled.');
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (kDebugMode) print('Location permissions are denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (kDebugMode) print('Location permissions are permanently denied');
      return false;
    }

    return true;
  }

  static void _setPosition(Position position) {
    _currentPosition = position;
    _coordinates = Coordinates(position.latitude, position.longitude);
  }

  static double getQiblaDirection() {
    if (_coordinates == null) return 0.0;

    final qibla = Qibla(_coordinates!);
    return qibla.direction;
  }
}
