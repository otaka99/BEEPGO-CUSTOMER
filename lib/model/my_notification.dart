

import 'dart:convert';
import 'package:intl/intl.dart';

class MyNotification {
  int? id;
  int? seen;
  String? message;
  String? createdAt;
  String? type;
  String? actionUrl;
  dynamic data;

  MyNotification({
    this.id,
    this.seen,
    this.message,
    this.createdAt,
    this.type,
    this.actionUrl,
    this.data,
  });

  bool get isEmergency => type == 'emergency_trip_ended';
  bool get isTicket => type == 'ticket' || type == 'ticket_update';
  bool get isRefund => type == 'refund' || type == 'refund_request';

  int? get ticketId {
    if (data is Map) {
      final t = data['complaint_id'] ?? data['ticket_id'] ?? (isTicket ? data['id'] : null);
      if (t is int) return t;
      if (t != null) return int.tryParse(t.toString());
    }
    return null;
  }

  int? get refundRequestId {
    if (data is Map) {
      final r = data['refund_request_id'] ?? data['refund_id'] ?? (isRefund ? data['id'] : null);
      if (r is int) return r;
      if (r != null) return int.tryParse(r.toString());
    }
    return null;
  }

  int? get reservationId {
    if (data is Map) {
      final res = data['reservation_id'];
      if (res is int) return res;
      if (res != null) return int.tryParse(res.toString());
    }
    return null;
  }

  int? get plannedTripId {
    if (data is Map) {
      final pt = data['planned_trip_id'];
      if (pt is int) return pt;
      if (pt != null) return int.tryParse(pt.toString());
    }
    return null;
  }

  String getTitle(bool isArabic) {
    if (data is Map) {
      if (isEmergency) {
        final title = isArabic ? data['title_ar'] : data['title_en'];
        if (title != null && title.toString().trim().isNotEmpty) {
          return title.toString().trim();
        }
      }
      final genTitle = data['title'] ?? (isArabic ? data['title_ar'] : data['title_en']);
      if (genTitle != null && genTitle.toString().trim().isNotEmpty) {
        return genTitle.toString().trim();
      }
    }

    if (isEmergency) {
      return isArabic ? 'تم إنهاء الرحلة طارئاً' : 'Trip Ended Due to Emergency';
    }

    if (isTicket) {
      return isArabic ? 'الدعم الفني والشكاوى' : 'Support & Tickets';
    }

    if (isRefund) {
      return isArabic ? 'طلبات الاسترداد' : 'Refund Requests';
    }

    // Keyword based title fallback for legacy notifications
    final msg = message?.toLowerCase() ?? '';
    if (msg.contains('approaching') ||
        msg.contains('approach') ||
        msg.contains('arrive') ||
        msg.contains('arriving') ||
        msg.contains('bus') ||
        msg.contains('الحافلة') ||
        msg.contains('تقترب')) {
      return isArabic ? 'اقتراب الحافلة' : 'Bus Approaching';
    } else if (msg.contains('success') ||
        msg.contains('paid') ||
        msg.contains('payment') ||
        msg.contains('charged') ||
        msg.contains('refund') ||
        msg.contains('خصم') ||
        msg.contains('دفع') ||
        msg.contains('محفظة')) {
      return isArabic ? 'عملية دفع' : 'Payment Update';
    } else if (msg.contains('confirm') ||
        msg.contains('booking') ||
        msg.contains('reserved') ||
        msg.contains('reservation') ||
        msg.contains('حجز') ||
        msg.contains('تأكيد')) {
      return isArabic ? 'تأكيد الحجز' : 'Booking Confirmed';
    } else if (msg.contains('route') ||
        msg.contains('path') ||
        msg.contains('track') ||
        msg.contains('stop') ||
        msg.contains('station') ||
        msg.contains('مسار') ||
        msg.contains('محطة')) {
      return isArabic ? 'تحديث المسار' : 'Route Update';
    }

    return isArabic ? 'تنبيه من بيپ جو' : 'BeepGo Update';
  }

  String getBody(bool isArabic) {
    if (data is Map && isEmergency) {
      final body = isArabic ? data['body_ar'] : data['body_en'];
      if (body != null && body.toString().trim().isNotEmpty) {
        return body.toString().trim();
      }
    }
    return message ?? '';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'seen': seen,
      'message': message,
      'type': type,
      'action_url': actionUrl,
      'data': data,
      'created_at': createdAt,
    };
  }

  static MyNotification fromJson(dynamic json) {
    dynamic parsedData;
    if (json['data'] != null) {
      if (json['data'] is Map) {
        parsedData = json['data'];
      } else if (json['data'] is String) {
        try {
          parsedData = jsonDecode(json['data']);
        } catch (_) {
          parsedData = json['data'];
        }
      }
    }

    String? formattedDate;
    if (json['created_at'] != null) {
      try {
        final parsed = DateTime.parse(json['created_at'].toString()).toLocal();
        formattedDate = DateFormat('yyyy-MM-dd hh:mm aa').format(parsed);
      } catch (_) {
        formattedDate = json['created_at'].toString();
      }
    }

    int? seenVal;
    if (json['seen'] is bool) {
      seenVal = json['seen'] == true ? 1 : 0;
    } else if (json['seen'] is num) {
      seenVal = (json['seen'] as num).toInt();
    } else if (json['seen'] != null) {
      seenVal = int.tryParse(json['seen'].toString()) ?? 0;
    }

    return MyNotification(
      id: json['id'] is num
          ? (json['id'] as num).toInt()
          : (json['id'] != null ? int.tryParse(json['id'].toString()) : null),
      seen: seenVal,
      message: json['message']?.toString(),
      type: json['type']?.toString(),
      actionUrl: json['action_url']?.toString(),
      data: parsedData,
      createdAt: formattedDate,
    );
  }
}
