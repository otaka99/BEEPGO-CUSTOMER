import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/model/stop.dart';

class RouteInfo {
  int? id;
  String? name;
  int? stopsCount;
  int? tripsCount;

  // Potential API fields for pricing
  dynamic price;
  dynamic basePrice;
  dynamic fare;
  dynamic cost;

  // Potential API fields for route path/stations
  String? start;
  String? end;
  dynamic stations;
  dynamic stops;
  DateTime? createdAt;
  bool? availableForSubscription;

  // Safe mapping of start/end stops
  Stop? startStop;
  Stop? endStop;

  RouteInfo({
    this.id,
    this.name,
    this.stopsCount,
    this.tripsCount,
    this.price,
    this.basePrice,
    this.fare,
    this.cost,
    this.start,
    this.end,
    this.stations,
    this.stops,
    this.createdAt,
    this.startStop,
    this.endStop,
    this.availableForSubscription,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'stops_count': stopsCount,
      'trips_count': tripsCount,
      'price': price,
      'base_price': basePrice,
      'fare': fare,
      'cost': cost,
      'start': start,
      'end': end,
      'stations': stations,
      'stops': stops,
      'created_at': createdAt?.toIso8601String(),
      'start_stop': startStop?.toJson(),
      'end_stop': endStop?.toJson(),
      'available_for_subscription': availableForSubscription,
    };
  }

  static RouteInfo fromJson(json) {
    if (json is! Map) return RouteInfo();
    return RouteInfo(
      id: parseInt(json['id']),
      name: json['name']?.toString(),
      stopsCount: parseInt(json['stops_count'] ?? json['stopsCount']),
      tripsCount: parseInt(json['trips_count'] ?? json['tripsCount']),
      price: parseDouble(json['price'] ?? json['base_price'] ?? json['fare'] ?? json['cost']),
      basePrice: parseDouble(json['base_price']),
      fare: parseDouble(json['fare']),
      cost: parseDouble(json['cost']),
      start: json['start']?.toString(),
      end: json['end']?.toString(),
      stations: json['stations'],
      stops: json['stops'],
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      startStop: (json['start_stop'] is Map)
          ? Stop.fromJson(json['start_stop'])
          : ((json['startStop'] is Map)
              ? Stop.fromJson(json['startStop'])
              : (json['start'] != null ? Stop(name: json['start'].toString()) : null)),
      endStop: (json['end_stop'] is Map)
          ? Stop.fromJson(json['end_stop'])
          : ((json['endStop'] is Map)
              ? Stop.fromJson(json['endStop'])
              : (json['end'] != null ? Stop(name: json['end'].toString()) : null)),
      availableForSubscription: json['available_for_subscription'] != null 
          ? (json['available_for_subscription'] == 1 || json['available_for_subscription'] == true || json['available_for_subscription'].toString() == '1') 
          : (json['availableForSubscription'] != null 
              ? (json['availableForSubscription'] == 1 || json['availableForSubscription'] == true || json['availableForSubscription'].toString() == '1')
              : false),
    );
  }
}

