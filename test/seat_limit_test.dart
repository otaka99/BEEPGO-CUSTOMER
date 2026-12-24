import 'dart:convert';

import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/screens/shuttle_date_time_selection_screen.dart';
import 'package:beepgo_customer/gui/screens/shuttle_stop_selection_screen.dart';
import 'package:beepgo_customer/model/seat_allowance.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:overlay_support/overlay_support.dart';

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

final String _tomorrow = DateFormat(
  'yyyy-MM-dd',
).format(DateTime.now().add(const Duration(days: 1)));

Widget _app(Widget home) => ScreenUtilInit(
  designSize: const Size(393, 852),
  minTextAdapt: true,
  builder: (_, _) => OverlaySupport.global(
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    ),
  ),
);

/// Two departures tomorrow; [allowance] is what the server answers for the first one.
Future<void> _openDates(
  WidgetTester tester, {
  Map<String, dynamic>? allowance,
}) async {
  tester.view.physicalSize = const Size(430, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final client = MockClient((req) async {
    if (req.url.path.endsWith('planned-trips/101/seat-allowance') &&
        allowance != null) {
      return _json({'success': true, 'data': allowance});
    }
    return _json({'message': 'unexpected'}, status: 404);
  });
  await tester.pumpWidget(
    _app(
      ShuttleDateTimeSelectionScreen(
        tripData: {
          'route_id': 7,
          'trip_id': 50,
          'route_name': 'حلوان - المعادي',
          'stops': [
            {'id': 1, 'name': 'حلوان'},
            {'id': 2, 'name': 'المعادي'},
          ],
          'occurrences': [
            {
              'planned_trip_id': 101,
              'trip_id': 50,
              'route_id': 7,
              'planned_date': _tomorrow,
              'start_time': '08:30:00',
              'last_stop_time': '09:10:00',
              'available_seats': 9,
              'has_bus': true,
            },
          ],
        },
        roundTripApiOverride: RoundTripApi('tok', client: client),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _addSeats(WidgetTester tester, int taps) async {
  for (var i = 0; i < taps; i++) {
    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();
  }
}

Future<void> _chooseDeparture(WidgetTester tester) async {
  await tester.tap(find.textContaining('8:30').first);
  await tester.pumpAndSettle();
}

bool _canContinue(WidgetTester tester) =>
    tester
        .widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'متابعة الحجز'),
        )
        .onPressed !=
    null;

void main() {
  testWidgets('no booking yet: the passengers counter stops at 3', (
    tester,
  ) async {
    await _openDates(tester);
    expect(find.text('الحد الأقصى لكل رحلة: 3'), findsOneWidget);
    await _addSeats(tester, 5);
    expect(find.text('3 ركاب'), findsOneWidget);

    // the server did not answer: the default limit stays and booking goes on
    await _chooseDeparture(tester);
    expect(find.text('3 ركاب'), findsOneWidget);
    expect(_canContinue(tester), isTrue);
  });

  testWidgets('two seats already booked: only one more can be chosen', (
    tester,
  ) async {
    await _openDates(
      tester,
      allowance: {
        'max_seats': 3,
        'booked_seats': 2,
        'remaining_seats': 1,
        'start_stop_id': 1,
        'end_stop_id': 2,
      },
    );
    await _addSeats(tester, 2);
    await _chooseDeparture(tester);
    expect(find.text('المتبقي لك على هذه الرحلة: 1'), findsOneWidget);
    expect(find.text('1 راكب'), findsOneWidget);
    await _addSeats(tester, 1);
    expect(find.text('1 راكب'), findsOneWidget);
    expect(_canContinue(tester), isTrue);
  });

  testWidgets('three seats already booked: the trip cannot be booked again', (
    tester,
  ) async {
    await _openDates(
      tester,
      allowance: {
        'max_seats': 3,
        'booked_seats': 3,
        'remaining_seats': 0,
        'start_stop_id': 1,
        'end_stop_id': 2,
      },
    );
    await _chooseDeparture(tester);
    expect(find.text('وصلت للحد الأقصى على هذه الرحلة'), findsOneWidget);
    expect(_canContinue(tester), isFalse);
  });

  Future<void> openStops(WidgetTester tester, SeatAllowance? allowance) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        ShuttleStopSelectionScreen(
          tripData: const {
            'route_id': 7,
            'route_name': 'حلوان - المعادي',
            'stops': [
              {'id': 11, 'name': 'محطة أولى', 'order': 1},
              {'id': 12, 'name': 'محطة ثانية', 'order': 2},
              {'id': 13, 'name': 'محطة ثالثة', 'order': 3},
              {'id': 14, 'name': 'محطة رابعة', 'order': 4},
            ],
          },
          selectedOccurrence: const TripOccurrenceItem(
            plannedTripId: 101,
            plannedDate: '2099-09-05',
            departureTime: '08:30:00',
          ),
          seatAllowance: allowance,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool nextEnabled(WidgetTester tester) =>
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'التالي'))
          .onPressed !=
      null;

  testWidgets('booked before: the same stops are filled in and locked', (
    tester,
  ) async {
    await openStops(
      tester,
      const SeatAllowance(
        maxSeats: 3,
        bookedSeats: 1,
        remainingSeats: 2,
        startStopId: 11,
        endStopId: 13,
      ),
    );
    expect(find.text(SeatAllowance.sameStopsNote(true)), findsOneWidget);
    expect(find.text('اختر محطة'), findsNothing);
    expect(nextEnabled(tester), isTrue);

    // tapping another stop does not start a new choice
    await tester.tap(find.text('محطة رابعة'));
    // let the banner close itself
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 2));
    }
    await tester.pumpAndSettle();
    expect(find.text('اختر محطة'), findsNothing);
    expect(find.text('محطة رابعة'), findsOneWidget);
    expect(nextEnabled(tester), isTrue);
  });

  testWidgets('no booking on the trip: the stops stay free to choose', (
    tester,
  ) async {
    await openStops(
      tester,
      const SeatAllowance(maxSeats: 3, bookedSeats: 0, remainingSeats: 3),
    );
    expect(find.text(SeatAllowance.sameStopsNote(true)), findsNothing);
    expect(find.text('اختر محطة'), findsNWidgets(2));
    expect(nextEnabled(tester), isFalse);
  });
}
