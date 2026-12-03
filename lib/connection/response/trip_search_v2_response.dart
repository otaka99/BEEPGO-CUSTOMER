import 'package:flutter/foundation.dart';

double? parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? parseInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

class TripSearchV2Stop {
  final int? id;
  final String? name;
  final double? lat;
  final double? lng;
  final int? order;

  TripSearchV2Stop({
    this.id,
    this.name,
    this.lat,
    this.lng,
    this.order,
  });

  factory TripSearchV2Stop.fromJson(Map<String, dynamic> json) {
    return TripSearchV2Stop(
      id: parseInt(json['id']),
      name: json['name']?.toString(),
      lat: parseDouble(json['lat']),
      lng: parseDouble(json['lng']),
      order: parseInt(json['order']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'order': order,
      };
}

class TripSearchV2Item {
  final int? tripSearchResultId;
  final int? plannedTripId;
  final int? tripId;
  final int? routeId;
  final String? routeName;
  final TripSearchV2Stop? pickupStop;
  final TripSearchV2Stop? dropoffStop;
  final double? pickupDistanceKm;
  final double? dropoffDistanceKm;
  final String? plannedDate;
  final String? pickupPlannedTime;
  final String? dropoffPlannedTime;
  final double? price;
  final int? availableSeats;
  final String? startAddress;
  final String? destinationAddress;
  final bool isRoundTrip;
  final int? returnRouteId;
  final String? returnRouteName;
  final int? roundTripGroupId;

  TripSearchV2Item({
    this.tripSearchResultId,
    this.plannedTripId,
    this.tripId,
    this.routeId,
    this.routeName,
    this.pickupStop,
    this.dropoffStop,
    this.pickupDistanceKm,
    this.dropoffDistanceKm,
    this.plannedDate,
    this.pickupPlannedTime,
    this.dropoffPlannedTime,
    this.price,
    this.availableSeats,
    this.startAddress,
    this.destinationAddress,
    this.isRoundTrip = false,
    this.returnRouteId,
    this.returnRouteName,
    this.roundTripGroupId,
  });

  factory TripSearchV2Item.fromJson(Map<String, dynamic> json) {
    final returnRouteMap = json['return_route'] is Map
        ? Map<String, dynamic>.from(json['return_route'] as Map)
        : null;
    final parsedReturnRouteId =
        parseInt(json['return_route_id'] ?? returnRouteMap?['id']);
    final parsedGroupId = parseInt(json['round_trip_group_id']);
    final rawRoundTrip = json['is_round_trip'] == true ||
        json['is_round_trip'] == 1 ||
        json['trip_type']?.toString() == 'round_trip';

    return TripSearchV2Item(
      tripSearchResultId: parseInt(json['trip_search_result_id'] ?? json['id']),
      plannedTripId: parseInt(json['planned_trip_id']),
      tripId: parseInt(json['trip_id']),
      routeId: parseInt(json['route_id']),
      routeName: json['route_name']?.toString(),
      pickupStop: json['pickup_stop'] is Map
          ? TripSearchV2Stop.fromJson(Map<String, dynamic>.from(json['pickup_stop']))
          : null,
      dropoffStop: json['dropoff_stop'] is Map
          ? TripSearchV2Stop.fromJson(Map<String, dynamic>.from(json['dropoff_stop']))
          : null,
      pickupDistanceKm: parseDouble(json['pickup_distance_km']),
      dropoffDistanceKm: parseDouble(json['dropoff_distance_km']),
      plannedDate: json['planned_date']?.toString(),
      pickupPlannedTime: json['pickup_planned_time']?.toString(),
      dropoffPlannedTime: json['dropoff_planned_time']?.toString(),
      price: parseDouble(json['price']),
      availableSeats: parseInt(json['available_seats']),
      startAddress: json['start_address']?.toString(),
      destinationAddress: json['destination_address']?.toString(),
      isRoundTrip: rawRoundTrip &&
          (parsedReturnRouteId != null ||
              parsedGroupId != null ||
              json['is_round_trip'] == true),
      returnRouteId: parsedReturnRouteId,
      returnRouteName: returnRouteMap?['name']?.toString(),
      roundTripGroupId: parsedGroupId,
    );
  }

  Map<String, dynamic> toJson() => {
        'trip_search_result_id': tripSearchResultId,
        'planned_trip_id': plannedTripId,
        'trip_id': tripId,
        'route_id': routeId,
        'route_name': routeName,
        'pickup_stop': pickupStop?.toJson(),
        'dropoff_stop': dropoffStop?.toJson(),
        'pickup_distance_km': pickupDistanceKm,
        'dropoff_distance_km': dropoffDistanceKm,
        'planned_date': plannedDate,
        'pickup_planned_time': pickupPlannedTime,
        'dropoff_planned_time': dropoffPlannedTime,
        'price': price,
        'available_seats': availableSeats,
        'start_address': startAddress,
        'destination_address': destinationAddress,
        'is_round_trip': isRoundTrip,
        if (returnRouteId != null) 'return_route_id': returnRouteId,
        if (returnRouteName != null) 'return_route_name': returnRouteName,
        if (roundTripGroupId != null) 'round_trip_group_id': roundTripGroupId,
      };
}

class TripSearchV2Meta {
  final int? resultsCount;
  final String? currencyCode;

  TripSearchV2Meta({
    this.resultsCount,
    this.currencyCode,
  });

  factory TripSearchV2Meta.fromJson(Map<String, dynamic> json) {
    return TripSearchV2Meta(
      resultsCount: parseInt(json['results_count']),
      currencyCode: json['currency_code']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'results_count': resultsCount,
        'currency_code': currencyCode,
      };
}

class TripSearchV2Response {
  final bool? success;
  final List<TripSearchV2Item>? results;
  final List<Map<String, dynamic>>? trips;
  final TripSearchV2Meta? meta;
  final String? rawResponseBody;

  TripSearchV2Response({
    this.success,
    this.results,
    this.trips,
    this.meta,
    this.rawResponseBody,
  });

  factory TripSearchV2Response.fromJson(Map<String, dynamic> json, {String? rawBody}) {
    List<TripSearchV2Item> list = [];
    if (json['results'] is List) {
      for (var item in (json['results'] as List)) {
        if (item is Map) {
          list.add(TripSearchV2Item.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    List<Map<String, dynamic>> tripsList = [];
    if (json['trips'] is List) {
      for (var item in (json['trips'] as List)) {
        if (item is Map) {
          tripsList.add(Map<String, dynamic>.from(item));
        }
      }
    }

    return TripSearchV2Response(
      success: json['success'] == true,
      results: list,
      trips: tripsList,
      meta: json['meta'] is Map
          ? TripSearchV2Meta.fromJson(Map<String, dynamic>.from(json['meta']))
          : null,
      rawResponseBody: rawBody,
    );
  }
}
