import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/model/route_info.dart';

class Stop{
   int? id;
   String? name;
   String? placeId;
   String? address;
   String? lat;
   String? lng;
   String? plannedTime;

   //routes
   List<dynamic>? routes;

  Stop({
    this.id,
    this.name,
    this.placeId,
    this.address,
    this.lat,
    this.lng,
    this.plannedTime,
    this.routes,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'place_id': placeId,
      'address': address,
      'lat': lat,
      'lng': lng,
      'planned_time': plannedTime,
      'routes': routes,
    };
  }

  static Stop fromJson(json) {
    if (json is! Map) return Stop();
    final parsedLat = parseDouble(json['lat'] ?? json['latitude']);
    final parsedLng = parseDouble(json['lng'] ?? json['longitude']);

    return Stop(
      id: parseInt(json['id']),
      name: json['name']?.toString(),
      placeId: json['place_id']?.toString() ?? json['placeId']?.toString(),
      address: json['address']?.toString(),
      lat: parsedLat?.toString() ?? json['lat']?.toString(),
      lng: parsedLng?.toString() ?? json['lng']?.toString(),
      plannedTime: json['planned_time']?.toString() ?? json['plannedTime']?.toString(),
      routes: json['routes'] is List 
          ? (json['routes'] as List)
              .where((p) => p != null && (p is Map<String, dynamic> || p is Map))
              .map((p) => RouteInfo.fromJson(p))
              .toList() 
          : null
    );
  }
}