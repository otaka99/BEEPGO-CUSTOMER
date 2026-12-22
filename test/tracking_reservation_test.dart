import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/gui/screens/track_bus_screen.dart';
import 'package:beepgo_customer/gui/widgets/live_tracking_card.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/model/route_details.dart';
import 'package:beepgo_customer/model/trip.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _UnusedApis extends Fake implements AllApis {}

class _UnusedAuth extends Fake implements Auth {}

class _TrackingModel extends ThisApplicationViewModel {
  final requestedIds = <int?>[];
  final joinedChannels = <String?>[];
  final leftChannels = <String?>[];
  final polledIds = <int>[];

  @override
  void getReservationDetailsEndpoint(int? reservationId, BuildContext context) {
    requestedIds.add(reservationId);
    reservationDetailsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
  }

  void complete({Reservation? reservation, String? error}) {
    reservationDetails = reservation;
    reservationDetailsLoadingState
      ..loadError = error == null ? null : 1
      ..error = error;
    reservationDetailsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
  }

  @override
  void listenToEcho(String? channelId, String eventName) {
    expect(eventName, 'TripPositionUpdated');
    joinedChannels.add(channelId);
  }

  @override
  void leaveChannel(String? channelId) => leftChannels.add(channelId);

  @override
  Future<void> refreshReservationDetailsQuietly(int id) async {
    polledIds.add(id);
  }
}

class _TrackingScreen extends TrackBusScreen {
  const _TrackingScreen({super.reservationId, super.channelId});

  @override
  TrackBusScreenState createState() => _TrackingScreenState();
}

class _TrackingScreenState extends TrackBusScreenState {
  @override
  Future<void> getIcons() async {}
}

Reservation _reservation(int id) => Reservation(
  id: id,
  isSubscription: id < 0,
  trackingAllowed: true,
  rideStatus: 0,
  trip: Trip(id: 7, channel: 'trip-7', startedAt: '2026-11-24 09:00:00'),
  routeDetails: RouteDetails(stops: [], routeDirections: []),
);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final desktop = TargetPlatformVariant({TargetPlatform.windows});
  const locationChannel = MethodChannel('flutter.baseflow.com/geolocator');
  late _TrackingModel viewModel;

  setUp(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      locationChannel,
      (call) async => call.method == 'isLocationServiceEnabled' ? true : 2,
    );
    serviceLocator.registerSingleton<AllApis>(_UnusedApis());
    serviceLocator.registerSingleton<Auth>(_UnusedAuth());
    viewModel = _TrackingModel()..apiToken = 'tracking-test-token';
    serviceLocator.registerSingleton<ThisApplicationViewModel>(viewModel);
  });

  tearDown(() async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      locationChannel,
      null,
    );
    await serviceLocator.reset();
    viewModel.dispose();
  });

  Future<void> open(WidgetTester tester, int? id) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        // Flutter tests use Ahem, whose wide glyphs don't fit the scaled card.
        fontSizeResolver: (size, _) => size.toDouble(),
        builder: (_, child) => MaterialApp(home: child),
        child: ChangeNotifierProvider<ThisApplicationViewModel>.value(
          value: viewModel,
          child: _TrackingScreen(reservationId: id, channelId: 'entry-channel'),
        ),
      ),
    );
    await tester.pump();
  }

  for (final id in [42, -1000007]) {
    testWidgets('tracks authorized reservation $id and cleans up', (
      tester,
    ) async {
      await open(tester, id);
      expect(viewModel.requestedIds, [id]);

      viewModel.complete(reservation: _reservation(id));
      await tester.pump();

      final card = tester.widget<LiveTrackingCard>(
        find.byType(LiveTrackingCard),
      );
      expect(card.reservation.id, id);
      expect(viewModel.joinedChannels, ['trip-tracking.7.$id']);

      await tester.pump(const Duration(seconds: 9));
      expect(viewModel.polledIds, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(viewModel.polledIds, [id]);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 10));
      expect(viewModel.trackedReservationId, isNull);
      expect(viewModel.leftChannels, ['trip-tracking.7.$id']);
      expect(viewModel.polledIds, [id]);
    }, variant: desktop);
  }

  for (final id in <int?>[null, 0]) {
    testWidgets('rejects missing or zero reservation ID ($id)', (tester) async {
      await open(tester, id);

      expect(find.text('No Active Booking'), findsOneWidget);
      expect(viewModel.requestedIds, isEmpty);
      expect(viewModel.joinedChannels, isEmpty);
    }, variant: desktop);
  }

  for (final id in [123, -123]) {
    testWidgets('rejects reservation $id when the API returns not found', (
      tester,
    ) async {
      await open(tester, id);
      expect(viewModel.requestedIds, [id]);

      viewModel.complete(error: 'Reservation not found');
      await tester.pump();

      expect(find.text('No Active Booking'), findsOneWidget);
      expect(viewModel.joinedChannels, isEmpty);
      expect(viewModel.polledIds, isEmpty);
    }, variant: desktop);
  }

  testWidgets('separate bookings: tracking a second one and going back keeps both live', (tester) async {
    await open(tester, 42);
    viewModel.complete(reservation: _reservation(42));
    await tester.pump();

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<ThisApplicationViewModel>.value(
        value: viewModel,
        child: const _TrackingScreen(reservationId: 43),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(viewModel.trackedReservationId, 43);
    viewModel.complete(reservation: _reservation(43));
    await tester.pump();
    expect(viewModel.joinedChannels.last, 'trip-tracking.7.43');

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(viewModel.trackedReservationId, 42);
    expect(viewModel.requestedIds, [42, 43, 42]);
    viewModel.complete(reservation: _reservation(42));
    await tester.pump();
    expect(viewModel.joinedChannels.last, 'trip-tracking.7.42');
    expect(tester.widget<LiveTrackingCard>(find.byType(LiveTrackingCard)).reservation.id, 42);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(viewModel.trackedReservationId, isNull);
  }, variant: desktop);

  test('home shows every running booking, otherwise only the next trip', () {
    Reservation booking(int id, {String? startedAt, int rideStatus = 0, int inHours = 1}) {
      final start = DateTime.now().add(Duration(hours: inHours)).toString();
      return Reservation(
        id: id,
        rideStatus: rideStatus,
        plannedStartTime: start.substring(11, 19),
        trip: Trip(id: 7, plannedDate: start.substring(0, 10), startedAt: startedAt),
      );
    }

    viewModel.activeReservations = [booking(2, inHours: 2), booking(1)];
    expect(viewModel.getHomeReservations().map((r) => r.id), [1]);

    viewModel.activeReservations = [
      booking(1, startedAt: '2026-12-22 09:00:00'),
      booking(2, startedAt: '2026-12-22 09:00:00', rideStatus: 1, inHours: 2),
      booking(3, startedAt: '2026-12-22 09:00:00', rideStatus: 3),
      booking(4, inHours: 3),
    ];
    expect(viewModel.getHomeReservations().map((r) => r.id), [1, 2]);
    expect(viewModel.getNearestUpcomingReservation()?.id, 1);
  });

  testWidgets('rejects a response for a different reservation', (tester) async {
    await open(tester, -1000007);
    viewModel.complete(reservation: _reservation(42));
    await tester.pump();

    expect(find.text('No Active Booking'), findsOneWidget);
    expect(viewModel.joinedChannels, isEmpty);
  }, variant: desktop);

  testWidgets('uses the verified trip even when the old channel is absent', (
    tester,
  ) async {
    await open(tester, 42);
    expect(viewModel.joinedChannels, isEmpty);

    final reservation = _reservation(42);
    reservation.trip!.channel = null;
    viewModel.complete(reservation: reservation);
    await tester.pump();

    expect(find.byType(LiveTrackingCard), findsOneWidget);
    expect(viewModel.joinedChannels, ['trip-tracking.7.42']);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(viewModel.leftChannels, ['trip-tracking.7.42']);
  }, variant: desktop);

  testWidgets('rejects a negative ID without subscription details', (
    tester,
  ) async {
    const id = -1000007;
    await open(tester, id);
    final reservation = _reservation(id)..isSubscription = false;
    viewModel.complete(reservation: reservation);
    await tester.pump();

    expect(find.text('No Active Booking'), findsOneWidget);
    expect(viewModel.joinedChannels, isEmpty);
  }, variant: desktop);

  testWidgets('closes the old channel and fetches details on token rotation', (
    tester,
  ) async {
    await open(tester, 42);
    viewModel.complete(reservation: _reservation(42));
    await tester.pump();

    viewModel.apiToken = 'new-tracking-test-token';
    viewModel.complete(reservation: _reservation(42));
    await tester.pump();

    expect(viewModel.leftChannels, ['trip-tracking.7.42']);
    expect(viewModel.requestedIds, [42, 42]);
    expect(find.byType(LiveTrackingCard), findsNothing);

    viewModel.complete(reservation: _reservation(42));
    await tester.pump();
    expect(find.byType(LiveTrackingCard), findsOneWidget);
  }, variant: desktop);
}
