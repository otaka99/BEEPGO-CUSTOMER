/// Seats the customer can still book on one planned trip, and the stops they must use
/// when they already hold seats on it (`GET planned-trips/{id}/seat-allowance`).
class SeatAllowance {
  /// Used until the server answers, and by guests.
  static const int defaultMaxSeats = 3;

  final int maxSeats;
  final int bookedSeats;
  final int remainingSeats;
  final int? startStopId;
  final int? endStopId;

  const SeatAllowance({
    required this.maxSeats,
    required this.bookedSeats,
    required this.remainingSeats,
    this.startStopId,
    this.endStopId,
  });

  bool get hasBooking => bookedSeats > 0;
  bool get isFull => remainingSeats <= 0;

  factory SeatAllowance.fromJson(Map<String, dynamic> json) {
    int? parse(Object? value) => int.tryParse(value?.toString() ?? '');
    final max = parse(json['max_seats']) ?? defaultMaxSeats;
    final booked = parse(json['booked_seats']) ?? 0;
    return SeatAllowance(
      maxSeats: max,
      bookedSeats: booked,
      remainingSeats: parse(json['remaining_seats']) ?? max,
      startStopId: parse(json['start_stop_id']),
      endStopId: parse(json['end_stop_id']),
    );
  }

  static String sameStopsNote(bool isArabic) => isArabic
      ? 'لديك حجز على هذه الرحلة، يمكنك إضافة مقاعد من نفس المحطات فقط'
      : 'You already have a booking on this trip, you can only add seats from the same stops';
}
