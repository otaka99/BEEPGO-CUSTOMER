import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

class MockAllApis extends Fake implements AllApis {
  Completer<Reservation>? pendingCompleter;
  int callCount = 0;

  @override
  Future<Reservation> getReservationDetails(String token, int? id) {
    callCount++;
    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }
    return Future.value(Reservation(id: id ?? 0));
  }
}

class MockAuth extends Fake implements Auth {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAllApis mockApis;
  late ThisApplicationViewModel viewModel;

  setUp(() {
    serviceLocator.reset();
    mockApis = MockAllApis();
    serviceLocator.registerSingleton<AllApis>(mockApis);
    serviceLocator.registerSingleton<Auth>(MockAuth());

    viewModel = ThisApplicationViewModel();
    viewModel.apiToken = 'test-token-123';
  });

  tearDown(() {
    serviceLocator.reset();
  });

  group('FP-2 D6: Quiet Refresh Concurrency & Disposal Tests', () {
    test('1. Normal flow: updates reservationDetails when trackedReservationId matches', () async {
      viewModel.trackedReservationId = 42;
      await viewModel.refreshReservationDetailsQuietly(42);

      expect(viewModel.reservationDetails, isNotNull);
      expect(viewModel.reservationDetails?.id, equals(42));
      expect(mockApis.callCount, equals(1));
    });

    test('2. Screen disposal: ignores in-flight response when trackedReservationId becomes null', () async {
      final completer = Completer<Reservation>();
      mockApis.pendingCompleter = completer;

      viewModel.trackedReservationId = 42;
      final future = viewModel.refreshReservationDetailsQuietly(42);

      // Simulate screen disposal: trackedReservationId cleared before HTTP response returns
      viewModel.trackedReservationId = null;

      // Now complete the network request
      completer.complete(Reservation(id: 42));
      await future;

      // reservationDetails must remain null
      expect(viewModel.reservationDetails, isNull);
    });

    test('3. Navigation switch: ignores response if user switched to another reservation', () async {
      final completer = Completer<Reservation>();
      mockApis.pendingCompleter = completer;

      viewModel.trackedReservationId = 42;
      final future = viewModel.refreshReservationDetailsQuietly(42);

      // User navigated to reservation 99
      viewModel.trackedReservationId = 99;

      completer.complete(Reservation(id: 42));
      await future;

      expect(viewModel.reservationDetails, isNull);
    });

    test('4. In-flight overlapping calls: second call returns immediately while first is in-flight', () async {
      final completer = Completer<Reservation>();
      mockApis.pendingCompleter = completer;

      viewModel.trackedReservationId = 42;
      final future1 = viewModel.refreshReservationDetailsQuietly(42);
      final future2 = viewModel.refreshReservationDetailsQuietly(42); // Should be dropped (in-flight)

      expect(mockApis.callCount, equals(1));

      completer.complete(Reservation(id: 42));
      await Future.wait([future1, future2]);

      expect(viewModel.reservationDetails?.id, equals(42));
    });

    test('5. Non-matching reservation ID: drops response if response id does not match requested id', () async {
      final completer = Completer<Reservation>();
      mockApis.pendingCompleter = completer;

      viewModel.trackedReservationId = 42;
      final future = viewModel.refreshReservationDetailsQuietly(42);

      // Return mismatched reservation id 999
      completer.complete(Reservation(id: 999));
      await future;

      expect(viewModel.reservationDetails, isNull);
    });

    test('6. Drops in-flight details for the previous token', () async {
      final completer = Completer<Reservation>();
      mockApis.pendingCompleter = completer;
      viewModel.trackedReservationId = -1000042;
      final response = viewModel.refreshReservationDetailsQuietly(-1000042);
      viewModel.apiToken = 'replacement-token';
      completer.complete(Reservation(id: -1000042, trackingAllowed: true));
      await response;

      expect(viewModel.reservationDetails, isNull);
    });

    test('7. Clears previously displayed details when a booking is denied', () async {
      final completer = Completer<Reservation>();
      mockApis.pendingCompleter = completer;
      viewModel.trackedReservationId = -1000042;
      viewModel.reservationDetails = Reservation(id: -1000042, trackingAllowed: true);
      final response = viewModel.refreshReservationDetailsQuietly(-1000042);
      completer.completeError(Exception('Reservation not found'));
      await response;

      expect(viewModel.reservationDetails, isNull);
      expect(viewModel.reservationDetailsLoadingState.loadError, isNotNull);
    });
  });
}
