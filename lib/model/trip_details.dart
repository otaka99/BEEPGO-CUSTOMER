
import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/model/stop.dart';

class TripDetails{
   int? id;
   int? stopId;
   int? tripId;
   String? plannedTimeStamp;
   String? actualTimestamp;
   int? interTime;
   Stop? stop;
  TripDetails({
    this.id,
    this.stopId,
    this.tripId,
    this.plannedTimeStamp,
    this.actualTimestamp,
    this.interTime,
    this.stop,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'stop_id': stopId,
      'trip_id': tripId,
      'planned_timestamp': plannedTimeStamp,
      'actual_timestamp': actualTimestamp,
      'inter_time': interTime,
      'stop': stop?.toJson(),
    };
  }

  factory TripDetails.fromJson(json) {
    if (json is! Map) return TripDetails();
    return TripDetails(
      id: parseInt(json['id']),
      stopId: parseInt(json['stop_id'] ?? json['stopId']),
      tripId: parseInt(json['trip_id'] ?? json['tripId']),
      plannedTimeStamp: json['planned_timestamp']?.toString() ?? json['plannedTimeStamp']?.toString(),
      actualTimestamp: json['actual_timestamp']?.toString() ?? json['actualTimestamp']?.toString(),
      interTime: parseInt(json['inter_time'] ?? json['interTime']),
      stop: (json['stop'] is Map) ? Stop.fromJson(json['stop']) : null,
    );
  }
}
