import 'dart:convert';

import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/response/trip_search_v2_response.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_pass_screen.dart';
import 'package:beepgo_customer/gui/screens/shuttle_date_time_selection_screen.dart';
import 'package:beepgo_customer/gui/screens/shuttle_stop_selection_screen.dart';
import 'package:beepgo_customer/gui/screens/subscription_start_occurrence_screen.dart';
import 'package:beepgo_customer/gui/widgets/discovery_route_preview_card.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_departures.dart';
import 'package:beepgo_customer/gui/widgets/subscription_allowance_breakdown.dart';
import 'package:beepgo_customer/gui/widgets/subscription_payment_summary_card.dart';
import 'package:beepgo_customer/gui/widgets/subscription_ride_card.dart';
import 'package:beepgo_customer/gui/widgets/ticket_widget.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

http.Response _jsonReply(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void _configurePhoneViewport(WidgetTester tester, [Size size = const Size(430, 1200)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget _rtlTestApp(Widget home, {ThisApplicationViewModel? vm}) {
  final child = ScreenUtilInit(
    designSize: const Size(393, 852),
    minTextAdapt: true,
    builder: (_, _) => MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    ),
  );
  if (vm != null) {
    return ChangeNotifierProvider<ThisApplicationViewModel>.value(
      value: vm,
      child: child,
    );
  }
  return child;
}

class _FakeApis extends Fake implements AllApis {}

class _FakeAuth extends Fake implements Auth {}

// The departure picker only offers the next 7 days, so fixtures use tomorrow
final String _soon = () {
  final d = DateTime.now().add(const Duration(days: 1));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}();

void main() {
  setUpAll(() {
    if (!serviceLocator.isRegistered<AllApis>()) {
      serviceLocator.registerLazySingleton<AllApis>(_FakeApis.new);
    }
    if (!serviceLocator.isRegistered<Auth>()) {
      serviceLocator.registerLazySingleton<Auth>(_FakeAuth.new);
    }
    if (!serviceLocator.isRegistered<ThisApplicationViewModel>()) {
      serviceLocator.registerLazySingleton<ThisApplicationViewModel>(
        ThisApplicationViewModel.new,
      );
    }
  });

  group('MOBILE-01 & MOBILE-02 — Redesigned Departure Screens & Return Discovery', () {
    testWidgets(
      'Ordinary Shuttle departure screen matches BeepGo design, calls discover-return-departures, filters directions independently, and shows zero prices',
      (tester) async {
        _configurePhoneViewport(tester);

        final requestedPaths = <String>[];
        final client = MockClient((req) async {
          requestedPaths.add(req.url.path);
          if (req.url.path.contains('get-route-trips')) {
            return _jsonReply({
              'planned_trips': [
                [
                  {
                    'id': 101,
                    'trip': {
                      'id': 50,
                      'trip_type': 'round_trip',
                      'return_route_id': 8,
                      'round_trip_group_id': 77,
                    },
                  },
                ],
              ],
            });
          }
          if (req.url.path.endsWith('round-trips/discover-return-departures')) {
            expect(
              req.url.queryParameters['outbound_planned_trip_id'],
              isNotNull,
            );
            expect(
              req.url.queryParameters.containsKey('outbound_start_stop_id'),
              isFalse,
            );
            return _jsonReply({
              'success': true,
              'data': {
                'availability_stage': 'provisional',
                'is_provisional': true,
                'round_trip_group_id': 77,
                'return_route': {
                  'id': 8,
                  'name': 'المعادي - حلوان',
                  'start_stop_name': 'المعادي',
                  'end_stop_name': 'حلوان',
                },
                'eligible_return_trips': [
                  {
                    'planned_trip_id': 201,
                    'trip_id': 51,
                    'route_id': 8,
                    'round_trip_group_id': 77,
                    'planned_date': _soon,
                    'departure_time': '17:30:00',
                    'arrival_time': '18:10:00',
                    'duration_minutes': 40,
                    'origin_stop_name': 'المعادي',
                    'destination_stop_name': 'حلوان',
                    'preliminary_available_seats': 5,
                    'available_seats': 5,
                  },
                  {
                    'planned_trip_id': 202,
                    'trip_id': 51,
                    'route_id': 8,
                    'round_trip_group_id': 77,
                    'planned_date': _soon,
                    'departure_time': '13:30:00',
                    'arrival_time': '14:10:00',
                    'duration_minutes': 40,
                    'origin_stop_name': 'المعادي',
                    'destination_stop_name': 'حلوان',
                    'preliminary_available_seats': 3,
                    'available_seats': 3,
                  },
                ],
              },
            });
          }
          return _jsonReply({'message': 'unexpected'}, status: 404);
        });

        final tripData = {
          'route_id': 7,
          'trip_id': 50,
          'route_name': 'حلوان - المعادي',
          'is_round_trip': true,
          'stops': [
            {'id': 1, 'name': 'حلوان'},
            {'id': 2, 'name': 'المعادي'},
          ],
          'occurrences': [
            {
              'planned_trip_id': 101,
              'trip_id': 50,
              'route_id': 7,
              'planned_date': _soon,
              'start_time': '08:30:00',
              'last_stop_time': '09:10:00',
              'available_seats': 6,
              'has_bus': true,
              'price': 999.0,
              'is_round_trip': true,
            },
            {
              'planned_trip_id': 102,
              'trip_id': 50,
              'route_id': 7,
              'planned_date': _soon,
              'start_time': '14:00:00',
              'last_stop_time': '14:40:00',
              'available_seats': 2,
              'has_bus': true,
              'price': 888.0,
              'is_round_trip': true,
            },
          ],
        };

        await tester.pumpWidget(
          _rtlTestApp(
            ShuttleDateTimeSelectionScreen(
              tripData: tripData,
              roundTripApiOverride: RoundTripApi('tok', client: client),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('الخطوة 2 من 4'), findsOneWidget);
        expect(find.text('ذهاب وعودة'), findsOneWidget);
        expect(find.text('ذهاب فقط'), findsOneWidget);
        expect(find.text('حلوان ← المعادي'), findsOneWidget);
        expect(find.text('رحلات الذهاب'), findsOneWidget);
        expect(find.text('متابعة الحجز'), findsOneWidget);

        // Strictly NO prices anywhere on departure selection screen
        expect(find.textContaining('999'), findsNothing);
        expect(find.textContaining('888'), findsNothing);
        expect(find.textContaining('ج.م'), findsNothing);

        // Switch to Round Trip -> Return section immediately renders prompt state
        await tester.tap(find.text('ذهاب وعودة'));
        await tester.pumpAndSettle();
        expect(find.text('اختر مواعيد الذهاب والعودة'), findsOneWidget);
        expect(find.text('رحلات العودة'), findsOneWidget);
        expect(
          find.text('اختر موعد رحلة الذهاب أولاً لعرض مواعيد العودة المتاحة'),
          findsOneWidget,
        );

        // Select Outbound 08:30 -> triggers discover-return-departures
        await tester.ensureVisible(find.text('8:30 ص'));
        await tester.tap(find.text('8:30 ص'));
        await tester.pumpAndSettle();

        expect(
          requestedPaths.any(
            (p) => p.endsWith('round-trips/discover-return-departures'),
          ),
          isTrue,
        );
        expect(
          requestedPaths.any((p) => p.endsWith('eligible-return-trips')),
          isFalse,
        );

        // Both return options (13:30 midday & 17:30 evening) are visible
        expect(find.text('1:30 م'), findsOneWidget);
        expect(find.text('5:30 م'), findsOneWidget);

        // Filter Return section to Morning (`الصباح`) WITHOUT affecting Outbound (`08:30` morning).
        // Evening starts at 12:00, so both returns (13:30, 17:30) are evening and drop out.
        final morningChips = find.text('الصباح');
        expect(morningChips, findsNWidgets(2));
        await tester.ensureVisible(morningChips.last);
        await tester.tap(morningChips.last);
        await tester.pumpAndSettle();

        expect(find.text('8:30 ص'), findsOneWidget); // Outbound unaffected!
        expect(find.text('1:30 م'), findsNothing); // Filtered out of Return!
        expect(find.text('5:30 م'), findsNothing);

        // Evening (`المساء`) brings both returns back
        final eveningChips = find.text('المساء');
        expect(eveningChips, findsNWidgets(2));
        await tester.ensureVisible(eveningChips.last);
        await tester.tap(eveningChips.last);
        await tester.pumpAndSettle();
        expect(find.text('8:30 ص'), findsOneWidget);
        expect(find.text('1:30 م'), findsOneWidget);
        expect(find.text('5:30 م'), findsOneWidget);

        // Select Return 17:30 -> summary updates to `رحلتان محددتان` with zero prices
        await tester.ensureVisible(find.text('5:30 م'));
        await tester.tap(find.text('5:30 م'));
        await tester.pumpAndSettle();
        expect(find.text('رحلتان محددتان'), findsOneWidget);
        expect(find.textContaining('ج.م'), findsNothing);
      },
    );

    testWidgets(
      'Subscription departure screen applies identical BeepGo Round Trip design without prices',
      (tester) async {
        _configurePhoneViewport(tester);
        // start dates are offered for the coming week only
        final soonDay = DateTime.now().add(const Duration(days: 2));
        final soon = DateFormat('yyyy-MM-dd').format(soonDay);

        final client = MockClient((req) async {
          return _jsonReply({
            'success': true,
            'data': {
              'availability_stage': 'provisional',
              'is_provisional': true,
              'eligible_return_trips': [
                {
                  'planned_trip_id': 301,
                  'planned_date': soon,
                  'departure_time': '17:00:00',
                  'arrival_time': '17:45:00',
                  'duration_minutes': 45,
                  'origin_stop_name': 'القرية الذكية',
                  'destination_stop_name': 'مدينة نصر',
                  'preliminary_available_seats': 4,
                  'available_seats': 4,
                },
              ],
            },
          });
        });

        final route = SubscriptionRoute(
          id: '10',
          routeId: '10',
          from: 'مدينة نصر',
          to: 'القرية الذكية',
          supportsRoundTrip: true,
          stops: const [
            SubscriptionStop(
              id: '1',
              name: 'مدينة نصر',
              timeOffset: '07:00',
              description: '',
            ),
            SubscriptionStop(
              id: '2',
              name: 'القرية الذكية',
              timeOffset: '07:45',
              description: '',
            ),
          ],
          schedules: const ['07:00'],
          plans: const [
            SubscriptionPlan(
              id: 'weekly',
              name: 'اشتراك أسبوعي',
              nameAr: 'اشتراك أسبوعي',
              periodType: 'weekly',
              price: 500,
              description: '',
              durationDays: 7,
              ridesLimit: 10,
            ),
          ],
          occurrences: [
            SubscriptionOccurrence(
              plannedTripId: 401,
              plannedDate: soon,
              startTime: '07:00:00',
              lastStopTime: '07:45:00',
              availableSeats: 5,
              supportsRoundTrip: true,
              stopTimings: [],
            ),
          ],
          totalSeats: 14,
          remainingSeatsPerSchedule: const {'07:00': 5},
          statusTag: 'active',
        );

        final subState = SubscriptionSelectionState(
          selectedRoute: route,
          selectedTime: '07:00',
          selectedPlan: route.plans.first,
          startDate: DateTime(soonDay.year, soonDay.month, soonDay.day),
        );

        await tester.pumpWidget(
          _rtlTestApp(
            SubscriptionStartOccurrenceScreen(
              state: subState,
              roundTripApiOverride: RoundTripApi('tok', client: client),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('الخطوة 2 من 4'), findsOneWidget);
        // the plan is chosen in a later step, so it is not shown here
        expect(find.text('اشتراك أسبوعي'), findsNothing);
        expect(find.textContaining('500'), findsNothing);
        expect(find.textContaining('ج.م'), findsNothing);

        await tester.tap(find.text('ذهاب وعودة'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('7:00 ص'));
        await tester.tap(find.text('7:00 ص'));
        await tester.pumpAndSettle();
        expect(find.text('5:00 م'), findsOneWidget);
        await tester.ensureVisible(find.text('5:00 م'));
        await tester.tap(find.text('5:00 م'));
        await tester.pumpAndSettle();
        expect(find.text('رحلتان محددتان'), findsOneWidget);
      },
    );

    testWidgets(
      'Return discovery surfaces API errors explicitly and retries cleanly',
      (tester) async {
        _configurePhoneViewport(tester);

        var attempts = 0;
        final client = MockClient((req) async {
          attempts++;
          if (attempts == 1) {
            return _jsonReply(
              {'message': 'فشل مؤقت في خادم العودة'},
              status: 503,
            );
          }
          return _jsonReply({
            'success': true,
            'data': {
              'eligible_return_trips': [
                {
                  'planned_trip_id': 901,
                  'planned_date': '2099-09-05',
                  'departure_time': '18:00:00',
                  'available_seats': 4,
                },
              ],
            },
          });
        });

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: SingleChildScrollView(
                child: RoundTripDepartures(
                  api: RoundTripApi('tok', client: client),
                  outboundId: 55,
                  onSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('فشل مؤقت في خادم العودة'), findsOneWidget);
        expect(find.text('حاول مرة أخرى'), findsOneWidget);

        await tester.tap(find.text('حاول مرة أخرى'));
        await tester.pumpAndSettle();
        expect(find.text('6:00 م'), findsOneWidget);
        expect(attempts, 2);
      },
    );
  });

  group('MOBILE-03 — External ذهاب وعودة Labels & One-Way Protection', () {
    testWidgets(
      'Discovery cards show ذهاب وعودة only on eligible routes',
      (tester) async {
        _configurePhoneViewport(tester);

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  DiscoveryRoutePreviewCard(
                    routeTitle: 'خط الذهاب والعودة',
                    previewDates: const ['2099-09-05'],
                    supportsRoundTrip: true,
                    onTap: () {},
                  ),
                  DiscoveryRoutePreviewCard(
                    routeTitle: 'خط ذهاب فقط',
                    previewDates: const ['2099-09-05'],
                    supportsRoundTrip: false,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_roundTripBadges(), findsOneWidget);
        expect(find.text('ذهاب وعودة'), findsOneWidget);
        expect(find.text('ذهاب فقط'), findsOneWidget);
      },
    );

    testWidgets(
      'Purchased One-Way subscription NEVER displays ذهاب وعودة while purchased Round-Trip subscription DOES',
      (tester) async {
        _configurePhoneViewport(tester);

        final oneWayPass = SubscriptionPass.fromJson({
          'id': 1,
          'pass_code': 'PASS-OW-1',
          'pass_type': 'one_way',
          'status': 'active',
          'rides_limit': 10,
          'rides_used': 0,
          'rides_remaining': 10,
          'starts_at': '2099-09-01',
          'ends_at': '2099-09-08',
          'pickup_stop': {'id': 1, 'name': 'حلوان'},
          'dropoff_stop': {'id': 2, 'name': 'المعادي'},
        });
        final roundTripPass = SubscriptionPass.fromJson({
          'id': 2,
          'pass_code': 'PASS-RT-2',
          'pass_type': 'round_trip',
          'status': 'active',
          'rides_limit': 10,
          'rides_used': 0,
          'rides_remaining': 10,
          'outbound_rides_limit': 5,
          'outbound_rides_used': 0,
          'outbound_rides_remaining': 5,
          'return_rides_limit': 5,
          'return_rides_used': 0,
          'return_rides_remaining': 5,
          'starts_at': '2099-09-01',
          'ends_at': '2099-09-08',
          'pickup_stop': {'id': 1, 'name': 'حلوان'},
          'dropoff_stop': {'id': 2, 'name': 'المعادي'},
        });

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SubscriptionRideCard(pass: oneWayPass),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_roundTripBadges(), findsNothing);

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SubscriptionRideCard(pass: roundTripPass),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_roundTripBadges(), findsOneWidget);
        expect(find.text('ذهاب وعودة'), findsOneWidget);
      },
    );

    testWidgets(
      'Confirmed Round Trip reservation shows ذهاب وعودة badge while One-Way reservation does not',
      (tester) async {
        _configurePhoneViewport(tester);

        final vm = ThisApplicationViewModel();
        final oneWayRes = Reservation.fromJson({
          'id': 10,
          'ticket_number': '1001',
          'ride_status': 0,
          'planned_start_time': '08:00:00',
          'first_stop': {'id': 1, 'name': 'حلوان'},
          'destination_address': 'المعادي',
          'planned_trip': {'id': 50, 'planned_date': '2099-09-05'},
        });
        final roundTripRes = Reservation.fromJson({
          'id': 11,
          'ticket_number': '1002',
          'ride_status': 0,
          'round_trip_booking_id': 77,
          'trip_leg': 'outbound',
          'planned_start_time': '08:00:00',
          'first_stop': {'id': 1, 'name': 'حلوان'},
          'destination_address': 'المعادي',
          'planned_trip': {'id': 50, 'planned_date': '2099-09-05'},
        });

        expect(oneWayRes.isRoundTrip, isFalse);
        expect(roundTripRes.isRoundTrip, isTrue);

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TicketContentWidget(
                      isDialog: false,
                      index: 0,
                      reservation: oneWayRes,
                    ),
                    const SizedBox(height: 12),
                    TicketContentWidget(
                      isDialog: false,
                      index: 1,
                      reservation: roundTripRes,
                    ),
                  ],
                ),
              ),
            ),
            vm: vm,
          ),
        );
        await tester.pumpAndSettle();

        expect(_roundTripBadges(), findsOneWidget);
        expect(find.text('الذهاب'), findsOneWidget);
      },
    );

    test('TripSearchV2Item parses Round Trip eligibility accurately', () {
      final rtItem = TripSearchV2Item.fromJson({
        'planned_trip_id': 12,
        'trip_id': 4,
        'route_id': 2,
        'is_round_trip': true,
        'trip_type': 'round_trip',
        'return_route_id': 3,
      });
      final owItem = TripSearchV2Item.fromJson({
        'planned_trip_id': 13,
        'trip_id': 5,
        'route_id': 2,
        'is_round_trip': false,
        'trip_type': 'one_way',
      });
      expect(rtItem.isRoundTrip, isTrue);
      expect(owItem.isRoundTrip, isFalse);
    });
  });

  group('MOBILE-04 — Reverse Station Resolution & Partial-Reverse Protection', () {
    testWidgets(
      'ShuttleStopSelectionScreen previews backend-resolved reversed return stops and blocks incompatible stop pairs',
      (tester) async {
        _configurePhoneViewport(tester);

        var returnCompatible = true;
        final client = MockClient((req) async {
          expect(req.url.path, endsWith('round-trips/eligible-return-trips'));
          if (!returnCompatible) {
            return _jsonReply(
              {'message': 'لا يوجد زوج محطات عودة متوافق لهذا المقطع'},
              status: 422,
            );
          }
          return _jsonReply({
            'success': true,
            'data': {
              'return_stops': {
                'pickup_stop_id': 91,
                'dropoff_stop_id': 92,
                'pickup_stop_name': 'المعادي - ركوب العودة',
                'dropoff_stop_name': 'حلوان - نزول العودة',
              },
              'eligible_return_trips': [
                {
                  'planned_trip_id': 201,
                  'planned_date': '2099-09-05',
                  'departure_time': '17:30:00',
                  'available_seats': 4,
                },
              ],
            },
          });
        });

        await tester.pumpWidget(
          _rtlTestApp(
            ShuttleStopSelectionScreen(
              tripData: const {
                'route_id': 7,
                'route_name': 'حلوان - المعادي',
                'stops': [
                  {'id': 11, 'name': 'حلوان المحطة', 'order': 1},
                  {'id': 12, 'name': 'المعادي الميدان', 'order': 2},
                  {'id': 13, 'name': 'فرع غير مشمول بالعودة', 'order': 3},
                ],
              },
              selectedOccurrence: const TripOccurrenceItem(
                plannedTripId: 101,
                plannedDate: '2099-09-05',
                departureTime: '08:30:00',
              ),
              returnOccurrence: const TripOccurrenceItem(
                plannedTripId: 201,
                plannedDate: '2099-09-05',
                departureTime: '17:30:00',
              ),
              roundTripApiOverride: RoundTripApi('tok', client: client),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select outbound pickup via bottom sheet ListTile
        await tester.tap(find.text('اختر محطة').first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'حلوان المحطة'));
        await tester.pumpAndSettle();

        // Select compatible outbound dropoff via bottom sheet ListTile
        await tester.tap(find.text('اختر محطة').first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'المعادي الميدان'));
        await tester.pumpAndSettle();

        expect(
          find.text('محطات رحلة العودة المتوافقة تلقائياً'),
          findsOneWidget,
        );
        expect(
          find.text('الركوب في العودة: المعادي - ركوب العودة'),
          findsOneWidget,
        );
        expect(
          find.text('النزول في العودة: حلوان - نزول العودة'),
          findsOneWidget,
        );

        // Now select incompatible partial-reverse stop -> blocks continuation
        returnCompatible = false;
        await tester.tap(find.text('المعادي الميدان').first);
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(ListTile, 'فرع غير مشمول بالعودة'),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('لا يوجد زوج محطات عودة متوافق لهذا المقطع'),
          findsOneWidget,
        );
        final continueBtn = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'التالي'),
        );
        expect(continueBtn.onPressed, isNull);
      },
    );
  });

  group('MOBILE-06, MOBILE-07, MOBILE-08 — Subscription Allowances & Directional Progress', () {
    testWidgets(
      'One-Way weekly pass displays 10/10 unconsumed with 1 reserved & 9 available, then 9/10 after completion',
      (tester) async {
        _configurePhoneViewport(tester);

        final bookedPass = SubscriptionPass.fromJson({
          'id': 20,
          'pass_type': 'one_way',
          'status': 'active',
          'rides_limit': 10,
          'rides_consumed': 0,
          'rides_reserved': 1,
          'unconsumed_rides_remaining': 10,
          'available_rides_for_booking': 9,
          'rides_remaining': 9,
        });

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(body: SubscriptionAllowanceSummaryPanel(pass: bookedPass)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('10/10'), findsOneWidget);
        expect(find.text('محجوز قادم'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('مكتمل'), findsOneWidget);
        expect(find.text('0'), findsOneWidget);
        expect(find.text('متاح للحجز'), findsOneWidget);
        expect(find.text('9'), findsOneWidget);

        final completedPass = SubscriptionPass.fromJson({
          'id': 20,
          'pass_type': 'one_way',
          'status': 'active',
          'rides_limit': 10,
          'rides_consumed': 1,
          'rides_reserved': 0,
          'unconsumed_rides_remaining': 9,
          'available_rides_for_booking': 9,
          'rides_remaining': 9,
        });

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: SubscriptionAllowanceSummaryPanel(pass: completedPass),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('9/10'), findsOneWidget);
      },
    );

    testWidgets(
      'Round-Trip weekly pass displays independent 5/5 + 5/5 then 4/5 + 5/5 directional progress',
      (tester) async {
        _configurePhoneViewport(tester);

        final rtAfterOutboundDone = SubscriptionPass.fromJson({
          'id': 30,
          'pass_type': 'round_trip',
          'status': 'active',
          'rides_limit': 10,
          'outbound_rides_limit': 5,
          'outbound_rides_consumed': 1,
          'outbound_rides_reserved': 0,
          'outbound_unconsumed_remaining': 4,
          'outbound_available_for_booking': 4,
          'return_rides_limit': 5,
          'return_rides_consumed': 0,
          'return_rides_reserved': 1,
          'return_unconsumed_remaining': 5,
          'return_available_for_booking': 4,
        });

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(
              body: SubscriptionAllowanceSummaryPanel(
                pass: rtAfterOutboundDone,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('9/10'), findsOneWidget);
        expect(find.text('رصيد الذهاب'), findsOneWidget);
        expect(find.text('4/5'), findsOneWidget);
        expect(find.text('رصيد العودة'), findsOneWidget);
        expect(find.text('5/5'), findsOneWidget);
        expect(
          find.text('مكتمل: 1 • محجوز: 0 • متاح للحجز: 4'),
          findsOneWidget,
        );
        expect(
          find.text('مكتمل: 0 • محجوز: 1 • متاح للحجز: 4'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Legacy backend payload without reserved/consumed split does NOT fake 10/10 and never overstates bookable rides',
      (tester) async {
        _configurePhoneViewport(tester);

        final legacyPass = SubscriptionPass.fromJson({
          'id': 40,
          'pass_type': 'one_way',
          'status': 'active',
          'rides_limit': 10,
          'rides_used': 1,
          'rides_remaining': 9,
          'upcoming_trips': [
            {'planned_trip_id': 501},
          ],
        });

        expect(legacyPass.hasAuthoritativeConsumptionBreakdown, isFalse);
        expect(legacyPass.unconsumedRidesRemaining, isNull);
        expect(legacyPass.effectiveAvailableForBooking, 9);

        await tester.pumpWidget(
          _rtlTestApp(
            Scaffold(body: SubscriptionAllowanceSummaryPanel(pass: legacyPass)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('10/10'), findsNothing);
        expect(find.text('متاح لحجوزات جديدة'), findsOneWidget);
        expect(find.text('9'), findsOneWidget);
      },
    );
  });

  group('Route Making Primary Route Title Restoration (One-Way & Round-Trip)', () {
    test(
      'SubscriptionRoute & SubscriptionPass resolve configured Route Making names over station-constructed strings',
      () {
        final detailRoute = SubscriptionRoute.fromJson({
          'id': 501,
          'route_id': 77,
          'from': 'محطة حلوان',
          'to': 'محطة المعادي',
          'route_name': 'محطة حلوان → محطة المعادي',
          'route': {'id': 77, 'name': 'خط المعادي السريع'},
        });
        expect(detailRoute.primaryRouteTitle(), 'خط المعادي السريع');

        AllApis.cacheRoutesCatalog(const [
          {'id': 77, 'name': 'خط المعادي السريع'},
          {'id': 78, 'name': 'خط العودة المعادي'},
        ]);

        final listRoute = AllApis.enrichRouteFromCatalog(
          SubscriptionRoute.fromJson({
            'id': 502,
            'route_id': 77,
            'return_route_id': 78,
            'is_round_trip': true,
            'trip_type': 'round_trip',
            'from': 'محطة حلوان',
            'to': 'محطة المعادي',
            'route_name': 'محطة حلوان → محطة المعادي',
          }),
        );
        expect(listRoute.primaryRouteTitle(), 'خط المعادي السريع');
        expect(listRoute.returnRouteName, 'خط العودة المعادي');

        final enrichedPass = AllApis.enrichPassFromCatalog(
          SubscriptionPass.fromJson({
            'id': 601,
            'pass_type': 'round_trip',
            'status': 'active',
            'route_id': 77,
            'return_route_id': 78,
            'route': {'id': 77, 'name': 'محطة حلوان → محطة المعادي'},
            'return_route': {'id': 78, 'name': 'محطة المعادي → محطة حلوان'},
            'pickup_stop': {'id': 1, 'name': 'محطة حلوان'},
            'dropoff_stop': {'id': 2, 'name': 'محطة المعادي'},
          }),
        );
        expect(enrichedPass.primaryRouteTitle(), 'خط المعادي السريع');
        expect(enrichedPass.returnRouteName, 'خط العودة المعادي');
      },
    );

    testWidgets(
      'Subscription listing cards and details display Route Making route name as primary title for One-Way & Round-Trip while preserving stops, badges, pricing, and balances',
      (tester) async {
        _configurePhoneViewport(tester);
        final vm = ThisApplicationViewModel();

        final rtRoute = SubscriptionRoute(
          id: '77',
          routeId: '77',
          routeName: 'خط المعادي السريع',
          returnRouteId: '78',
          returnRouteName: 'خط العودة المعادي',
          from: 'محطة حلوان',
          to: 'محطة المعادي',
          supportsRoundTrip: true,
          stops: const [
            SubscriptionStop(
              id: '1',
              name: 'محطة حلوان',
              timeOffset: '07:30',
              description: '',
            ),
            SubscriptionStop(
              id: '2',
              name: 'محطة المعادي',
              timeOffset: '08:15',
              description: '',
            ),
          ],
          schedules: const ['07:30'],
          plans: const [
            SubscriptionPlan(
              id: 'weekly',
              name: 'اشتراك أسبوعي',
              nameAr: 'اشتراك أسبوعي',
              periodType: 'weekly',
              price: 450,
              discountPercent: 10,
              description: '',
              durationDays: 7,
              ridesLimit: 10,
            ),
          ],
          totalSeats: 14,
          remainingSeatsPerSchedule: const {'07:30': 8},
          statusTag: 'active',
        );

        final selState = SubscriptionSelectionState(
          selectedRoute: rtRoute,
          selectedTime: '07:30',
          selectedPlan: rtRoute.plans.first,
          startDate: DateTime(2099, 9, 5),
          startStopId: '1',
          endStopId: '2',
        );

        final oneWayPass = SubscriptionPass.fromJson({
          'id': 701,
          'pass_code': 'BG-OW-701',
          'pass_type': 'one_way',
          'status': 'active',
          'payment_status': 'paid',
          'period_type': 'weekly',
          'route_id': 77,
          'route': {'id': 77, 'name': 'خط التجمع الرئيسي'},
          'pickup_stop': {'id': 11, 'name': 'محطة أول عباس'},
          'dropoff_stop': {'id': 12, 'name': 'محطة الجامعة الأمريكية'},
          'selected_time': '08:00:00',
          'starts_at': '2099-09-01',
          'ends_at': '2099-09-08',
          'rides_limit': 10,
          'rides_consumed': 1,
          'rides_reserved': 1,
          'unconsumed_rides_remaining': 9,
          'available_rides_for_booking': 8,
          'rides_remaining': 8,
          'total_price': 400,
          'discount_percent': 10,
        });

        final roundTripPass = SubscriptionPass.fromJson({
          'id': 702,
          'pass_code': 'BG-RT-702',
          'pass_type': 'round_trip',
          'status': 'active',
          'payment_status': 'paid',
          'period_type': 'weekly',
          'route_id': 77,
          'return_route_id': 78,
          'route': {'id': 77, 'name': 'خط المعادي السريع'},
          'return_route': {'id': 78, 'name': 'خط العودة المعادي'},
          'pickup_stop': {'id': 1, 'name': 'محطة حلوان'},
          'dropoff_stop': {'id': 2, 'name': 'محطة المعادي'},
          'return_pickup_stop': {'id': 2, 'name': 'محطة المعادي'},
          'return_dropoff_stop': {'id': 1, 'name': 'محطة حلوان'},
          'selected_time': '07:30:00',
          'starts_at': '2099-09-01',
          'ends_at': '2099-09-08',
          'rides_limit': 10,
          'outbound_rides_limit': 5,
          'outbound_rides_consumed': 1,
          'outbound_rides_reserved': 0,
          'outbound_unconsumed_remaining': 4,
          'outbound_available_for_booking': 4,
          'return_rides_limit': 5,
          'return_rides_consumed': 0,
          'return_rides_reserved': 1,
          'return_unconsumed_remaining': 5,
          'return_available_for_booking': 4,
          'total_price': 850,
          'discount_percent': 15,
        });

        // 1. Listing cards: One-Way & Round-Trip SubscriptionRideCard + Payment Summary
        await tester.pumpWidget(
          _rtlTestApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(430, 1200),
                textScaler: TextScaler.linear(0.65),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      SubscriptionPaymentSummaryCard(subscriptionState: selState),
                      const SizedBox(height: 12),
                      SubscriptionRideCard(pass: oneWayPass),
                      const SizedBox(height: 12),
                      SubscriptionRideCard(pass: roundTripPass),
                    ],
                  ),
                ),
              ),
            ),
            vm: vm,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('خط المعادي السريع'), findsNWidgets(2));
        expect(find.text('خط التجمع الرئيسي'), findsOneWidget);
        expect(find.text('مسار العودة: خط العودة المعادي'), findsOneWidget);
        expect(find.text('محطة أول عباس → محطة الجامعة الأمريكية'), findsNothing);
        expect(find.text('محطة حلوان → محطة المعادي'), findsNothing);
        // Pickup & dropoff details, Round Trip badges, pricing, and balances preserved
        expect(find.text('محطة أول عباس'), findsOneWidget);
        expect(find.text('محطة الجامعة الأمريكية'), findsOneWidget);
        expect(_roundTripBadges(), findsNWidgets(2));

        // 2. Pass details screen (Round Trip): Hero card & Route section show Route Making name
        await tester.pumpWidget(
          _rtlTestApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(430, 1200),
                textScaler: TextScaler.linear(0.6),
              ),
              child: RegularSubscriptionPassScreen(pass: roundTripPass),
            ),
            vm: vm,
          ),
        );
        await tester.pumpAndSettle();

        // the redesigned pass screen shows the route name once, in the hero card
        expect(find.text('خط المعادي السريع'), findsOneWidget);
        // the return leg is shown by its stops, under the route name
        expect(find.text('العودة: محطة المعادي ← محطة حلوان'), findsOneWidget);
        expect(find.text('محطة حلوان ← محطة المعادي'), findsNothing);
        expect(_roundTripBadges(), findsOneWidget);
        expect(find.text('4/5'), findsOneWidget);
        expect(find.text('5/5'), findsOneWidget);
      },
    );
  });
}

/// Round-trip badges only (one-way items carry the same widget in its one-way variant).
Finder _roundTripBadges() =>
    find.byWidgetPredicate((w) => w is RoundTripBadge && !w.oneWay);
