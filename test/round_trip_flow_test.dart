import 'package:beepgo_customer/connection/all_apis.dart';
import 'dart:async';
import 'dart:convert';

import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/screens/booking_confirmation_screen.dart';
import 'package:beepgo_customer/gui/screens/round_trip_checkout_screen.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_departures.dart';
import 'package:beepgo_customer/gui/widgets/route_day_time_selector.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response reply(Object data, {int status = 200}) => http.Response(
  jsonEncode(
    status == 200 ? {'success': true, 'data': data} : {'message': data},
  ),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object> availability({int returnId = 9}) => {
  'return_stops': {
    'pickup_stop_id': 72,
    'dropoff_stop_id': 81,
    'pickup_stop_name': 'محطة العودة الشرقية',
    'dropoff_stop_name': 'محطة العودة الغربية',
  },
  'eligible_return_trips': [
    {
      'planned_trip_id': returnId,
      'planned_date': '2099-03-10',
      'departure_time': '20:30:00',
      'expected_arrival_at': '2099-03-10 21:30:00',
      'available_seats': 3,
      'total_fare': 999.50,
    },
  ],
};

Widget app(Widget body) => ScreenUtilInit(
  designSize: const Size(800, 600),
  builder: (_, _) => MaterialApp(home: body),
);

class _Apis extends Fake implements AllApis {}
class _Auth extends Fake implements Auth {}

Widget checkout(MockClient client, {bool subscription = false}) => app(
  RoundTripCheckoutScreen(
    api: RoundTripApi('fake-token', client: client),
    outboundId: 3,
    returnId: 9,
    pickupId: 19,
    dropoffId: 24,
    pickupName: 'محطة الذهاب الأولى',
    dropoffName: 'محطة الذهاب الثانية',
    plannedDate: '2099-03-10',
    seats: 1,
    subscription: subscription,
  ),
);

void main() {
  testWidgets(
    'Arabic trip mode defaults to one way and switches independently',
    (tester) async {
      bool? mode;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: RoundTripModeSelector(
                roundTrip: false,
                onChanged: (value) => mode = value,
              ),
            ),
          ),
        ),
      );
      final selector = tester.widget<SegmentedButton<bool>>(
        find.byType(SegmentedButton<bool>),
      );
      expect(selector.selected, {false});
      expect(find.text('ذهاب فقط'), findsOneWidget);
      await tester.tap(find.text('ذهاب وعودة'));
      expect(mode, isTrue);
    },
  );

  testWidgets('a return removed by stop selection blocks quotation', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      checkout(
        MockClient((request) async {
          calls++;
          expect(request.method, 'GET');
          return reply(availability(returnId: 67));
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ميعاد العودة المختار مش متاح'), findsOneWidget);
    expect(find.text('أكد الحجز'), findsNothing);
    expect(calls, 1);
  });
  testWidgets(
    'one way keeps its normal departure card and never shows its fare',
    (tester) async {
      TripOccurrenceItem? selection;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: RouteDayTimeSelector(
              occurrences: const [
                TripOccurrenceItem(
                  plannedTripId: 3,
                  plannedDate: '2099-03-10',
                  departureTime: '08:30:00',
                  price: 999.50,
                ),
              ],
              selectedDay: '2099-03-10',
              selectedOccurrence: null,
              onDayChanged: (_) {},
              onOccurrenceSelected: (item) => selection = item,
            ),
          ),
        ),
      );
      expect(find.text('Available Departure Times'), findsOneWidget);
      expect(find.textContaining('999'), findsNothing);
      await tester.tap(find.text('Available'));
      expect(selection?.plannedTripId, 3);
    },
  );

  testWidgets(
    'return selection refreshes for a different outbound and renders no fare',
    (tester) async {
      final outboundRequests = <String?>[];
      final client = MockClient((request) async {
        final outbound =
            request.url.queryParameters['outbound_planned_trip_id'];
        outboundRequests.add(outbound);
        expect(
          request.url.queryParameters,
          isNot(contains('outbound_start_stop_id')),
        );
        return reply(availability(returnId: outbound == '3' ? 9 : 21));
      });
      TripOccurrenceItem? selection;
      Widget page(int id) => app(
        Scaffold(
          body: RoundTripDepartures(
            key: ValueKey(id),
            api: RoundTripApi('fake-token', client: client),
            outboundId: id,
            onSelected: (item) => selection = item,
          ),
        ),
      );
      await tester.pumpWidget(page(3));
      await tester.pumpAndSettle();
      expect(find.text('Return trips'), findsOneWidget);
      expect(find.textContaining('999'), findsNothing);
      await tester.tap(find.text('3 seats'));
      expect(selection?.plannedTripId, 9);
      await tester.pumpWidget(page(4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 seats'));
      expect(selection?.plannedTripId, 21);
      expect(outboundRequests, ['3', '4']);
    },
  );

  testWidgets(
    'incompatible stops block quotation and display backend validation',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        checkout(
          MockClient((request) async {
            calls++;
            expect(request.url.path, endsWith('eligible-return-trips'));
            expect(request.url.queryParameters['outbound_start_stop_id'], '19');
            expect(request.url.queryParameters['outbound_end_stop_id'], '24');
            return reply('لا توجد محطات عودة متوافقة', status: 422);
          }),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('لا توجد محطات عودة متوافقة'), findsOneWidget);
      expect(find.text('أكد الحجز'), findsNothing);
      expect(calls, 1);
    },
  );

  testWidgets(
    'backend maps reversed stops and quote is authoritative; a retry reuses the key',
    (tester) async {
      // the confirmation screen reads the app view model (no token, so it stays offline)
      serviceLocator.registerSingleton<AllApis>(_Apis());
      serviceLocator.registerSingleton<Auth>(_Auth());
      final model = ThisApplicationViewModel();
      serviceLocator.registerSingleton<ThisApplicationViewModel>(model);
      addTearDown(() async { await serviceLocator.reset(); model.dispose(); });
      final payments = <Map<String, dynamic>>[];
      final firstPayment = Completer<http.Response>();
      await tester.pumpWidget(
        checkout(
          MockClient((request) async {
            expect(request.headers['authorization'], 'Bearer fake-token');
            expect(
              request.url.queryParameters,
              isNot(contains('return_start_stop_id')),
            );
            if (request.method == 'GET') return reply(availability());
            final json = jsonDecode(request.body) as Map<String, dynamic>;
            if (request.url.path.endsWith('/quote')) {
              expect(json, {
                'outbound_planned_trip_id': 3,
                'return_planned_trip_id': 9,
                'outbound_start_stop_id': 19,
                'outbound_end_stop_id': 24,
                'seats_count': 1,
              });
              return reply({
                'quote_token': 'RTQ-123',
                'return': {'start_stop_id': 72, 'end_stop_id': 81},
                'pricing': {
                  'outbound_total_fare': 20,
                  'return_total_fare': 25,
                  'total_fare': 45,
                  'currency': 'EGP',
                },
              });
            }
            payments.add(json);
            if (payments.length == 1) return firstPayment.future;
            return reply({'booking_reference': 'RTB-123'});
          }),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('محطة العودة الشرقية'), findsOneWidget);
      expect(find.textContaining('محطة العودة الغربية'), findsOneWidget);
      expect(find.text('45.00 ج.م'), findsWidgets); // price card + checkout bar
      expect(find.textContaining('999'), findsNothing);
      // T&C children rule: the under-16 accompaniment box must be ticked first
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.ensureVisible(find.text('تأكيد الحجز'));
      await tester.tap(find.text('تأكيد الحجز'));
      await tester.tap(find.text('تأكيد الحجز'));
      await tester.pump();
      expect(payments, hasLength(1));
      firstPayment.complete(reply('تعذر الاتصال', status: 503));
      await tester.pumpAndSettle();
      expect(find.text('تعذر الاتصال'), findsOneWidget);
      await tester.ensureVisible(find.text('تأكيد الحجز'));
      await tester.tap(find.text('تأكيد الحجز'));
      await tester.pumpAndSettle();
      expect(payments, hasLength(2));
      expect(payments.first, payments.last);
      // success opens the same confirmation screen as the one-way checkout
      expect(find.byType(BookingConfirmationScreen), findsOneWidget);
    },
  );

  testWidgets(
    'subscription quotes render the configured weekly and monthly allowances',
    (tester) async {
      await tester.pumpWidget(
        checkout(
          MockClient((request) async {
            if (request.method == 'GET') return reply(availability());
            final body = jsonDecode(request.body) as Map;
            expect(body['pass_type'], 'round_trip');
            expect(body, isNot(contains('return_pickup_stop_id')));
            final weekly = body['period_type'] == 'weekly';
            return reply({
              'allowances': {
                'outbound_rides_limit': weekly ? 4 : 19,
                'return_rides_limit': weekly ? 6 : 23,
              },
              'pricing': {
                'subtotal_price': 260,
                'discount_percent': 10,
                'discount_amount': 26,
                'total_price': 234,
              },
            });
          }),
          subscription: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4 رحلة ذهاب + 6 رحلة عودة'), findsOneWidget);
      expect(find.text('19 رحلة ذهاب + 23 رحلة عودة'), findsOneWidget);
      expect(find.text('234.00 ج.م'), findsWidgets);
    },
  );

  test(
    'an older subscription payload still parses with the original ride count',
    () {
      final pass = SubscriptionPass.fromJson({'id': 456, 'rides_remaining': 4});
      expect(pass.isRoundTrip, isFalse);
      expect(pass.remainingRides, 4);
      expect(pass.returnRidesRemaining, isNull);
    },
  );
}
