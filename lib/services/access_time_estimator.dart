import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:math';

class AccessTimeEstimator {
  EstimateResult? estimate({
    required LatLng? userLocation,
    required LatLng destination,
  }) {
    if (userLocation == null) return null;

    final distanceMeters = calculateDistanceMeters(
      userLocation.latitude,
      userLocation.longitude,
      destination.latitude,
      destination.longitude,
    );

    // walking speed: ~1.4 m/s (5 km/h)
    int walkingMinutes = (distanceMeters / (1.4 * 60)).round();

    // driving speed: ~8.33 m/s (30 km/h)
    int drivingMinutes = (distanceMeters / (8.33 * 60)).round();

    if (distanceMeters > 0) {
      if (walkingMinutes == 0) walkingMinutes = 1;
      if (drivingMinutes == 0) drivingMinutes = 1;
    }

    return EstimateResult(
      distanceMeters: distanceMeters,
      walkingMinutes: walkingMinutes,
      drivingMinutes: drivingMinutes,
    );
  }

  double calculateDistanceMeters(double lat1, double lon1, double lat2, double lon2) {
    var p = 0.017453292519943295;
    var c = cos;
    var a = 0.5 - c((lat2 - lat1) * p)/2 +
        c(lat1 * p) * c(lat2 * p) *
            (1 - c((lon2 - lon1) * p))/2;
    return 12742 * 1000 * asin(sqrt(a)); // returns meters
  }
}

class EstimateResult {
  final double distanceMeters;
  final int walkingMinutes;
  final int drivingMinutes;

  EstimateResult({
    required this.distanceMeters,
    required this.walkingMinutes,
    required this.drivingMinutes,
  });
}
