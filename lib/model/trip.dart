
import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/model/route_info.dart';
import 'package:beepgo_customer/model/trip_details.dart';
import 'package:beepgo_customer/model/user.dart';

import 'bus.dart';

class Trip{
  Trip({
    this.id,
    this.channel,
    this.routeId,
    this.effectiveDate,
    this.repetitionPeriod,
    this.stopToStopAvgTime,
    this.firstStopTime,
    this.lastStopTime,
    this.plannedDate,
    this.route,
    this.tripDetail,
    this.plannedTripDetail,
    this.lastPositionLat,
    this.lastPositionLng,
    this.startedAt,
    this.movementStartedAt,
    this.endedAt,
    this.driver,
    this.bus,
    this.availableSeats,
    this.price,
    this.availableForSubscription,
    this.subscriptionOnly,
    this.parentTripId,
  });
  int? id;
  String? channel;
  int? routeId;
  String? effectiveDate;
  int? repetitionPeriod;
  int? stopToStopAvgTime;
  String? firstStopTime;
  String? lastStopTime;
  String? plannedDate;
  RouteInfo? route;
  double? lastPositionLat, lastPositionLng;
  List<dynamic>? tripDetail, plannedTripDetail;
  String? startedAt, endedAt, movementStartedAt;
  DbUser? driver;
  Bus? bus;
  int? availableSeats;
  dynamic price;
  bool? availableForSubscription;
  bool? subscriptionOnly;
  int? parentTripId;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'channel': channel,
      'route_id': routeId,
      'effective_date': effectiveDate,
      'repetition_period': repetitionPeriod,
      'stop_to_stop_avg_time': stopToStopAvgTime,
      'first_stop_time': firstStopTime,
      'last_stop_time': lastStopTime,
      'planned_date': plannedDate,
      'route': route,
      'trip_detail': tripDetail,
      'planned_trip_detail': plannedTripDetail,
      'last_position_lat' : lastPositionLat,
      'last_position_lng' : lastPositionLng,
      'started_at' : startedAt,
      'movement_started_at' : movementStartedAt,
      'ended_at' : endedAt,
      'driver': driver != null ? driver!.toJson() : '',
      'bus': bus != null ? bus!.toJson() : '',
      'available_seats': availableSeats,
      'price': price,
      'available_for_subscription': availableForSubscription,
      'subscription_only': subscriptionOnly,
      'parent_trip_id': parentTripId,
    };
  }

  static Trip fromJson(json) {
    if (json is! Map) return Trip();

    bool? _parseBool(dynamic val) {
      if (val == null) return null;
      if (val is bool) return val;
      if (val is num) return val == 1;
      final s = val.toString().toLowerCase().trim();
      return s == '1' || s == 'true';
    }

    final parentJson = (json['trip'] is Map)
        ? json['trip']
        : ((json['parent_trip'] is Map)
            ? json['parent_trip']
            : ((json['parentTrip'] is Map)
                ? json['parentTrip']
                : null));

    bool? availSub = _parseBool(json['available_for_subscription']) ??
        _parseBool(json['availableForSubscription']);

    bool? subOnly = _parseBool(json['subscription_only']) ??
        _parseBool(json['subscriptionOnly']);

    int? pTripId;
    if (parentJson != null) {
      pTripId = parseInt(parentJson['id']);
      final parentAvailSub = _parseBool(parentJson['available_for_subscription']) ??
          _parseBool(parentJson['availableForSubscription']);

      final parentSubOnly = _parseBool(parentJson['subscription_only']) ??
          _parseBool(parentJson['subscriptionOnly']);

      if (parentAvailSub != null) availSub = parentAvailSub;
      if (parentSubOnly != null) subOnly = parentSubOnly;
    }

    final rawTripDetail = json['trip_detail'] ?? json['tripDetail'];
    final rawPlannedTripDetail = json['planned_trip_detail'] ?? json['plannedTripDetail'];

    // Authoritative resolution of departure and arrival times:
    // 1. If planned_trip_detail has stops, the first stop's planned_timestamp is canonical
    // 2. Otherwise direct json['first_stop_time'] or json['start_time']
    // 3. Fallback to parentJson?['first_stop_time']
    String? resolvedFirstStopTime = json['first_stop_time']?.toString() ?? json['start_time']?.toString();
    String? resolvedLastStopTime = json['last_stop_time']?.toString() ?? json['end_time']?.toString();

    final parsedPlannedTripDetails = (rawPlannedTripDetail is List)
        ? rawPlannedTripDetail.where((p) => p is Map).map((p) => TripDetails.fromJson(p)).toList()
        : <TripDetails>[];

    if (parsedPlannedTripDetails.isNotEmpty) {
      final firstDetail = parsedPlannedTripDetails.first;
      if (firstDetail.plannedTimeStamp != null && firstDetail.plannedTimeStamp!.isNotEmpty) {
        resolvedFirstStopTime = firstDetail.plannedTimeStamp;
      }
      final lastDetail = parsedPlannedTripDetails.last;
      if (lastDetail.plannedTimeStamp != null && lastDetail.plannedTimeStamp!.isNotEmpty) {
        resolvedLastStopTime = lastDetail.plannedTimeStamp;
      }
    }

    if (resolvedFirstStopTime == null || resolvedFirstStopTime.isEmpty) {
      resolvedFirstStopTime = parentJson?['first_stop_time']?.toString();
    }
    if (resolvedLastStopTime == null || resolvedLastStopTime.isEmpty) {
      resolvedLastStopTime = parentJson?['last_stop_time']?.toString();
    }

    return Trip(
      id: parseInt(json['id']),
      channel: json['channel']?.toString(),
      routeId: parseInt(json['route_id'] ?? json['routeId']),
      effectiveDate: json['effective_date']?.toString(),
      repetitionPeriod: parseInt(json['repetition_period']),
      stopToStopAvgTime: parseInt(json['stop_to_stop_avg_time']),
      firstStopTime: resolvedFirstStopTime,
      lastStopTime: resolvedLastStopTime,
      plannedDate: json['planned_date']?.toString() ?? json['plannedDate']?.toString(),
      lastPositionLat: parseDouble(json['last_position_lat'] ?? json['lastPositionLat']),
      lastPositionLng: parseDouble(json['last_position_lng'] ?? json['lastPositionLng']),
      route: (json['route'] is Map) ? RouteInfo.fromJson(json['route']) : null,
      tripDetail: (rawTripDetail is List)
          ? rawTripDetail.where((p) => p is Map).map((p) => TripDetails.fromJson(p)).toList()
          : [],
      plannedTripDetail: parsedPlannedTripDetails,
      startedAt: json['started_at']?.toString(),
      movementStartedAt: (json['movement_started_at'] ?? json['movementStartedAt'])?.toString(),
      endedAt: json['ended_at']?.toString(),
      driver: (json['driver'] is Map) ? DbUser.fromJson(json['driver']) : null,
      bus: (json['bus'] is Map) ? Bus.fromJson(json['bus']) : null,
      availableSeats: parseInt(json['available_seats'] ?? json['availableSeats']),
      price: parseDouble(json['price'] ?? json['base_price'] ?? json['fare'] ?? json['cost']),
      availableForSubscription: availSub,
      subscriptionOnly: subOnly,
      parentTripId: pTripId,
    );
  }
}