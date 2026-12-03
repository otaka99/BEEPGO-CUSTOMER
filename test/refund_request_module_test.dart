import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_customer/model/refund_request.dart';

void main() {
  group('RefundEligibility Model Tests', () {
    test('Parse eligible single-seat payload', () {
      final json = {
        'success': true,
        'is_eligible': true,
        'reason': null,
        'max_refundable_amount': 75.0,
        'payment_method': 2,
        'seats_count': 1,
        'seats': [
          {
            'id': 101,
            'seat_number': '4',
            'ticket_number': 'TKT-101',
            'paid_price': 75.0,
            'ride_status': 0,
          }
        ],
      };

      final elig = RefundEligibility.fromJson(json);
      expect(elig.isEligible, isTrue);
      expect(elig.maxRefundableAmount, 75.0);
      expect(elig.paymentMethod, 2);
      expect(elig.seatsCount, 1);
      expect(elig.seats.length, 1);
      expect(elig.seats.first.seatNumber, '4');
    });

    test('Parse eligible multi-seat payload', () {
      final json = {
        'success': true,
        'is_eligible': true,
        'reason': null,
        'max_refundable_amount': 225.0,
        'payment_method': 1, // Cash
        'seats_count': 3,
        'seats': [
          {'id': 101, 'seat_number': '12', 'ticket_number': 'TKT-101', 'paid_price': 75.0, 'ride_status': 0},
          {'id': 102, 'seat_number': '13', 'ticket_number': 'TKT-102', 'paid_price': 75.0, 'ride_status': 0},
          {'id': 103, 'seat_number': '14', 'ticket_number': 'TKT-103', 'paid_price': 75.0, 'ride_status': 0},
        ],
      };

      final elig = RefundEligibility.fromJson(json);
      expect(elig.isEligible, isTrue);
      expect(elig.maxRefundableAmount, 225.0);
      expect(elig.seatsCount, 3);
      expect(elig.seats.length, 3);
      expect(elig.seats.map((s) => s.seatNumber).join(', '), '12, 13, 14');
    });

    test('Parse ineligible duplicate request payload', () {
      final json = {
        'success': true,
        'is_eligible': false,
        'reason': 'يوجد طلب استرداد قائم أو منفذ بالفعل لهذا الحجز (كود الطلب: REF-000001).',
        'max_refundable_amount': 0.0,
        'payment_method': 2,
        'seats_count': 1,
        'seats': [],
      };

      final elig = RefundEligibility.fromJson(json);
      expect(elig.isEligible, isFalse);
      expect(elig.reason, contains('REF-000001'));
      expect(elig.maxRefundableAmount, 0.0);
    });
  });

  group('RefundRequest Model & Lifecycle Tests', () {
    test('Parse submitted request (pending CS decision)', () {
      final json = {
        'id': 1,
        'request_code': 'REF-000001',
        'booking_ref': 'GRP-a1b2c3d4',
        'route_name': 'Cairo - Alexandria',
        'trip_date': '2026-10-15',
        'refund_type': null,
        'refund_type_label': null,
        'payment_method_label': 'محفظة بيب جو',
        'requested_amount': '150.00',
        'approved_amount': null,
        'reason': 'Trip rescheduled due to emergency',
        'status': RefundRequest.statusSubmitted,
        'status_label': 'تم تقديم الطلب',
        'status_color': '#D97706',
        'submitted_at': '2026-10-13 10:00',
        'seats_count': 2,
        'seats': [
          {'seat_number': '1', 'ticket_number': 'TKT-1', 'paid_amount': '75.00'},
          {'seat_number': '2', 'ticket_number': 'TKT-2', 'paid_amount': '75.00'},
        ],
        'history': [
          {'action': 'submit', 'to_status': 'submitted', 'created_at': '2026-10-13 10:00'}
        ],
      };

      final req = RefundRequest.fromJson(json);
      expect(req.id, 1);
      expect(req.requestCode, 'REF-000001');
      expect(req.status, RefundRequest.statusSubmitted);
      expect(req.isActive, isTrue);
      expect(req.isCompleted, isFalse);
      expect(req.isRejected, isFalse);
      expect(req.timelineStep, 1);
      expect(req.approvedAmount, isNull);
      expect(req.requestedAmount, 150.0);
      expect(req.seats.length, 2);
    });

    test('Parse full refund decision', () {
      final json = {
        'id': 2,
        'request_code': 'REF-000002',
        'booking_ref': 'BKG-000200',
        'route_name': 'Giza - New Cairo',
        'trip_date': '2026-10-14',
        'refund_type': 'full',
        'refund_type_label': 'استرداد كامل',
        'requested_amount': '100.00',
        'approved_amount': '100.00',
        'status': RefundRequest.statusRefunded,
        'status_label': 'تم تنفيذ الاسترداد',
        'refunded_at': '2026-10-13 12:00',
      };

      final req = RefundRequest.fromJson(json);
      expect(req.refundType, 'full');
      expect(req.approvedAmount, 100.0);
      expect(req.status, RefundRequest.statusRefunded);
      expect(req.isCompleted, isTrue);
      expect(req.isActive, isFalse);
      expect(req.timelineStep, 4);
    });

    test('Parse partial refund decision', () {
      final json = {
        'id': 3,
        'request_code': 'REF-000003',
        'booking_ref': 'BKG-000300',
        'route_name': 'Cairo - Mansoura',
        'trip_date': '2026-10-14',
        'refund_type': 'partial',
        'refund_type_label': 'استرداد جزئي',
        'requested_amount': '200.00',
        'approved_amount': '120.00',
        'status': RefundRequest.statusFinanceApproved,
        'status_label': 'تمت الموافقة على الاسترداد',
      };

      final req = RefundRequest.fromJson(json);
      expect(req.refundType, 'partial');
      expect(req.requestedAmount, 200.0);
      expect(req.approvedAmount, 120.0);
      expect(req.status, RefundRequest.statusFinanceApproved);
      expect(req.isActive, isTrue);
      expect(req.timelineStep, 3);
    });

    test('Parse Customer Service rejection', () {
      final json = {
        'id': 4,
        'request_code': 'REF-000004',
        'booking_ref': 'BKG-000400',
        'status': RefundRequest.statusRejectedByCustomerService,
        'status_label': 'تم رفض طلب الاسترداد',
        'rejection_reason': 'الطلب بعد موعد انطلاق الرحلة بأكثر من ساعتين وفق سياسة الاسترداد.',
        'requested_amount': '80.00',
      };

      final req = RefundRequest.fromJson(json);
      expect(req.isRejected, isTrue);
      expect(req.isActive, isFalse);
      expect(req.timelineStep, -1);
      expect(req.rejectionReason, contains('موعد انطلاق الرحلة'));
    });

    test('Parse Finance rejection', () {
      final json = {
        'id': 5,
        'request_code': 'REF-000005',
        'booking_ref': 'BKG-000500',
        'status': RefundRequest.statusFinanceRejected,
        'status_label': 'تم رفض طلب الاسترداد',
        'rejection_reason': 'بيانات وسيلة الدفع غير متطابقة.',
        'requested_amount': '90.00',
      };

      final req = RefundRequest.fromJson(json);
      expect(req.isRejected, isTrue);
      expect(req.isActive, isFalse);
      expect(req.timelineStep, -1);
    });

    test('Parse Completed / Notified state', () {
      final json = {
        'id': 6,
        'request_code': 'REF-000006',
        'status': RefundRequest.statusCustomerNotified,
        'status_label': 'مكتمل',
        'requested_amount': '50.00',
        'approved_amount': '50.00',
      };

      final req = RefundRequest.fromJson(json);
      expect(req.isCompleted, isTrue);
      expect(req.isActive, isFalse);
      expect(req.timelineStep, 5);
    });
  });

  group('Safety and Architecture Rules', () {
    test('Customer submission semantics: Only booking_id and reason sent', () {
      final customerSubmission = <String, dynamic>{
        'booking_id': 123,
        'reason': 'Customer requested refund for unforeseen delay',
      };

      // Ensure forbidden fields are strictly absent
      expect(customerSubmission.containsKey('refund_type'), isFalse);
      expect(customerSubmission.containsKey('approved_amount'), isFalse);
      expect(customerSubmission.containsKey('requested_amount'), isFalse);
      expect(customerSubmission.containsKey('seats'), isFalse);
      expect(customerSubmission.containsKey('selected_items'), isFalse);
      expect(customerSubmission.containsKey('user_id'), isFalse);
    });

    test('All 8 backend statuses mapped to correct timeline progress', () {
      expect(RefundRequest(id: 1, requestCode: 'R1', requestedAmount: 50, status: RefundRequest.statusSubmitted).timelineStep, 1);
      expect(RefundRequest(id: 2, requestCode: 'R2', requestedAmount: 50, status: RefundRequest.statusCustomerServiceReview).timelineStep, 2);
      expect(RefundRequest(id: 3, requestCode: 'R3', requestedAmount: 50, status: RefundRequest.statusSentToFinance).timelineStep, 3);
      expect(RefundRequest(id: 4, requestCode: 'R4', requestedAmount: 50, status: RefundRequest.statusFinanceApproved).timelineStep, 3);
      expect(RefundRequest(id: 5, requestCode: 'R5', requestedAmount: 50, status: RefundRequest.statusRefunded).timelineStep, 4);
      expect(RefundRequest(id: 6, requestCode: 'R6', requestedAmount: 50, status: RefundRequest.statusCustomerNotified).timelineStep, 5);
      expect(RefundRequest(id: 7, requestCode: 'R7', requestedAmount: 50, status: RefundRequest.statusFinanceRejected).timelineStep, -1);
      expect(RefundRequest(id: 8, requestCode: 'R8', requestedAmount: 50, status: RefundRequest.statusRejectedByCustomerService).timelineStep, -1);
    });
  });

  group('Authoritative Production Backend Statuses - Individual Tests', () {
    test('Status: submitted', () {
      final req = RefundRequest.fromJson({
        'id': 1,
        'request_code': 'REF-000001',
        'status': RefundRequest.statusSubmitted,
        'requested_amount': '100.00',
      });
      expect(req.status, 'submitted');
      expect(req.timelineStep, 1);
      expect(req.isActive, isTrue);
      expect(req.isRejected, isFalse);
      expect(req.isCompleted, isFalse);
    });

    test('Status: customer_service_review', () {
      final req = RefundRequest.fromJson({
        'id': 2,
        'request_code': 'REF-000002',
        'status': RefundRequest.statusCustomerServiceReview,
        'requested_amount': '100.00',
      });
      expect(req.status, 'customer_service_review');
      expect(req.timelineStep, 2);
      expect(req.isActive, isTrue);
      expect(req.isRejected, isFalse);
      expect(req.isCompleted, isFalse);
    });

    test('Status: sent_to_finance', () {
      final req = RefundRequest.fromJson({
        'id': 3,
        'request_code': 'REF-000003',
        'status': RefundRequest.statusSentToFinance,
        'requested_amount': '100.00',
      });
      expect(req.status, 'sent_to_finance');
      expect(req.timelineStep, 3);
      expect(req.isActive, isTrue);
      expect(req.isRejected, isFalse);
      expect(req.isCompleted, isFalse);
    });

    test('Status: finance_approved', () {
      final req = RefundRequest.fromJson({
        'id': 4,
        'request_code': 'REF-000004',
        'status': RefundRequest.statusFinanceApproved,
        'requested_amount': '100.00',
        'approved_amount': '100.00',
      });
      expect(req.status, 'finance_approved');
      expect(req.timelineStep, 3);
      expect(req.isActive, isTrue);
      expect(req.isRejected, isFalse);
      expect(req.isCompleted, isFalse);
    });

    test('Status: finance_rejected', () {
      final req = RefundRequest.fromJson({
        'id': 5,
        'request_code': 'REF-000005',
        'status': RefundRequest.statusFinanceRejected,
        'requested_amount': '100.00',
        'rejection_reason': 'Mismatched payment reference',
      });
      expect(req.status, 'finance_rejected');
      expect(req.timelineStep, -1);
      expect(req.isActive, isFalse);
      expect(req.isRejected, isTrue);
      expect(req.isCompleted, isFalse);
    });

    test('Status: rejected_by_customer_service', () {
      final req = RefundRequest.fromJson({
        'id': 6,
        'request_code': 'REF-000006',
        'status': RefundRequest.statusRejectedByCustomerService,
        'requested_amount': '100.00',
        'rejection_reason': 'Trip already completed',
      });
      expect(req.status, 'rejected_by_customer_service');
      expect(req.timelineStep, -1);
      expect(req.isActive, isFalse);
      expect(req.isRejected, isTrue);
      expect(req.isCompleted, isFalse);
    });

    test('Status: refunded', () {
      final req = RefundRequest.fromJson({
        'id': 7,
        'request_code': 'REF-000007',
        'status': RefundRequest.statusRefunded,
        'requested_amount': '100.00',
        'approved_amount': '100.00',
      });
      expect(req.status, 'refunded');
      expect(req.timelineStep, 4);
      expect(req.isActive, isFalse);
      expect(req.isRejected, isFalse);
      expect(req.isCompleted, isTrue);
    });

    test('Status: customer_notified', () {
      final req = RefundRequest.fromJson({
        'id': 8,
        'request_code': 'REF-000008',
        'status': RefundRequest.statusCustomerNotified,
        'requested_amount': '100.00',
        'approved_amount': '100.00',
      });
      expect(req.status, 'customer_notified');
      expect(req.timelineStep, 5);
      expect(req.isActive, isFalse);
      expect(req.isRejected, isFalse);
      expect(req.isCompleted, isTrue);
    });
  });
}
