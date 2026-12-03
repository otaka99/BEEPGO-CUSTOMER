import 'package:beepgo_customer/model/stop.dart';
import 'package:beepgo_customer/model/trip.dart';
import 'package:beepgo_customer/model/route_info.dart';
import '../../connection/response/trip_search_response.dart';

class TripMatchResult {
  final TripSearchResult tripSearchResult;
  final Trip? trip;
  final RouteInfo? route;
  final Stop? pickupStop;
  final Stop? dropoffStop;
  final int pickupStopIndex;
  final int dropoffStopIndex;
  final double? distanceToPickupMeters;
  final int? walkingMinutesToPickup;
  final int? drivingMinutesToPickup;
  final double? estimatedFare;
  final int availableSeats;

  // Destination access fields
  final double? distanceFromDropoffToDestinationMeters;
  final int? walkingMinutesFromDropoffToDestination;
  final int? drivingMinutesFromDropoffToDestination;

  TripMatchResult({
    required this.tripSearchResult,
    this.trip,
    this.route,
    this.pickupStop,
    this.dropoffStop,
    required this.pickupStopIndex,
    required this.dropoffStopIndex,
    this.distanceToPickupMeters,
    this.walkingMinutesToPickup,
    this.drivingMinutesToPickup,
    this.estimatedFare,
    required this.availableSeats,
    this.distanceFromDropoffToDestinationMeters,
    this.walkingMinutesFromDropoffToDestination,
    this.drivingMinutesFromDropoffToDestination,
  });
}
