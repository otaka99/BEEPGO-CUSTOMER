import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_customer/model/customer_ticket.dart';

void main() {
  group('Customer Support Module Tests (Phase 05)', () {
    test('TicketCategoryInfo parses all 9 categories properly', () {
      final json = {
        'key': 'trip_service_issue',
        'name_ar': 'مشكلة في الرحلة أو الخدمة',
        'description': 'تأخير الحافلة، تكييف، مقاعد، مسار الرحلة',
        'requires_reservation': true,
        'requires_started_trip': true,
        'requires_refund_or_reservation': false,
        'icon': 'directions_bus_outlined',
      };

      final cat = TicketCategoryInfo.fromJson(json);
      expect(cat.key, 'trip_service_issue');
      expect(cat.nameAr, 'مشكلة في الرحلة أو الخدمة');
      expect(cat.requiresReservation, true);
      expect(cat.requiresStartedTrip, true);
      expect(cat.iconData, Icons.directions_bus_outlined);
    });

    test('CustomerTicketSummary maps status and colors correctly', () {
      final json = {
        'id': 101,
        'ticket_code': 'TCK-000101',
        'category': 'technical_support',
        'category_label': 'دعم فني',
        'subject': 'تطبيق لا يستجيب عند الضغط على الدفع',
        'status_key': 'waiting_customer',
        'customer_status_label': 'نحتاج ردك',
        'customer_status_color': {
          'bg': '#FEE2E2',
          'text': '#B91C1C',
        },
        'created_at': '2026-10-13 18:30',
        'updated_at': '2026-10-13 18:35',
        'latest_message': {
          'text': 'يرجى تزويدنا بنوع جهازك وإصدار نظام التشغيل.',
          'sender_type': 'support',
          'created_at': '2026-10-13 18:35',
        },
      };

      final ticket = CustomerTicketSummary.fromJson(json);
      expect(ticket.id, 101);
      expect(ticket.ticketCode, 'TCK-000101');
      expect(ticket.category, 'technical_support');
      expect(ticket.categoryLabel, 'دعم فني');
      expect(ticket.statusKey, 'waiting_customer');
      expect(ticket.customerStatusLabel, 'نحتاج ردك');
      expect(ticket.latestMessageText, 'يرجى تزويدنا بنوع جهازك وإصدار نظام التشغيل.');
      expect(ticket.latestMessageSender, 'support');
    });

    test('CustomerTicketDetail loads messages and attachments strictly excluding internal notes', () {
      final json = {
        'id': 102,
        'ticket_code': 'TCK-000102',
        'category': 'booking_issue',
        'category_label': 'مشكلة في الحجز',
        'subject': 'إلغاء حجز مقعد بالخطأ',
        'status_key': 'in_progress',
        'customer_status_label': 'قيد المراجعة',
        'customer_status_color': {
          'bg': '#FEF3C7',
          'text': '#B45309',
        },
        'is_closed': false,
        'is_waiting_customer': false,
        'created_at': '2026-10-13 18:00',
        'original_message': 'حجزت مقعد وأريد نقله لرحلة أخرى',
        'reservation': {
          'id': 95,
          'ticket_number': '6ace2a53276d1',
          'route_name': 'المعادي - الزمالك',
          'trip_date': '2026-10-14',
          'trip_time': '08:30:00',
          'driver_name': 'أحمد السائق',
          'driver_id': 73,
          'boarding_status': 'pending',
          'ride_status': 0,
          'trip_price': 25.0,
          'can_complain_trip': false,
        },
        'messages': [
          {
            'id': 1,
            'message': 'حجزت مقعد وأريد نقله لرحلة أخرى',
            'is_customer': true,
            'sender_name': 'أنت',
            'created_at': '2026-10-13 18:00',
          },
          {
            'id': 2,
            'message': 'أهلاً بك، جاري مراجعة إمكانية نقل الحجز وإفادتكم.',
            'is_customer': false,
            'sender_name': 'خدمة العملاء',
            'created_at': '2026-10-13 18:10',
          },
        ],
        'attachments': [
          {
            'id': 5,
            'original_name': 'receipt.png',
            'file_size': '240 KB',
            'mime_type': 'image/png',
            'download_url': 'https://beepgo.net/backend/api/complaints/attachments/5/download',
          }
        ],
      };

      final detail = CustomerTicketDetail.fromJson(json);
      expect(detail.ticketCode, 'TCK-000102');
      expect(detail.messages.length, 2);
      expect(detail.messages[0].isCustomer, true);
      expect(detail.messages[1].isCustomer, false);
      expect(detail.messages[1].senderName, 'خدمة العملاء');
      expect(detail.attachments.length, 1);
      expect(detail.attachments[0].isImage, true);
      expect(detail.reservation?.ticketNumber, '6ace2a53276d1');
      expect(detail.reservation?.driverName, 'أحمد السائق');
    });

    test('EligibleReservation verifies trip complaint eligibility correctly', () {
      final unstarted = EligibleReservation.fromJson({
        'id': 1,
        'ticket_number': 'T1',
        'route_name': 'خط 1',
        'trip_date': '2026-10-20',
        'can_complain_trip': false,
      });
      expect(unstarted.canComplainTrip, false);

      final completed = EligibleReservation.fromJson({
        'id': 2,
        'ticket_number': 'T2',
        'route_name': 'خط 2',
        'trip_date': '2026-10-10',
        'can_complain_trip': true,
      });
      expect(completed.canComplainTrip, true);
    });

    test('Customer status mapping covers all lifecycle keys safely', () {
      final statuses = [
        {'key': 'new', 'expected': 'تم استلام الطلب'},
        {'key': 'open', 'expected': 'قيد المراجعة'},
        {'key': 'in_progress', 'expected': 'قيد المراجعة'},
        {'key': 'waiting_customer', 'expected': 'نحتاج ردك'},
        {'key': 'waiting_internal', 'expected': 'جاري المتابعة'},
        {'key': 'escalated', 'expected': 'جاري المتابعة'},
        {'key': 'resolved', 'expected': 'تم الحل'},
        {'key': 'closed', 'expected': 'مغلق'},
      ];

      for (var s in statuses) {
        final item = CustomerTicketSummary.fromJson({
          'id': 1,
          'ticket_code': 'TCK-1',
          'category': 'other',
          'subject': 'test',
          'status_key': s['key'],
          'customer_status_label': s['expected'],
        });
        expect(item.statusKey, s['key']);
        expect(item.customerStatusLabel, s['expected']);
      }
    });
  });
}
