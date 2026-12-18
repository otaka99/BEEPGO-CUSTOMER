import 'package:flutter/material.dart';
import 'package:beepgo_customer/utils/tools.dart';

String? _time(dynamic v) => v == null ? null : Tools.to12h(v.toString());

int? _int(dynamic v) => v == null ? null : int.tryParse(v.toString());
double? _double(dynamic v) => v == null ? null : double.tryParse(v.toString());
bool _bool(dynamic v) => v == true || v?.toString() == '1' || v?.toString() == 'true';

const _arabicWeekday = {1: 'الإثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة', 6: 'السبت', 7: 'الأحد'};

String waitlistArabicWeekday(int? iso) => _arabicWeekday[iso] ?? '';

/// "الثلاثاء 17/12" from yyyy-MM-dd.
String waitlistDayLabel(String? date) {
  final dt = DateTime.tryParse(date ?? '');
  if (dt == null) return date ?? '';
  return '${_arabicWeekday[dt.weekday]} ${dt.day}/${dt.month}';
}

class AvailabilityTrip {
  final String date;
  final int? weekday;
  final String direction; // outbound | return
  final int? plannedTripId;
  final String? departureTime;
  final String status; // available | full | unconfirmed

  AvailabilityTrip({
    required this.date,
    this.weekday,
    required this.direction,
    this.plannedTripId,
    this.departureTime,
    required this.status,
  });

  static AvailabilityTrip fromJson(Map<String, dynamic> json) => AvailabilityTrip(
        date: json['date']?.toString() ?? '',
        weekday: _int(json['weekday']),
        direction: json['direction']?.toString() ?? 'outbound',
        plannedTripId: _int(json['planned_trip_id']),
        departureTime: _time(json['departure_time']),
        status: json['status']?.toString() ?? 'available',
      );
}

class AlternativeTime {
  final int tripId;
  final String? departureTime;
  final int availableTrips;
  final int tripDays;
  final bool selectable;

  AlternativeTime({required this.tripId, this.departureTime, required this.availableTrips, required this.tripDays, required this.selectable});

  static AlternativeTime fromJson(Map<String, dynamic> json) => AlternativeTime(
        tripId: _int(json['trip_id']) ?? 0,
        departureTime: _time(json['departure_time']),
        availableTrips: _int(json['available_trips']) ?? 0,
        tripDays: _int(json['trip_days']) ?? 0,
        selectable: _bool(json['selectable']),
      );
}

class AlternativeStart {
  final String startsAt;
  final int availableTrips;
  final int tripDays;
  final bool selectable;

  AlternativeStart({required this.startsAt, required this.availableTrips, required this.tripDays, required this.selectable});

  static AlternativeStart fromJson(Map<String, dynamic> json) => AlternativeStart(
        startsAt: json['starts_at']?.toString() ?? '',
        availableTrips: _int(json['available_trips']) ?? 0,
        tripDays: _int(json['trip_days']) ?? 0,
        selectable: _bool(json['selectable']),
      );
}

/// Result of the pre-payment availability check (P-01 .. P-06).
class SubscriptionAvailability {
  final String status; // ok | no_schedule | under_confirmation | some_full | all_full | short_period
  final bool canPay;
  final String message;
  final int availableTrips;
  final int tripDays;
  final int requiredTrips;
  final String? startsAt;
  final String? endsAt;
  final String? departureTime;
  final String? returnDepartureTime;
  final List<AvailabilityTrip> unavailableTrips;
  final List<AlternativeTime> alternativeTimes;
  final List<AlternativeStart> alternativeStarts;
  final double? totalPrice;

  SubscriptionAvailability({
    required this.status,
    required this.canPay,
    required this.message,
    required this.availableTrips,
    required this.tripDays,
    required this.requiredTrips,
    this.startsAt,
    this.endsAt,
    this.departureTime,
    this.returnDepartureTime,
    this.unavailableTrips = const [],
    this.alternativeTimes = const [],
    this.alternativeStarts = const [],
    this.totalPrice,
  });

  bool get isFull => status == 'some_full' || status == 'all_full';
  bool get needsNotification => status == 'no_schedule' || status == 'under_confirmation';

  static SubscriptionAvailability fromJson(Map<String, dynamic> json) {
    final alternatives = json['alternatives'] is Map ? Map<String, dynamic>.from(json['alternatives']) : const <String, dynamic>{};
    List<T> list<T>(dynamic raw, T Function(Map<String, dynamic>) f) => (raw as List? ?? const [])
        .whereType<Map>()
        .map((e) => f(Map<String, dynamic>.from(e)))
        .toList();
    return SubscriptionAvailability(
      status: json['status']?.toString() ?? 'ok',
      canPay: _bool(json['can_pay']),
      message: json['message']?.toString() ?? '',
      availableTrips: _int(json['available_trips']) ?? 0,
      tripDays: _int(json['trip_days']) ?? 0,
      requiredTrips: _int(json['required_trips']) ?? 0,
      startsAt: json['starts_at']?.toString(),
      endsAt: json['ends_at']?.toString(),
      departureTime: _time(json['departure_time']),
      returnDepartureTime: _time(json['return_departure_time']),
      unavailableTrips: list(json['unavailable_trips'], AvailabilityTrip.fromJson),
      alternativeTimes: list(alternatives['times'], AlternativeTime.fromJson),
      alternativeStarts: list(alternatives['start_dates'], AlternativeStart.fromJson),
      totalPrice: json['pricing'] is Map ? _double((json['pricing'] as Map)['total_price']) : null,
    );
  }
}

/// A waitlist / notify-me request (REQ-xxxx). Not a subscription until paid.
class WaitlistRequest {
  final int id;
  final String code;
  final String kind; // waitlist | schedule | operations
  final String status; // waiting | notified | converted | expired | cancelled | released | needs_new_start
  final String passType;
  final String? periodType;
  final int? planId;
  final String? routeName;
  final int? tripId;
  final String? departureTime;
  final int? returnTripId;
  final String? returnDepartureTime;
  final int? pickupStopId;
  final String? pickupStopName;
  final int? dropoffStopId;
  final String? dropoffStopName;
  final int? returnPickupStopId;
  final int? returnDropoffStopId;
  final String? startsAt;
  final int? position;
  final int availableTrips;
  final int requiredTrips;
  final DateTime? requestedAt;
  final DateTime? holdExpiresAt;
  final int? holdSecondsLeft;
  final int requeueCount;
  final int maxRequeues;
  final String? closeReason;

  WaitlistRequest({
    required this.id,
    required this.code,
    required this.kind,
    required this.status,
    required this.passType,
    this.periodType,
    this.planId,
    this.routeName,
    this.tripId,
    this.departureTime,
    this.returnTripId,
    this.returnDepartureTime,
    this.pickupStopId,
    this.pickupStopName,
    this.dropoffStopId,
    this.dropoffStopName,
    this.returnPickupStopId,
    this.returnDropoffStopId,
    this.startsAt,
    this.position,
    required this.availableTrips,
    required this.requiredTrips,
    this.requestedAt,
    this.holdExpiresAt,
    this.holdSecondsLeft,
    required this.requeueCount,
    required this.maxRequeues,
    this.closeReason,
  });

  bool get isOpen => status == 'waiting' || status == 'notified' || status == 'needs_new_start';
  bool get isRoundTrip => passType == 'round_trip';

  String get planLabel => periodType == 'monthly' ? 'شهري' : 'أسبوعي';

  /// Same words and colours as the dashboard board.
  String get statusLabel {
    switch (status) {
      case 'waiting':
        if (kind == 'schedule') return 'بانتظار الجدول';
        if (kind == 'operations') return 'بانتظار العمليات';
        if (kind == 'time_change') return 'بانتظار الميعاد الجديد';
        return 'في الانتظار';
      case 'notified':
        return 'تم الإشعار';
      case 'converted':
        return kind == 'time_change' ? 'تم تغيير الميعاد' : 'تحوّل لاشتراك';
      case 'expired':
        return 'انتهت المهلة';
      case 'cancelled':
        return 'ملغي';
      case 'released':
        return 'تم ترك الدور';
      case 'needs_new_start':
        return 'يحتاج تاريخ بداية';
      default:
        return status;
    }
  }

  Color get statusColor {
    switch (status) {
      case 'waiting':
        return const Color(0xFF082C69);
      case 'notified':
        return const Color(0xFFF5A114);
      case 'converted':
        return const Color(0xFF16A36D);
      case 'needs_new_start':
        return const Color(0xFFB45309);
      default:
        return const Color(0xFF64748B);
    }
  }

  /// Body to join again with the same choices.
  Map<String, Object?> toJoinBody() => {
        'pass_type': passType,
        'trip_id': tripId,
        if (planId != null) 'plan_id': planId else 'period_type': periodType ?? 'weekly',
        'pickup_stop_id': pickupStopId,
        'dropoff_stop_id': dropoffStopId,
        'return_trip_id': returnTripId,
        'return_pickup_stop_id': returnPickupStopId,
        'return_dropoff_stop_id': returnDropoffStopId,
        'starts_at': startsAt,
      };

  static WaitlistRequest fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;
    final route = map(json['route']);
    final pickup = map(json['pickup_stop']);
    final dropoff = map(json['dropoff_stop']);
    return WaitlistRequest(
      id: _int(json['id']) ?? 0,
      code: json['request_code']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'waitlist',
      status: json['status']?.toString() ?? 'waiting',
      passType: json['pass_type']?.toString() ?? 'one_way',
      periodType: json['period_type']?.toString(),
      planId: _int(json['plan_id']),
      routeName: route?['name']?.toString(),
      tripId: _int(json['trip_id']),
      departureTime: _time(json['departure_time']),
      returnTripId: _int(json['return_trip_id']),
      returnDepartureTime: _time(json['return_departure_time']),
      pickupStopId: _int(pickup?['id']),
      pickupStopName: pickup?['name']?.toString(),
      dropoffStopId: _int(dropoff?['id']),
      dropoffStopName: dropoff?['name']?.toString(),
      returnPickupStopId: _int(json['return_pickup_stop_id']),
      returnDropoffStopId: _int(json['return_dropoff_stop_id']),
      startsAt: json['starts_at']?.toString(),
      position: _int(json['position']),
      availableTrips: _int(json['available_trips']) ?? 0,
      requiredTrips: _int(json['required_trips']) ?? 0,
      requestedAt: DateTime.tryParse(json['requested_at']?.toString() ?? '')?.toLocal(),
      holdExpiresAt: DateTime.tryParse(json['hold_expires_at']?.toString() ?? '')?.toLocal(),
      holdSecondsLeft: _int(json['hold_seconds_left']),
      requeueCount: _int(json['requeue_count']) ?? 0,
      maxRequeues: _int(json['max_requeues']) ?? 1,
      closeReason: json['close_reason']?.toString(),
    );
  }
}
