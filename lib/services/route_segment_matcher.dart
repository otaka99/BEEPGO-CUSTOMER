import 'dart:math';
import 'package:beepgo_customer/model/stop.dart';
import 'package:beepgo_customer/model/place.dart';

class RouteSegmentMatchResult {
  final Stop? pickupStop;
  final Stop? dropoffStop;
  final int pickupStopIndex;
  final int dropoffStopIndex;
  final double distanceKm;
  final String? errorMessage;

  RouteSegmentMatchResult({
    this.pickupStop,
    this.dropoffStop,
    this.pickupStopIndex = -1,
    this.dropoffStopIndex = -1,
    this.distanceKm = 0.0,
    this.errorMessage,
  });
}

class RouteSegmentMatcher {
  static double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    var p = 0.017453292519943295;
    var c = cos;
    var a = 0.5 - c((lat2 - lat1) * p)/2 +
        c(lat1 * p) * c(lat2 * p) *
            (1 - c((lon2 - lon1) * p))/2;
    return 12742 * asin(sqrt(a)); // returns distance in km
  }

  static RouteSegmentMatchResult match({
    required List<Stop> stops,
    required Place startPlace,
    required Place destinationPlace,
  }) {
    if (stops.isEmpty) {
      return RouteSegmentMatchResult(errorMessage: "No stops found on this route.");
    }
    if (startPlace.latitude == null || startPlace.longitude == null ||
        destinationPlace.latitude == null || destinationPlace.longitude == null) {
      return RouteSegmentMatchResult(errorMessage: "Invalid start or destination coordinates.");
    }

    // Find a pair of indices (i, j) where i < j that minimizes:
    // dist(startPlace, stops[i]) + dist(destinationPlace, stops[j])
    double minTotalDistance = double.maxFinite;
    int bestPickupIndex = -1;
    int bestDropoffIndex = -1;

    for (int i = 0; i < stops.length; i++) {
      final stop1 = stops[i];
      if (stop1.lat == null || stop1.lng == null) continue;
      final stop1Lat = double.tryParse(stop1.lat!);
      final stop1Lng = double.tryParse(stop1.lng!);
      if (stop1Lat == null || stop1Lng == null) continue;

      double distStart = _calculateDistance(startPlace.latitude!, startPlace.longitude!, stop1Lat, stop1Lng);

      for (int j = i + 1; j < stops.length; j++) {
        final stop2 = stops[j];
        if (stop2.lat == null || stop2.lng == null) continue;
        final stop2Lat = double.tryParse(stop2.lat!);
        final stop2Lng = double.tryParse(stop2.lng!);
        if (stop2Lat == null || stop2Lng == null) continue;

        double distEnd = _calculateDistance(destinationPlace.latitude!, destinationPlace.longitude!, stop2Lat, stop2Lng);
        double totalDist = distStart + distEnd;
        if (totalDist < minTotalDistance) {
          minTotalDistance = totalDist;
          bestPickupIndex = i;
          bestDropoffIndex = j;
        }
      }
    }

    if (bestPickupIndex == -1 || bestDropoffIndex == -1) {
      return RouteSegmentMatchResult(
        errorMessage: "No suitable stop found for this route",
      );
    }

    final pickupStop = stops[bestPickupIndex];
    final dropoffStop = stops[bestDropoffIndex];

    // Cumulative Haversine distance along segment stops
    double segmentDistanceKm = 0.0;
    for (int k = bestPickupIndex; k < bestDropoffIndex; k++) {
      final s1 = stops[k];
      final s2 = stops[k + 1];
      if (s1.lat != null && s1.lng != null && s2.lat != null && s2.lng != null) {
        final s1Lat = double.tryParse(s1.lat!);
        final s1Lng = double.tryParse(s1.lng!);
        final s2Lat = double.tryParse(s2.lat!);
        final s2Lng = double.tryParse(s2.lng!);
        if (s1Lat != null && s1Lng != null && s2Lat != null && s2Lng != null) {
          segmentDistanceKm += _calculateDistance(s1Lat, s1Lng, s2Lat, s2Lng);
        }
      }
    }

    return RouteSegmentMatchResult(
      pickupStop: pickupStop,
      dropoffStop: dropoffStop,
      pickupStopIndex: bestPickupIndex,
      dropoffStopIndex: bestDropoffIndex,
      distanceKm: segmentDistanceKm,
    );
  }
}
