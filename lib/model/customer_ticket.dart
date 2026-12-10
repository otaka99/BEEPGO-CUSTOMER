import 'package:flutter/material.dart';

class TicketCategoryInfo {
  final String key;
  final String nameAr;
  final String description;
  final bool requiresReservation;
  final bool requiresStartedTrip;
  final bool requiresRefundOrReservation;
  final String icon;

  TicketCategoryInfo({
    required this.key,
    required this.nameAr,
    required this.description,
    required this.requiresReservation,
    required this.requiresStartedTrip,
    this.requiresRefundOrReservation = false,
    required this.icon,
  });

  factory TicketCategoryInfo.fromJson(Map<String, dynamic> json) {
    return TicketCategoryInfo(
      key: json['key']?.toString() ?? '',
      nameAr: json['name_ar']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      requiresReservation: json['requires_reservation'] == true,
      requiresStartedTrip: json['requires_started_trip'] == true,
      requiresRefundOrReservation: json['requires_refund_or_reservation'] == true,
      icon: json['icon']?.toString() ?? 'help_outline',
    );
  }

  IconData get iconData {
    switch (key) {
      case 'booking_issue':
        return Icons.confirmation_number_outlined;
      case 'payment_issue':
        return Icons.payment_outlined;
      case 'refund_followup':
        return Icons.currency_exchange_outlined;
      case 'subscription_issue':
        return Icons.card_membership_outlined;
      case 'trip_service_issue':
        return Icons.directions_bus_outlined;
      case 'driver_complaint':
        return Icons.person_off_outlined;
      case 'technical_support':
        return Icons.build_outlined;
      case 'inquiry':
        return Icons.help_outline;
      case 'suggestion':
        return Icons.lightbulb_outline;
      case 'other':
      default:
        return Icons.more_horiz_outlined;
    }
  }
}

class EligibleReservation {
  final int id;
  final String ticketNumber;
  final String routeName;
  final String tripDate;
  final String? tripTime;
  final String? driverName;
  final int? driverId;
  final String? boardingStatus;
  final int? rideStatus;
  final double? tripPrice;
  final bool canComplainTrip;

  EligibleReservation({
    required this.id,
    required this.ticketNumber,
    required this.routeName,
    required this.tripDate,
    this.tripTime,
    this.driverName,
    this.driverId,
    this.boardingStatus,
    this.rideStatus,
    this.tripPrice,
    required this.canComplainTrip,
  });

  factory EligibleReservation.fromJson(Map<String, dynamic> json) {
    return EligibleReservation(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      ticketNumber: json['ticket_number']?.toString() ?? '',
      routeName: json['route_name']?.toString() ?? 'رحلة',
      tripDate: json['trip_date']?.toString() ?? '',
      tripTime: json['trip_time']?.toString(),
      driverName: json['driver_name']?.toString(),
      driverId: json['driver_id'] != null ? int.tryParse(json['driver_id'].toString()) : null,
      boardingStatus: json['boarding_status']?.toString(),
      rideStatus: json['ride_status'] != null ? int.tryParse(json['ride_status'].toString()) : null,
      tripPrice: json['trip_price'] != null ? double.tryParse(json['trip_price'].toString()) : null,
      canComplainTrip: json['can_complain_trip'] == true,
    );
  }
}

class EligibleRefundRequest {
  final int id;
  final String requestCode;
  final String status;
  final double? requestedAmount;
  final String? createdAt;

  EligibleRefundRequest({
    required this.id,
    required this.requestCode,
    required this.status,
    this.requestedAmount,
    this.createdAt,
  });

  factory EligibleRefundRequest.fromJson(Map<String, dynamic> json) {
    return EligibleRefundRequest(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      requestCode: json['request_code']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      requestedAmount: json['requested_amount'] != null ? double.tryParse(json['requested_amount'].toString()) : null,
      createdAt: json['created_at']?.toString(),
    );
  }
}

class CustomerTicketSummary {
  final int id;
  final String ticketCode;
  final String category;
  final String categoryLabel;
  final String subject;
  final String statusKey;
  final String customerStatusLabel;
  final Color statusTextColor;
  final Color statusBgColor;
  final int? reservationId;
  final String? ticketNumber;
  final String? routeName;
  final int? refundRequestId;
  final String? refundCode;
  final String? createdAt;
  final String? updatedAt;
  final String? latestMessageText;
  final String? latestMessageSender;
  final String? latestMessageTime;

  CustomerTicketSummary({
    required this.id,
    required this.ticketCode,
    required this.category,
    required this.categoryLabel,
    required this.subject,
    required this.statusKey,
    required this.customerStatusLabel,
    required this.statusTextColor,
    required this.statusBgColor,
    this.reservationId,
    this.ticketNumber,
    this.routeName,
    this.refundRequestId,
    this.refundCode,
    this.createdAt,
    this.updatedAt,
    this.latestMessageText,
    this.latestMessageSender,
    this.latestMessageTime,
  });

  factory CustomerTicketSummary.fromJson(Map<String, dynamic> json) {
    Color txtColor = const Color(0xFF0369A1);
    Color bgColor = const Color(0xFFE0F2FE);

    if (json['customer_status_color'] is Map) {
      var cMap = json['customer_status_color'];
      if (cMap['text'] != null) {
        txtColor = _parseHexColor(cMap['text'].toString(), txtColor);
      }
      if (cMap['bg'] != null) {
        bgColor = _parseHexColor(cMap['bg'].toString(), bgColor);
      }
    }

    var latest = json['latest_message'];

    return CustomerTicketSummary(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      ticketCode: json['ticket_code']?.toString() ?? '',
      category: json['category']?.toString() ?? 'other',
      categoryLabel: json['category_label']?.toString() ?? 'طلب دعم',
      subject: json['subject']?.toString() ?? '',
      statusKey: json['status_key']?.toString() ?? 'new',
      customerStatusLabel: json['customer_status_label']?.toString() ?? 'تم استلام الطلب',
      statusTextColor: txtColor,
      statusBgColor: bgColor,
      reservationId: json['reservation_id'] != null ? int.tryParse(json['reservation_id'].toString()) : null,
      ticketNumber: json['ticket_number']?.toString(),
      routeName: json['route_name']?.toString(),
      refundRequestId: json['refund_request_id'] != null ? int.tryParse(json['refund_request_id'].toString()) : null,
      refundCode: json['refund_code']?.toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      latestMessageText: latest is Map ? latest['text']?.toString() : null,
      latestMessageSender: latest is Map ? latest['sender_type']?.toString() : null,
      latestMessageTime: latest is Map ? latest['created_at']?.toString() : null,
    );
  }

  static Color _parseHexColor(String hex, Color fallback) {
    try {
      String clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      } else if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
    } catch (_) {}
    return fallback;
  }
}

class CustomerTicketMessage {
  final int id;
  final String message;
  final bool isCustomer;
  final String senderName;
  final String? createdAt;

  CustomerTicketMessage({
    required this.id,
    required this.message,
    required this.isCustomer,
    required this.senderName,
    this.createdAt,
  });

  factory CustomerTicketMessage.fromJson(Map<String, dynamic> json) {
    return CustomerTicketMessage(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      message: json['message']?.toString() ?? '',
      isCustomer: json['is_customer'] == true,
      senderName: json['sender_name']?.toString() ?? (json['is_customer'] == true ? 'أنت' : 'خدمة العملاء'),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class CustomerTicketAttachment {
  final int id;
  final String originalName;
  final String fileSize;
  final String mimeType;
  final String downloadUrl;

  CustomerTicketAttachment({
    required this.id,
    required this.originalName,
    required this.fileSize,
    required this.mimeType,
    required this.downloadUrl,
  });

  factory CustomerTicketAttachment.fromJson(Map<String, dynamic> json) {
    return CustomerTicketAttachment(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      originalName: json['original_name']?.toString() ?? 'file',
      fileSize: json['file_size']?.toString() ?? '',
      mimeType: json['mime_type']?.toString() ?? '',
      downloadUrl: json['download_url']?.toString() ?? '',
    );
  }

  bool get isImage {
    final lower = (mimeType + originalName).toLowerCase();
    return lower.contains('image') || lower.contains('png') || lower.contains('jpg') || lower.contains('jpeg') || lower.contains('webp');
  }
}

class CustomerTicketDetail {
  final int id;
  final String ticketCode;
  final String category;
  final String categoryLabel;
  final String subject;
  final String statusKey;
  final String customerStatusLabel;
  final Color statusTextColor;
  final Color statusBgColor;
  final bool isClosed;
  final bool isWaitingCustomer;
  final String? createdAt;
  final String? updatedAt;
  final String? originalMessage;
  final EligibleReservation? reservation;
  final EligibleRefundRequest? refundRequest;
  final List<CustomerTicketMessage> messages;
  final List<CustomerTicketAttachment> attachments;

  CustomerTicketDetail({
    required this.id,
    required this.ticketCode,
    required this.category,
    required this.categoryLabel,
    required this.subject,
    required this.statusKey,
    required this.customerStatusLabel,
    required this.statusTextColor,
    required this.statusBgColor,
    required this.isClosed,
    required this.isWaitingCustomer,
    this.createdAt,
    this.updatedAt,
    this.originalMessage,
    this.reservation,
    this.refundRequest,
    required this.messages,
    required this.attachments,
  });

  factory CustomerTicketDetail.fromJson(Map<String, dynamic> json) {
    Color txtColor = const Color(0xFF0369A1);
    Color bgColor = const Color(0xFFE0F2FE);

    if (json['customer_status_color'] is Map) {
      var cMap = json['customer_status_color'];
      if (cMap['text'] != null) {
        txtColor = CustomerTicketSummary._parseHexColor(cMap['text'].toString(), txtColor);
      }
      if (cMap['bg'] != null) {
        bgColor = CustomerTicketSummary._parseHexColor(cMap['bg'].toString(), bgColor);
      }
    }

    var msgsRaw = json['messages'];
    List<CustomerTicketMessage> parsedMsgs = [];
    if (msgsRaw is List) {
      parsedMsgs = msgsRaw
          .whereType<Map>()
          .map((m) => CustomerTicketMessage.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }

    var attsRaw = json['attachments'];
    List<CustomerTicketAttachment> parsedAtts = [];
    if (attsRaw is List) {
      parsedAtts = attsRaw
          .whereType<Map>()
          .map((a) => CustomerTicketAttachment.fromJson(Map<String, dynamic>.from(a)))
          .toList();
    }

    EligibleReservation? parsedRes;
    if (json['reservation'] is Map) {
      parsedRes = EligibleReservation.fromJson(Map<String, dynamic>.from(json['reservation']));
    }

    EligibleRefundRequest? parsedRef;
    if (json['refund_request'] is Map) {
      parsedRef = EligibleRefundRequest.fromJson(Map<String, dynamic>.from(json['refund_request']));
    }

    return CustomerTicketDetail(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      ticketCode: json['ticket_code']?.toString() ?? '',
      category: json['category']?.toString() ?? 'other',
      categoryLabel: json['category_label']?.toString() ?? 'طلب دعم',
      subject: json['subject']?.toString() ?? '',
      statusKey: json['status_key']?.toString() ?? 'new',
      customerStatusLabel: json['customer_status_label']?.toString() ?? 'تم استلام الطلب',
      statusTextColor: txtColor,
      statusBgColor: bgColor,
      isClosed: json['is_closed'] == true,
      isWaitingCustomer: json['is_waiting_customer'] == true,
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      originalMessage: json['original_message']?.toString(),
      reservation: parsedRes,
      refundRequest: parsedRef,
      messages: parsedMsgs,
      attachments: parsedAtts,
    );
  }
}
