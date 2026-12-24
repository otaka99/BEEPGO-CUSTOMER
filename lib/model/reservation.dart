import 'package:beepgo_customer/model/route_details.dart';
import 'package:beepgo_customer/model/stop.dart';
import 'package:beepgo_customer/model/trip.dart';

class Reservation {
  int id;
  String? bookingGroupId;
  String? ticketNumber;
  Trip? trip;
  String? reservationDate;
  Stop? firstStop;
  Stop? lastStop;
  int? startStopId;
  double? endPointLatitude, endPointLongitude, paidPrice;
  int? rideStatus; // 0 not ride, 1-ride, 2-miss ride, 3-drop off, 4-cancelled
  String? boardingStatus; // pending, boarded, no_show
  String? noShowReasonCode;
  String? noShowReasonText;
  bool get boardingRefused => const {'animal', 'extra_passenger', 'excess_baggage', 'payment_refused'}.contains(noShowReasonCode);
  String nonBoardingLabel(bool isArabic) {
    if (boardingRefused) return isArabic ? 'رفض الصعود' : 'Boarding refused';
    if (noShowReasonCode == 'customer_not_present') return isArabic ? 'لم يحضر' : 'Absent';
    return isArabic ? 'لم يصعد' : 'Did not board';
  }

  String? boardedAt;
  String? startAddress, destinationAddress;
  String? plannedStartTime;
  int? endStopID;
  RouteDetails? routeDetails;
  int? paymentMethod;
  int? seatNumber;
  int? row;
  int? column;
  int seatsCount;
  bool isSubscription;
  /// Rows built from a route pass (no reservation): pass id + whether this day can be skipped.
  int? subscriptionId;
  bool canSkipDay;
  final bool trackingAllowed;
  String? subscriptionReference;
  int? roundTripBookingId;
  String? tripLeg;
  String? roundTripReference;

  Reservation({
    required this.id,
    this.bookingGroupId,
    this.ticketNumber,
    this.trip,
    this.reservationDate,
    this.firstStop,
    this.lastStop,
    this.startStopId,
    this.endPointLatitude,
    this.endPointLongitude,
    this.paidPrice,
    this.rideStatus,
    this.boardingStatus,
    this.boardedAt,
    this.noShowReasonCode,
    this.noShowReasonText,
    this.startAddress,
    this.destinationAddress,
    this.plannedStartTime,
    this.endStopID,
    this.routeDetails,
    this.paymentMethod,
    this.seatNumber,
    this.row,
    this.column,
    this.seatsCount = 1,
    this.isSubscription = false,
    this.subscriptionId,
    this.canSkipDay = false,
    this.trackingAllowed = false,
    this.subscriptionReference,
    this.roundTripBookingId,
    this.tripLeg,
    this.roundTripReference,
  });

  bool get isBoarded => rideStatus == 1 || boardingStatus == 'boarded';

  bool get isRoundTrip =>
      roundTripBookingId != null ||
      (tripLeg != null && tripLeg!.trim().isNotEmpty);

  String? roundTripLegLabel(bool isArabic) {
    final leg = tripLeg?.trim().toLowerCase();
    if (leg == 'outbound') return isArabic ? 'الذهاب' : 'Outbound';
    if (leg == 'return') return isArabic ? 'العودة' : 'Return';
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'booking_group_id': bookingGroupId,
      'ticket_number': ticketNumber,
      'planned_trip': trip,
      'reservation_date': reservationDate,
      'first_stop': firstStop,
      'last_stop': lastStop,
      'start_stop_id': startStopId,
      'end_point_lat': endPointLatitude,
      'end_point_lng': endPointLongitude,
      'paid_price': paidPrice,
      'ride_status': rideStatus,
      'boarding_status': boardingStatus,
      'boarded_at': boardedAt,
      'no_show_reason_code': noShowReasonCode,
      'no_show_reason_text': noShowReasonText,
      'start_address': startAddress,
      'destination_address': destinationAddress,
      'planned_start_time': plannedStartTime,
      'end_stop_id': endStopID,
      'route_details': routeDetails,
      'payment_method': paymentMethod,
      'seat_number': seatNumber,
      'row': row,
      'column': column,
      'seats_count': seatsCount,
      'is_subscription': isSubscription,
      'subscription_reference': subscriptionReference,
      if (roundTripBookingId != null) 'round_trip_booking_id': roundTripBookingId,
      if (tripLeg != null) 'trip_leg': tripLeg,
      if (roundTripReference != null) 'round_trip_reference': roundTripReference,
    };
  }

  static Reservation fromJson(dynamic json) {
    int? parsedRideStatus;
    if (json['ride_status'] != null) {
      parsedRideStatus = int.tryParse(json['ride_status'].toString());
    }

    int? parsedStartStopId;
    if (json['start_stop_id'] != null) {
      parsedStartStopId = int.tryParse(json['start_stop_id'].toString());
    } else if (json['first_stop'] != null && json['first_stop'] is Map && json['first_stop']['id'] != null) {
      parsedStartStopId = int.tryParse(json['first_stop']['id'].toString());
    }

    int? parsedEndStopId;
    if (json['end_stop_id'] != null) {
      parsedEndStopId = int.tryParse(json['end_stop_id'].toString());
    } else if (json['last_stop'] != null && json['last_stop'] is Map && json['last_stop']['id'] != null) {
      parsedEndStopId = int.tryParse(json['last_stop']['id'].toString());
    }

    return Reservation(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      bookingGroupId: json['booking_group_id']?.toString(),
      ticketNumber: json['ticket_number']?.toString(),
      trip: json['planned_trip'] != null ? Trip.fromJson(json['planned_trip']) : null,
      reservationDate: json['reservation_date']?.toString(),
      firstStop: json['first_stop'] != null ? Stop.fromJson(json['first_stop']) : null,
      lastStop: json['last_stop'] != null ? Stop.fromJson(json['last_stop']) : null,
      startStopId: parsedStartStopId,
      endPointLatitude: json['end_point_lat'] != null ? double.tryParse(json['end_point_lat'].toString()) : null,
      endPointLongitude: json['end_point_lng'] != null ? double.tryParse(json['end_point_lng'].toString()) : null,
      paidPrice: json['paid_price'] != null ? double.tryParse(json['paid_price'].toString()) : null,
      rideStatus: parsedRideStatus,
      boardingStatus: json['boarding_status']?.toString(),
      noShowReasonCode: json['no_show_reason_code']?.toString(),
      noShowReasonText: json['no_show_reason_text']?.toString(),
      boardedAt: json['boarded_at']?.toString(),
      startAddress: json['start_address']?.toString(),
      destinationAddress: json['destination_address']?.toString(),
      plannedStartTime: json['planned_start_time']?.toString(),
      endStopID: parsedEndStopId,
      routeDetails: json['route_details'] != null ? RouteDetails.fromJson(json['route_details']) : null,
      paymentMethod: json['payment_method'] != null ? int.tryParse(json['payment_method'].toString()) : null,
      seatNumber: json['seat_number'] != null ? int.tryParse(json['seat_number'].toString()) : null,
      row: json['row'] != null ? int.tryParse(json['row'].toString()) : null,
      column: json['column'] != null ? int.tryParse(json['column'].toString()) : null,
      seatsCount: json['seats_count'] != null ? (int.tryParse(json['seats_count'].toString()) ?? 1) : 1,
      isSubscription: json['is_subscription'] == true ||
          json['is_subscription'] == 1 ||
          json['is_subscription'] == 'true' ||
          (json['payment_method'] != null && int.tryParse(json['payment_method'].toString()) == 2),
      subscriptionReference: json['subscription_reference']?.toString(),
      subscriptionId: json['subscription_id'] != null ? int.tryParse(json['subscription_id'].toString()) : null,
      canSkipDay: json['can_skip_day'] == true || json['can_skip_day'] == 1,
      trackingAllowed: json['tracking_allowed'] == true,
      roundTripBookingId: json['round_trip_booking_id'] != null
          ? int.tryParse(json['round_trip_booking_id'].toString())
          : null,
      tripLeg: json['trip_leg']?.toString(),
      roundTripReference: (json['round_trip_booking'] is Map
              ? json['round_trip_booking']['booking_reference']
              : json['round_trip_reference'])
          ?.toString(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Reservation &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
