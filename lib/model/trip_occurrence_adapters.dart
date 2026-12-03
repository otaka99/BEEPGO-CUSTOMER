import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';

class TripOccurrenceAdapters {
  /// Adapts Shuttle occurrence Map from `tripData['occurrences']`
  /// Optionally accepts [selectedBoardingStopId] to resolve exact pickup timing at boarding stop.
  static TripOccurrenceItem fromShuttleOccurrenceMap(
    Map<String, dynamic> occ, {
    int? routeId,
    int? parentTripId,
    int? selectedBoardingStopId,
  }) {
    final ptId = int.tryParse(occ['planned_trip_id']?.toString() ?? occ['id']?.toString() ?? '0') ?? 0;
    final rId = routeId ?? int.tryParse(occ['route_id']?.toString() ?? '');
    final pTripId = int.tryParse(occ['trip_id']?.toString() ?? '') ?? parentTripId;
    final date = (occ['planned_date'] ?? '').toString();
    final depTime = (occ['start_time'] ?? occ['first_stop_time'] ?? '').toString();

    // Resolve authoritative pickup time and origin/destination stop names from stop_timings
    String? pickupTime;
    String? firstTimingStopName;
    String? lastTimingStopName;
    final timings = occ['stop_timings'];
    if (timings is List && timings.isNotEmpty) {
      final firstMap = timings.first is Map ? timings.first as Map : null;
      final lastMap = timings.last is Map ? timings.last as Map : null;
      firstTimingStopName = (firstMap?['stop_name'] ?? firstMap?['name'])?.toString();
      lastTimingStopName = (lastMap?['stop_name'] ?? lastMap?['name'])?.toString();
      if (selectedBoardingStopId != null) {
        for (var t in timings) {
          if (t is Map) {
            final sId = int.tryParse(t['stop_id']?.toString() ?? '');
            if (sId != null && sId == selectedBoardingStopId) {
              final pTime = t['planned_time']?.toString() ?? t['time_offset']?.toString();
              if (pTime != null && pTime.isNotEmpty) {
                pickupTime = pTime;
                break;
              }
            }
          }
        }
      }
    }

    final dId = occ['driver_id'];
    final bool hasDriver = occ['has_driver'] == true || (dId != null && dId != 0 && dId.toString() != '0');
    final bId = occ['bus_id'];
    final bool hasBus = occ['has_bus'] == true || (bId != null && bId != 0 && bId.toString() != '0');

    final int? availSeats = occ['available_seats'] != null ? int.tryParse(occ['available_seats'].toString()) : null;
    final bool isSoldOut = occ['is_sold_out'] == true || (hasBus && availSeats != null && availSeats <= 0);
    final double? price = occ['price'] != null ? double.tryParse(occ['price'].toString()) : null;
    final String? originStopName = (occ['origin_stop_name'] ?? occ['first_stop_name'] ?? firstTimingStopName)?.toString();
    final String? destinationStopName = (occ['destination_stop_name'] ?? occ['last_stop_name'] ?? lastTimingStopName)?.toString();
    final int? durationMinutes = occ['duration_minutes'] != null ? int.tryParse(occ['duration_minutes'].toString()) : null;
    final int? roundTripGroupId = occ['round_trip_group_id'] != null ? int.tryParse(occ['round_trip_group_id'].toString()) : null;
    final bool supportsRoundTrip = occ['is_round_trip'] == true || occ['trip_type'] == 'round_trip';

    return TripOccurrenceItem(
      plannedTripId: ptId,
      routeId: rId,
      parentTripId: pTripId,
      plannedDate: date,
      departureTime: depTime,
      arrivalTime: (occ['last_stop_time'] ?? occ['arrival_time'])?.toString(),
      pickupTime: pickupTime,
      availableSeats: availSeats,
      hasDriver: hasDriver,
      hasBus: hasBus,
      isSoldOut: isSoldOut,
      price: price,
      originStopName: originStopName,
      destinationStopName: destinationStopName,
      durationMinutes: durationMinutes,
      roundTripGroupId: roundTripGroupId,
      supportsRoundTrip: supportsRoundTrip,
      tripDirection: occ['trip_direction']?.toString(),
      rawData: occ,
    );
  }

  /// Adapts `SubscriptionOccurrence` from `SubscriptionRoute.occurrences`
  /// Optionally accepts [selectedBoardingStopId] to resolve exact pickup timing at boarding stop.
  static TripOccurrenceItem fromSubscriptionOccurrence(
    SubscriptionOccurrence occ, {
    int? routeId,
    int? parentTripId,
    String? selectedBoardingStopId,
  }) {
    String? pickupTime;
    if (selectedBoardingStopId != null) {
      pickupTime = occ.getPickupTimeForStop(selectedBoardingStopId);
    }

    final isSoldOut = occ.isSoldOut || (occ.hasBus && occ.availableSeats != null && occ.availableSeats! <= 0);

    return TripOccurrenceItem(
      plannedTripId: occ.plannedTripId,
      routeId: routeId ?? int.tryParse(occ.routeId ?? ''),
      parentTripId: parentTripId ?? int.tryParse(occ.parentTripId ?? '') ?? occ.driverId,
      plannedDate: occ.plannedDate,
      departureTime: occ.startTime,
      arrivalTime: occ.lastStopTime,
      pickupTime: pickupTime,
      availableSeats: occ.availableSeats,
      hasDriver: occ.hasDriver,
      hasBus: occ.hasBus,
      isSoldOut: isSoldOut,
      originStopName: occ.originStopName,
      destinationStopName: occ.destinationStopName,
      durationMinutes: occ.durationMinutes,
      roundTripGroupId: occ.roundTripGroupId,
      supportsRoundTrip: occ.supportsRoundTrip,
      rawData: occ,
    );
  }
}
