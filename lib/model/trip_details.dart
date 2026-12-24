
import 'package:beepgo_customer/connection/response/trip_search_response.dart';
import 'package:beepgo_customer/model/stop.dart';

class TripDetails{
   int? id;
   int? stopId;
   int? tripId;
   String? plannedTimeStamp;
   String? actualTimestamp;
   int? interTime;
   String? arrivedAt;
   String? departedAt;
   bool isSkipped;
   Stop? stop;
  TripDetails({
    this.id,
    this.stopId,
    this.tripId,
    this.plannedTimeStamp,
    this.actualTimestamp,
    this.interTime,
    this.arrivedAt,
    this.departedAt,
    this.isSkipped = false,
    this.stop,
  });

  bool get hasArrived =>
      (arrivedAt != null && arrivedAt!.trim().isNotEmpty) ||
      (actualTimestamp != null && actualTimestamp!.trim().isNotEmpty);

  bool get hasDeparted => departedAt != null && departedAt!.trim().isNotEmpty;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'stop_id': stopId,
      'trip_id': tripId,
      'planned_timestamp': plannedTimeStamp,
      'actual_timestamp': actualTimestamp,
      'inter_time': interTime,
      'arrived_at': arrivedAt,
      'departed_at': departedAt,
      'is_skipped': isSkipped,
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
      arrivedAt: json['arrived_at']?.toString(),
      departedAt: json['departed_at']?.toString(),
      isSkipped: json['is_skipped'] == true || json['is_skipped'] == 1,
      stop: (json['stop'] is Map) ? Stop.fromJson(json['stop']) : null,
    );
  }
}
