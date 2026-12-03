import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../model/stop.dart';

class PrepareBookingResponse {
  final bool success;
  final int? tripSearchResultId;
  final int? plannedTripId;
  final int? routeId;
  final String? routeName;
  final Stop? startStop;
  final Stop? endStop;
  final double? price;
  final double? unitPrice;
  final int? seatsCount;
  final String? currency;
  final String? plannedStartDate;
  final String? plannedStartTime;
  final String? dropoffPlannedTime;
  final int? availableSeats;
  final List<LatLng>? path;
  final List<Stop>? stops;

  PrepareBookingResponse({
    required this.success,
    this.tripSearchResultId,
    this.plannedTripId,
    this.routeId,
    this.routeName,
    this.startStop,
    this.endStop,
    this.price,
    this.unitPrice,
    this.seatsCount,
    this.currency,
    this.plannedStartDate,
    this.plannedStartTime,
    this.dropoffPlannedTime,
    this.availableSeats,
    this.path,
    this.stops,
  });

  factory PrepareBookingResponse.fromJson(Map<String, dynamic> json) {
    List<LatLng> parsedPath = [];
    if (json['path'] != null && json['path'] is List) {
      print('[PrepareBookingResponse Debug] json[\'path\']: ${json['path']}');
      for (var point in json['path']) {
        if (point != null && point is Map) {
          final lat = double.tryParse(point['lat']?.toString() ?? '');
          final lng = double.tryParse(point['lng']?.toString() ?? '');
          if (lat != null && lng != null) {
            parsedPath.add(LatLng(lat, lng));
          }
        }
      }
    }

    List<Stop> parsedStops = [];
    if (json['stops'] != null && json['stops'] is List) {
      for (var s in json['stops']) {
        if (s != null) {
          parsedStops.add(Stop.fromJson(s));
        }
      }
    }

    return PrepareBookingResponse(
      success: json['success'] ?? false,
      tripSearchResultId: json['trip_search_result_id'],
      plannedTripId: json['planned_trip_id'],
      routeId: json['route_id'],
      routeName: json['route_name'],
      startStop: json['start_stop'] != null ? Stop.fromJson(json['start_stop']) : null,
      endStop: json['end_stop'] != null ? Stop.fromJson(json['end_stop']) : null,
      price: json['price'] != null ? double.tryParse(json['price'].toString()) : null,
      unitPrice: json['unit_price'] != null ? double.tryParse(json['unit_price'].toString()) : null,
      seatsCount: json['seats_count'] != null ? int.tryParse(json['seats_count'].toString()) : null,
      currency: json['currency'],
      plannedStartDate: json['planned_start_date'],
      plannedStartTime: json['planned_start_time'],
      dropoffPlannedTime: json['dropoff_planned_time']?.toString() ?? json['dropoffPlannedTime']?.toString(),
      availableSeats: json['available_seats'],
      path: parsedPath.isNotEmpty ? parsedPath : null,
      stops: parsedStops.isNotEmpty ? parsedStops : null,
    );
  }
}

class PrepareBookingException implements Exception {
  final int statusCode;
  final String message;

  PrepareBookingException(this.statusCode, this.message);

  factory PrepareBookingException.fromResponse(int statusCode, dynamic body) {
    return PrepareBookingException(statusCode, parseErrorMessage(body));
  }

  static String parseErrorMessage(dynamic body) {
    if (body == null) return "Unable to prepare booking";
    if (body is String) return body;
    if (body is Map) {
      if (body['message'] != null) {
        return _extractFromField(body['message']);
      }
      if (body['error'] != null) {
        return _extractFromField(body['error']);
      }
      if (body['errors'] != null) {
        return _extractFromField(body['errors']);
      }
    }
    return body.toString();
  }

  static String _extractFromField(dynamic field) {
    if (field == null) return "";
    if (field is String) return field;
    if (field is List) {
      if (field.isNotEmpty) {
        return _extractFromField(field.first);
      }
    }
    if (field is Map) {
      if (field.isNotEmpty) {
        return _extractFromField(field.values.first);
      }
    }
    return field.toString();
  }

  @override
  String toString() => message;
}
