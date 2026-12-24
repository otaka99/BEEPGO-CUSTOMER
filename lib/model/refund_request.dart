class RefundEligibilitySeat {
  final int id;
  final String? seatNumber;
  final String? ticketNumber;
  final double paidPrice;
  final int rideStatus;

  RefundEligibilitySeat({
    required this.id,
    this.seatNumber,
    this.ticketNumber,
    required this.paidPrice,
    required this.rideStatus,
  });

  factory RefundEligibilitySeat.fromJson(Map<String, dynamic> json) {
    return RefundEligibilitySeat(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      seatNumber: json['seat_number']?.toString(),
      ticketNumber: json['ticket_number']?.toString(),
      paidPrice: json['paid_price'] != null ? (double.tryParse(json['paid_price'].toString()) ?? 0.0) : 0.0,
      rideStatus: json['ride_status'] is int ? json['ride_status'] : (int.tryParse(json['ride_status'].toString()) ?? 0),
    );
  }
}

class RefundEligibility {
  final bool isEligible;
  final String? reason;
  final double maxRefundableAmount;
  final int? paymentMethod;
  final int seatsCount;
  final List<RefundEligibilitySeat> seats;

  RefundEligibility({
    required this.isEligible,
    this.reason,
    required this.maxRefundableAmount,
    this.paymentMethod,
    required this.seatsCount,
    required this.seats,
  });

  factory RefundEligibility.fromJson(Map<String, dynamic> json) {
    var rawSeats = json['seats'];
    List<RefundEligibilitySeat> parsedSeats = [];
    if (rawSeats is List) {
      parsedSeats = rawSeats
          .whereType<Map>()
          .map((s) => RefundEligibilitySeat.fromJson(Map<String, dynamic>.from(s)))
          .toList();
    }

    final maxAmount = json['max_refundable_amount'] != null
        ? (double.tryParse(json['max_refundable_amount'].toString()) ?? 0.0)
        : 0.0;
    final serverEligible = json['is_eligible'] == true || json['is_eligible'] == 1 || json['is_eligible'] == '1';
    // nothing was paid: never shown as eligible (also enforced by the server)
    final noPaidAmount = serverEligible && maxAmount <= 0;

    return RefundEligibility(
      isEligible: serverEligible && !noPaidAmount,
      reason: noPaidAmount
          ? 'لا يوجد مبلغ مدفوع لهذا الحجز، لذلك لا يوجد ما يمكن استرداده.'
          : json['reason']?.toString(),
      maxRefundableAmount: maxAmount,
      paymentMethod: json['payment_method'] != null ? int.tryParse(json['payment_method'].toString()) : null,
      seatsCount: json['seats_count'] is int ? json['seats_count'] : (int.tryParse(json['seats_count']?.toString() ?? '0') ?? parsedSeats.length),
      seats: parsedSeats,
    );
  }
}

class RefundSeatItem {
  final String? seatNumber;
  final String? ticketNumber;
  final double paidAmount;

  RefundSeatItem({
    this.seatNumber,
    this.ticketNumber,
    required this.paidAmount,
  });

  factory RefundSeatItem.fromJson(Map<String, dynamic> json) {
    return RefundSeatItem(
      seatNumber: json['seat_number']?.toString(),
      ticketNumber: json['ticket_number']?.toString(),
      paidAmount: json['paid_amount'] != null ? (double.tryParse(json['paid_amount'].toString()) ?? 0.0) : 0.0,
    );
  }
}

class RefundHistoryItem {
  final String? action;
  final String? fromStatus;
  final String? toStatus;
  final String? toLabel;
  final String? createdAt;

  RefundHistoryItem({
    this.action,
    this.fromStatus,
    this.toStatus,
    this.toLabel,
    this.createdAt,
  });

  factory RefundHistoryItem.fromJson(Map<String, dynamic> json) {
    return RefundHistoryItem(
      action: json['action']?.toString(),
      fromStatus: json['from_status']?.toString(),
      toStatus: json['to_status']?.toString(),
      toLabel: json['to_label']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class RefundRequest {
  // Canonical Production Backend Status Constants
  static const String statusSubmitted = 'submitted';
  static const String statusCustomerServiceReview = 'customer_service_review';
  static const String statusSentToFinance = 'sent_to_finance';
  static const String statusFinanceApproved = 'finance_approved';
  static const String statusFinanceRejected = 'finance_rejected';
  static const String statusRefunded = 'refunded';
  static const String statusCustomerNotified = 'customer_notified';
  static const String statusRejectedByCustomerService = 'rejected_by_customer_service';

  // Backwards Compatibility Aliases (tolerated for legacy or external callers)
  static const String aliasUnderReview = 'under_review';
  static const String aliasCsApproved = 'cs_approved';
  static const String aliasProcessing = 'processing';
  static const String aliasCompleted = 'completed';
  static const String aliasCsRejected = 'cs_rejected';

  final int id;
  final String requestCode;
  final String? bookingRef;
  final String? routeName;
  final String? tripDate;
  final String? refundType; // 'full' or 'partial' or null
  final String? refundTypeLabel;
  final String? paymentMethodLabel;
  final double requestedAmount;
  final double? approvedAmount;
  final String? reason;
  final String status;
  final String? statusLabel;
  final String? statusColor;
  final String? rejectionReason;
  final String? submittedAt;
  final String? refundedAt;
  final int seatsCount;
  final List<RefundSeatItem> seats;
  final List<RefundHistoryItem> history;

  RefundRequest({
    required this.id,
    required this.requestCode,
    this.bookingRef,
    this.routeName,
    this.tripDate,
    this.refundType,
    this.refundTypeLabel,
    this.paymentMethodLabel,
    required this.requestedAmount,
    this.approvedAmount,
    this.reason,
    required this.status,
    this.statusLabel,
    this.statusColor,
    this.rejectionReason,
    this.submittedAt,
    this.refundedAt,
    this.seatsCount = 0,
    this.seats = const [],
    this.history = const [],
  });

  bool get isRejected =>
      status == statusFinanceRejected ||
      status == statusRejectedByCustomerService ||
      status == aliasCsRejected;

  bool get isCompleted =>
      status == statusRefunded ||
      status == statusCustomerNotified ||
      status == aliasCompleted;

  bool get isActive => !isRejected && !isCompleted;

  /// Returns 1-based timeline step (1 to 5), or -1 if rejected.
  int get timelineStep {
    switch (status) {
      case statusSubmitted:
        return 1;
      case statusCustomerServiceReview:
      case aliasUnderReview:
        return 2;
      case statusSentToFinance:
      case statusFinanceApproved:
      case aliasCsApproved:
      case aliasProcessing:
        return 3;
      case statusRefunded:
        return 4;
      case statusCustomerNotified:
      case aliasCompleted:
        return 5;
      case statusFinanceRejected:
      case statusRejectedByCustomerService:
      case aliasCsRejected:
        return -1;
      default:
        return 1;
    }
  }

  factory RefundRequest.fromJson(Map<String, dynamic> json) {
    var rawSeats = json['seats'];
    List<RefundSeatItem> parsedSeats = [];
    if (rawSeats is List) {
      parsedSeats = rawSeats
          .whereType<Map>()
          .map((s) => RefundSeatItem.fromJson(Map<String, dynamic>.from(s)))
          .toList();
    }

    var rawHistory = json['history'];
    List<RefundHistoryItem> parsedHistory = [];
    if (rawHistory is List) {
      parsedHistory = rawHistory
          .whereType<Map>()
          .map((h) => RefundHistoryItem.fromJson(Map<String, dynamic>.from(h)))
          .toList();
    }

    return RefundRequest(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      requestCode: json['request_code']?.toString() ?? '',
      bookingRef: json['booking_ref']?.toString(),
      routeName: json['route_name']?.toString(),
      tripDate: json['trip_date']?.toString(),
      refundType: json['refund_type']?.toString(),
      refundTypeLabel: json['refund_type_label']?.toString(),
      paymentMethodLabel: json['payment_method_label']?.toString(),
      requestedAmount: json['requested_amount'] != null
          ? (double.tryParse(json['requested_amount'].toString()) ?? 0.0)
          : 0.0,
      approvedAmount: json['approved_amount'] != null
          ? double.tryParse(json['approved_amount'].toString())
          : null,
      reason: json['reason']?.toString(),
      status: json['status']?.toString() ?? statusSubmitted,
      statusLabel: json['status_label']?.toString(),
      statusColor: json['status_color']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      submittedAt: json['submitted_at']?.toString(),
      refundedAt: json['refunded_at']?.toString(),
      seatsCount: json['seats_count'] is int
          ? json['seats_count']
          : (int.tryParse(json['seats_count']?.toString() ?? '0') ?? parsedSeats.length),
      seats: parsedSeats,
      history: parsedHistory,
    );
  }
}
