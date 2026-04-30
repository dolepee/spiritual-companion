import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:adhan/adhan.dart';

class LocationService {
  static const double significantDistanceMeters = 1000;
  static const Duration significantUpdateCooldown = Duration(minutes: 15);
  static const Duration locationRefreshMaxAge = Duration(minutes: 30);
  static const Duration _locationTimeout = Duration(seconds: 20);

  static Position? _currentPosition;
  static Coordinates? _coordinates;
  static StreamSubscription<Position>? _positionSubscription;
  static DateTime? _lastSignificantUpdate;
  static DateTime? _lastPositionUpdate;

  static Position? get currentPosition => _currentPosition;
  static Coordinates? get coordinates => _coordinates;
  static DateTime? get lastPositionUpdate => _lastPositionUpdate;
  static bool get isTracking => _positionSubscription != null;

  static Future<void> initialize() async {
    await getCurrentLocation();
  }

  static Future<void> getCurrentLocation({
    bool requestPermission = true,
    bool highAccuracy = true,
  }) async {
    try {
      final hasAccess =
          await _ensureLocationAccess(requestPermission: requestPermission);
      if (!hasAccess) return;

      final cachedPosition = await Geolocator.getLastKnownPosition();
      if (cachedPosition != null) {
        _setPosition(cachedPosition, markAsFresh: false);
      }

      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy:
            highAccuracy ? LocationAccuracy.high : LocationAccuracy.medium,
        timeLimit: _locationTimeout,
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

  static Future<void> startLocationTracking({
    Future<void> Function()? onSignificantLocationChange,
  }) async {
    try {
      final hasAccess = await _ensureLocationAccess();
      if (!hasAccess) return;

      _positionSubscription?.cancel();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: _trackingLocationSettings(),
      ).listen((position) async {
        final previousPosition = _currentPosition;
        final now = DateTime.now();
        _setPosition(position);

        final shouldRefresh = shouldTriggerSignificantLocationUpdate(
          previousLatitude: previousPosition?.latitude,
          previousLongitude: previousPosition?.longitude,
          nextLatitude: position.latitude,
          nextLongitude: position.longitude,
          lastSignificantUpdate: _lastSignificantUpdate,
          now: now,
        );

        if (shouldRefresh) {
          _lastSignificantUpdate = now;
          await onSignificantLocationChange?.call();
        }
      });
    } catch (error) {
      if (kDebugMode) {
        print('Error starting location tracking: $error');
      }
    }
  }

  static Future<void> stopLocationTracking() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  static bool shouldRefreshCurrentLocation({DateTime? now}) {
    if (_lastPositionUpdate == null) return true;
    return (now ?? DateTime.now()).difference(_lastPositionUpdate!) >=
        locationRefreshMaxAge;
  }

  @visibleForTesting
  static bool shouldTriggerSignificantLocationUpdate({
    required double? previousLatitude,
    required double? previousLongitude,
    required double nextLatitude,
    required double nextLongitude,
    required DateTime? lastSignificantUpdate,
    required DateTime now,
  }) {
    final movedFarEnough = previousLatitude == null ||
        previousLongitude == null ||
        Geolocator.distanceBetween(
              previousLatitude,
              previousLongitude,
              nextLatitude,
              nextLongitude,
            ) >=
            significantDistanceMeters;

    final updateIsFresh = lastSignificantUpdate == null ||
        now.difference(lastSignificantUpdate) >= significantUpdateCooldown;

    return movedFarEnough && updateIsFresh;
  }

  static Future<bool> _ensureLocationAccess({
    bool requestPermission = true,
  }) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (kDebugMode) print('Location services are disabled.');
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await Geolocator.requestPermission();
    }

    if (!canAttemptLocationLookup(
      permission: permission,
      requestPermission: requestPermission,
    )) {
      if (kDebugMode) print('Location permissions are denied');
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      if (kDebugMode) print('Location permissions are permanently denied');
      return false;
    }

    return true;
  }

  @visibleForTesting
  static bool canAttemptLocationLookup({
    required LocationPermission permission,
    required bool requestPermission,
  }) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return true;
      case LocationPermission.unableToDetermine:
        return requestPermission;
      case LocationPermission.denied:
      case LocationPermission.deniedForever:
        return false;
    }
  }

  static void _setPosition(Position position, {bool markAsFresh = true}) {
    _currentPosition = position;
    _coordinates = Coordinates(position.latitude, position.longitude);
    if (markAsFresh) {
      _lastPositionUpdate = DateTime.now();
    }
  }

  static LocationSettings _trackingLocationSettings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: significantDistanceMeters.toInt(),
        intervalDuration: significantUpdateCooldown,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Spiritual Companion location active',
          notificationText: 'Prayer times update when your location changes.',
          notificationChannelName: 'Prayer Location Updates',
          notificationIcon: AndroidResource(
            name: 'ic_launcher',
            defType: 'mipmap',
          ),
          setOngoing: true,
        ),
      );
    }

    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: significantDistanceMeters.toInt(),
    );
  }

  static double getQiblaDirection() {
    if (_coordinates == null) return 0.0;

    final qibla = Qibla(_coordinates!);
    return qibla.direction;
  }
}
