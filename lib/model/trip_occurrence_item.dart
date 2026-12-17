import 'package:beepgo_customer/utils/tools.dart';
class TripOccurrenceItem {
  final int plannedTripId;
  final int? routeId;
  final int? parentTripId;
  final String plannedDate;
  final String departureTime;
  final String? arrivalTime;
  final String? pickupTime;
  final int? availableSeats;
  final bool hasDriver;
  final bool hasBus;
  final bool isSoldOut;
  final double? price;
  final String? originStopName;
  final String? destinationStopName;
  final int? durationMinutes;
  final int? roundTripGroupId;
  final bool supportsRoundTrip;
  final String? tripDirection;
  final dynamic rawData;

  const TripOccurrenceItem({
    required this.plannedTripId,
    this.routeId,
    this.parentTripId,
    required this.plannedDate,
    required this.departureTime,
    this.arrivalTime,
    this.pickupTime,
    this.availableSeats,
    this.hasDriver = true,
    this.hasBus = true,
    this.isSoldOut = false,
    this.price,
    this.originStopName,
    this.destinationStopName,
    this.durationMinutes,
    this.roundTripGroupId,
    this.supportsRoundTrip = false,
    this.tripDirection,
    this.rawData,
  });

  static String? _extractHhMm(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final token = trimmed.contains(' ') ? trimmed.split(' ').last : trimmed;
    final parts = token.split(':');
    if (parts.length >= 2) {
      final hh = int.tryParse(parts[0]);
      final mm = int.tryParse(parts[1]);
      if (hh != null && mm != null) {
        return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
      }
    }
    return token;
  }

  // shown to customers: 12-hour ("6:50 ص")
  String get formattedDepartureTime => Tools.to12h(_extractHhMm(displayTime) ?? displayTime);

  String? get formattedArrivalTime {
    final t = _extractHhMm(arrivalTime);
    return t == null ? null : Tools.to12h(t);
  }

  /// Ride length between the shown pickup and arrival times (matches what the card shows);
  /// the trip's stored duration only when one of the times is missing.
  int? get computedDurationMinutes {
    final fallback = (durationMinutes != null && durationMinutes! > 0) ? durationMinutes : null;
    // the raw 24h "HH:mm" values (the formatted ones are 12h with ص/م and can't be subtracted)
    final dep = _extractHhMm(displayTime) ?? '';
    final arr = _extractHhMm(arrivalTime);
    if (arr == null || dep.isEmpty) return fallback;
    final depParts = dep.split(':');
    final arrParts = arr.split(':');
    if (depParts.length < 2 || arrParts.length < 2) return fallback;
    final depMins = (int.tryParse(depParts[0]) ?? -1) * 60 + (int.tryParse(depParts[1]) ?? -1);
    final arrMins = (int.tryParse(arrParts[0]) ?? -1) * 60 + (int.tryParse(arrParts[1]) ?? -1);
    if (depMins < 0 || arrMins < 0) return fallback;
    var diff = arrMins - depMins;
    if (diff < 0) diff += 24 * 60;
    return (diff > 0 && diff <= 12 * 60) ? diff : fallback;
  }

  /// Display time: prefers pickupTime if available and non-empty, otherwise departureTime.
  String get displayTime {
    if (pickupTime != null && pickupTime!.trim().isNotEmpty) {
      return pickupTime!.trim();
    }
    return departureTime.trim();
  }

  /// Check whether this occurrence's scheduled pickup/departure has already passed on [todayDateStr] (format YYYY-MM-DD).
  bool isPassedOnToday(String todayDateStr, String currentTimeStr) {
    if (plannedDate != todayDateStr) {
      return false;
    }
    final t = displayTime;
    final comparableTime = t.length == 5 ? '$t:00' : t;
    final comparableCurrent = currentTimeStr.length == 5 ? '$currentTimeStr:00' : currentTimeStr;
    return comparableTime.compareTo(comparableCurrent) <= 0;
  }

  /// Whether the occurrence is selectable by customer.
  /// Missing driver or vehicle does NOT block selection/booking.
  bool get isSelectable {
    if (hasBus && isSoldOut) return false;
    if (hasBus && availableSeats != null && availableSeats! <= 0) return false;
    return true;
  }

  /// Formatted seat availability label adhering to strict display rules:
  /// - remaining = 1 -> "1 مقعد متاح"
  /// - remaining = 2 -> "2 مقعد متاح"
  /// - remaining = 3 -> "3 مقاعد متاحة"
  /// - remaining > 3 -> "+3 مقاعد متاحة"
  /// - unassigned -> "متاح للحجز"
  /// - sold out -> "اكتمل الحجز"
  String getSeatAvailabilityLabel({required bool isArabic}) {
    if (hasBus && (isSoldOut || (availableSeats != null && availableSeats! <= 0))) {
      return isArabic ? 'اكتمل الحجز' : 'Sold Out';
    }
    if (availableSeats == null || !hasBus) {
      return isArabic ? 'متاح للحجز' : 'Available';
    }
    if (availableSeats == 1) {
      return isArabic ? '1 مقعد متاح' : '1 seat';
    } else if (availableSeats == 2) {
      return isArabic ? '2 مقعد متاح' : '2 seats';
    } else if (availableSeats == 3) {
      return isArabic ? '3 مقاعد متاحة' : '3 seats';
    } else {
      return isArabic ? '+3 مقاعد متاحة' : '+3 seats';
    }
  }
}
