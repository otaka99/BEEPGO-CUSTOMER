
import 'package:beepgo_customer/model/route_info.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../model/stop.dart';
import '../../model/trip.dart';

double? parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

int? parseInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

class TripSearchResult {
  int? id;
  double? distanceToStartStop;
  double? distanceToEndStop;
  RouteInfo? route;
  Stop? startStop, endStop;
  List<dynamic>? path;
  double? distanceToEndPoint;
  LatLng? endPoint;
  Trip? trip;
  double? price;
  double? distance;
  String? plannedStartTime, plannedStartDate, plannedEndTime;
  int? availableSeats;
  List<int>? bookedSeatsNumbers;

  TripSearchResult({
    this.id,
    this.distanceToStartStop,
    this.distanceToEndStop,
    this.route,
    this.startStop,
    this.endStop,
    this.path,
    this.distanceToEndPoint,
    this.endPoint,
    this.trip,
    this.price,
    this.distance,
    this.plannedStartTime,
    this.plannedStartDate,
    this.plannedEndTime,
    this.availableSeats,
    this.bookedSeatsNumbers,
  });

  factory TripSearchResult.fromJson(Map<String, dynamic> json) {
    LatLng? parsedEndPoint;
    final ep = json['endPoint'] ?? json['end_point'];
    if (ep is Map) {
      final lat = parseDouble(ep['lat'] ?? ep['latitude']);
      final lng = parseDouble(ep['lng'] ?? ep['longitude']);
      if (lat != null && lng != null) {
        parsedEndPoint = LatLng(lat, lng);
      }
    } else if (ep is LatLng) {
      parsedEndPoint = ep;
    }

    List<dynamic>? parsedPath;
    final pRaw = json['path'];
    if (pRaw is List) {
      final list = <LatLng>[];
      for (var e in pRaw) {
        if (e is Map) {
          final lat = parseDouble(e['lat'] ?? e['latitude']);
          final lng = parseDouble(e['lng'] ?? e['longitude']);
          if (lat != null && lng != null) {
            list.add(LatLng(lat, lng));
          }
        } else if (e is List && e.length >= 2) {
          final lat = parseDouble(e[0]);
          final lng = parseDouble(e[1]);
          if (lat != null && lng != null) {
            list.add(LatLng(lat, lng));
          }
        } else if (e is LatLng) {
          list.add(e);
        }
      }
      parsedPath = list;
    } else {
      parsedPath = [];
    }

    List<int> parsedBookedSeats = [];
    final rawBooked = json['bookedSeatsNumbers'] ?? json['booked_seats_numbers'] ?? json['booked_seats'];
    if (rawBooked is List) {
      for (var x in rawBooked) {
        final parsed = parseInt(x);
        if (parsed != null) {
          parsedBookedSeats.add(parsed);
        }
      }
    }

    final rawStartStop = json['startStop'] ?? json['start_stop'];
    final rawEndStop = json['endStop'] ?? json['end_stop'];
    final rawRoute = json['route'];
    final rawTrip = json['trip'];

    return TripSearchResult(
      id: parseInt(json['id']),
      distanceToStartStop: parseDouble(json['distanceToStartStop'] ?? json['distance_to_start_stop']),
      distanceToEndStop: parseDouble(json['distanceToEndStop'] ?? json['distance_to_end_stop']),
      route: rawRoute is Map ? RouteInfo.fromJson(rawRoute) : null,
      startStop: rawStartStop is Map ? Stop.fromJson(rawStartStop) : null,
      endStop: rawEndStop is Map ? Stop.fromJson(rawEndStop) : null,
      path: parsedPath,
      distanceToEndPoint: parseDouble(json['distanceToEndPoint'] ?? json['distance_to_end_point']),
      endPoint: parsedEndPoint,
      trip: rawTrip is Map ? Trip.fromJson(rawTrip) : null,
      price: parseDouble(json['price'] ?? json['cost'] ?? json['fare'] ?? json['base_price']),
      distance: parseDouble(json['distance']),
      plannedStartTime: json['plannedStartTime']?.toString() ?? json['planned_start_time']?.toString(),
      plannedStartDate: json['plannedStartDate']?.toString() ?? json['planned_start_date']?.toString(),
      plannedEndTime: json['plannedEndTime']?.toString() ?? json['planned_end_time']?.toString(),
      availableSeats: parseInt(json['availableSeats'] ?? json['available_seats']),
      bookedSeatsNumbers: parsedBookedSeats,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'distanceToStartStop': distanceToStartStop,
    'distanceToEndStop': distanceToEndStop,
    'route': route?.toJson(),
    'startStop': startStop?.toJson(),
    'endStop': endStop?.toJson(),
    'path': path,
    'distanceToEndPoint': distanceToEndPoint,
    'endPoint': endPoint,
    'trip': trip?.toJson(),
    'price': price,
    'distance': distance,
    'plannedStartTime': plannedStartTime,
    'plannedStartDate': plannedStartDate,
    'plannedEndTime': plannedEndTime,
    'availableSeats': availableSeats,
    'bookedSeatsNumbers': bookedSeatsNumbers,
  };
}