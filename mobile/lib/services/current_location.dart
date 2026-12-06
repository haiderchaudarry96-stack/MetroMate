import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/transit.dart';

class NearbyStop {
  const NearbyStop(this.stop, this.meters, this.origin);
  final Stop stop;
  final double meters;
  final LatLng origin;

  String get distanceLabel => meters < 1000
      ? '${meters.round()} m away'
      : '${(meters / 1000).toStringAsFixed(1)} km away';
}

List<NearbyStop> nearbyStops(
  double latitude,
  double longitude,
  List<Stop> stops,
) {
  final matches = [
    for (final stop in stops)
      if (stop.point case final point?)
        NearbyStop(
          stop,
          Geolocator.distanceBetween(
            latitude,
            longitude,
            point.latitude,
            point.longitude,
          ),
          LatLng(latitude, longitude),
        ),
  ];
  matches.sort((a, b) {
    final distance = a.meters.compareTo(b.meters);
    return distance == 0 ? a.stop.name.compareTo(b.stop.name) : distance;
  });
  return matches.take(3).toList();
}

enum LocationRecovery { appSettings, locationSettings }

class LocationProblem implements Exception {
  const LocationProblem(this.message, [this.recovery]);
  final String message;
  final LocationRecovery? recovery;
}

Future<List<NearbyStop>> stopsFromCurrentLocation(List<Stop> stops) async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationProblem(
      'Turn on your phone’s location to find nearby stops, or select your starting point manually.',
      LocationRecovery.locationSettings,
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    throw const LocationProblem(
      'Allow MetroMate to use location while the app is open, or select your starting point manually.',
      LocationRecovery.appSettings,
    );
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw const LocationProblem(
      'Location permission was not granted. You can still select your starting point manually.',
    );
  }

  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return nearbyStops(position.latitude, position.longitude, stops);
  } on TimeoutException {
    throw const LocationProblem(
      'Your phone did not return a location in time. Try again or choose a stop manually.',
    );
  }
}

Future<bool> openLocationSettings(LocationRecovery recovery) =>
    switch (recovery) {
      LocationRecovery.appSettings => Geolocator.openAppSettings(),
      LocationRecovery.locationSettings => Geolocator.openLocationSettings(),
    };
