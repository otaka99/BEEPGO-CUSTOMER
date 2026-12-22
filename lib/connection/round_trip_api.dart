import 'dart:convert';

import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/gui/screens/pin_code_verification_screen.dart';
import 'package:beepgo_customer/main.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/seat_allowance.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class RoundTripApiError implements Exception {
  final int status;
  final String message;
  final String? code;

  const RoundTripApiError(this.status, this.message, {this.code});
}

class RoundTripApi {
  final String token;
  final http.Client? client;

  const RoundTripApi(this.token, {this.client});

  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, String>? query,
    Map<String, Object>? body,
    bool unwrap = true,
  }) async {
    final Uri uri = AllApis().getFullUrl('api/$path', query);
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
    final response =
        await (body == null
                ? (client?.get ?? http.get)(uri, headers: headers)
                : (client?.post ?? http.post)(
                    uri,
                    headers: headers,
                    body: jsonEncode(body),
                  ))
            .timeout(Duration(seconds: Constant.timeOut));
    try {
      await AllApis.checkCommonError(response);
    } on OtpRequiredException catch (e) {
      if (!PinCodeVerificationScreen.isCurrentlyOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (PinCodeVerificationScreen.isCurrentlyOpen) return;
          appNavigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (_) => const PinCodeVerificationScreen(),
            ),
          );
        });
      }
      throw RoundTripApiError(403, e.message, code: 'otp_required');
    } on OnlinePaymentsDisabledException catch (e) {
      throw RoundTripApiError(403, e.message, code: 'online_payments_disabled');
    } on TooManyRequestsException catch (e) {
      throw RoundTripApiError(429, e.message, code: 'too_many_requests');
    }
    final decoded = utf8.decode(response.bodyBytes);
    Object? payload;
    try {
      payload = jsonDecode(decoded);
    } on FormatException {
      throw RoundTripApiError(
        response.statusCode,
        'تعذر الاتصال بخدمة الذهاب والعودة. حاول مرة أخرى.',
      );
    }
    if (payload is! Map<String, dynamic> ||
        response.statusCode >= 300 ||
        (unwrap && payload['success'] != true)) {
      final code = payload is Map ? payload['code']?.toString() : null;
      throw RoundTripApiError(
        response.statusCode,
        (payload is Map ? payload['message'] : null)?.toString() ??
            'تعذر إكمال طلب الذهاب والعودة.',
        code: code,
      );
    }
    return unwrap ? payload['data'] as Map<String, dynamic> : payload;
  }

  /// Seats left for this customer on one planned trip, and the stops they must keep.
  Future<SeatAllowance> seatAllowance(int plannedTripId) async =>
      SeatAllowance.fromJson(
        await _request('planned-trips/$plannedTripId/seat-allowance'),
      );

  Future<Set<int>> eligibleShuttleParents(int routeId) async {
    final data = await _request(
      'routes/get-route-trips/$routeId',
      unwrap: false,
    );
    final groups = data['planned_trips'];
    if (groups is! List) return const <int>{};
    final result = <int>{};
    for (final group in groups) {
      if (group is! List) continue;
      for (final occurrence in group) {
        if (occurrence is! Map) continue;
        final trip = occurrence['trip'];
        if (trip is! Map) continue;
        final tripType = trip['trip_type']?.toString();
        final id = int.tryParse(trip['id']?.toString() ?? '');
        final hasLinkedReturn =
            int.tryParse(trip['return_route_id']?.toString() ?? '') != null ||
            int.tryParse(trip['round_trip_group_id']?.toString() ?? '') != null;
        if (id != null && tripType == 'round_trip' && hasLinkedReturn) {
          result.add(id);
        }
      }
    }
    return result;
  }

  /// Preliminary return departure discovery BEFORE stop selection (`MOBILE-02`).
  /// Calls `GET /api/round-trips/discover-return-departures`.
  Future<ReturnAvailability> discoverReturnDepartures({
    required int outboundId,
    required int seats,
    required bool subscription,
    int? passId,
    String? date,
    String? dateFrom,
    String? dateTo,
  }) async {
    final data = await _request(
      'round-trips/discover-return-departures',
      query: {
        'outbound_planned_trip_id': '$outboundId',
        'booking_mode': subscription ? 'subscription' : 'ordinary',
        'seats_count': '$seats',
        if (passId != null) 'pass_id': '$passId',
        if (date != null && date.isNotEmpty) 'date': date,
        if (dateFrom != null && dateFrom.isNotEmpty) 'date_from': dateFrom,
        if (dateTo != null && dateTo.isNotEmpty) 'date_to': dateTo,
      },
    );
    return ReturnAvailability(data);
  }

  /// Authoritative stop-validated return eligibility AFTER stop selection.
  /// Delegates to [discoverReturnDepartures] if stop IDs are omitted.
  Future<ReturnAvailability> availability({
    required int outboundId,
    required int seats,
    required bool subscription,
    int? pickupId,
    int? dropoffId,
    int? passId,
  }) async {
    if (pickupId == null && dropoffId == null) {
      return discoverReturnDepartures(
        outboundId: outboundId,
        seats: seats,
        subscription: subscription,
        passId: passId,
      );
    }
    final data = await _request(
      'round-trips/eligible-return-trips',
      query: {
        'outbound_planned_trip_id': '$outboundId',
        'booking_mode': subscription ? 'subscription' : 'ordinary',
        'seats_count': '$seats',
        if (pickupId != null) 'outbound_start_stop_id': '$pickupId',
        if (dropoffId != null) 'outbound_end_stop_id': '$dropoffId',
        if (passId != null) 'pass_id': '$passId',
      },
    );
    return ReturnAvailability(data);
  }

  Future<Map<String, dynamic>> ordinaryQuote({
    required int outboundId,
    required int returnId,
    required int pickupId,
    required int dropoffId,
    required int seats,
  }) => _request(
    'round-trips/quote',
    body: {
      'outbound_planned_trip_id': outboundId,
      'return_planned_trip_id': returnId,
      'outbound_start_stop_id': pickupId,
      'outbound_end_stop_id': dropoffId,
      'seats_count': seats,
    },
  );

  Future<Map<String, dynamic>> book(
    String quote,
    int paymentMethod,
    String key, {
    // terms section 2 (children): child_seats_count, infants_count, minors_accompanied_confirmed
    Map<String, dynamic>? passengers,
  }) => _request(
    'round-trips/book',
    body: {
      'quote_token': quote,
      'payment_method': paymentMethod,
      'idempotency_key': key,
      ...?passengers,
    },
  );

  Future<Map<String, dynamic>> subscriptionPlan(
    String action, {
    required String period,
    required int outboundId,
    required int pickupId,
    required int dropoffId,
    required String date,
    String? paymentMethod,
    int? returnId,
  }) => _request(
    'route-subscription-passes/$action',
    body: {
      'pass_type': 'round_trip',
      'period_type': period,
      'planned_trip_id': outboundId,
      'pickup_stop_id': pickupId,
      'dropoff_stop_id': dropoffId,
      'starts_at': date,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      // the chosen return departure: its seat is guaranteed for the period too
      'return_planned_trip_id': ?returnId,
    },
  );

  Future<Map<String, dynamic>> payPass(String passId) =>
      _request('route-subscription-passes/$passId/pay-wallet', body: {});

  Future<Map<String, dynamic>> myBookings(int page) =>
      _request('round-trips/my-bookings', query: {'page': '$page'});

  Future<Map<String, dynamic>> bookingDetails(String reference) =>
      _request('round-trips/my-bookings/${Uri.encodeComponent(reference)}');

  Future<Map<String, dynamic>> bookPassLeg(
    String passId,
    int tripId,
    String direction,
  ) => _request(
    'route-subscription-passes/$passId/book-trip',
    body: {'planned_trip_id': tripId, 'direction': direction, 'seats_count': 1},
  );

  Future<Map<String, dynamic>> bookPass(
    String passId,
    int outboundId,
    int returnId,
  ) => _request(
    'route-subscription-passes/$passId/book-round-trip',
    body: {
      'outbound_planned_trip_id': outboundId,
      'return_planned_trip_id': returnId,
      'seats_count': 1,
      'idempotency_key': 'pass-$passId-$outboundId-$returnId',
    },
  );
}

class ReturnAvailability {
  final Map<String, dynamic> data;

  const ReturnAvailability(this.data);

  Map<String, dynamic> get stops => data['return_stops'] is Map
      ? Map<String, dynamic>.from(data['return_stops'] as Map)
      : const <String, dynamic>{};

  Map<String, dynamic>? get returnRoute => data['return_route'] is Map
      ? Map<String, dynamic>.from(data['return_route'] as Map)
      : null;

  bool get isProvisional =>
      data['is_provisional'] == true ||
      data['availability_stage'] == 'provisional';

  int? get roundTripGroupId =>
      int.tryParse(data['round_trip_group_id']?.toString() ?? '');

  String? get compatibilityTier => data['compatibility_tier']?.toString();

  List<TripOccurrenceItem> get trips {
    final rawList = (data['return_departures'] as List?) ??
        (data['eligible_return_trips'] as List?) ??
        const <dynamic>[];
    final routeInfo = returnRoute;
    final items = <TripOccurrenceItem>[];
    for (final rawRow in rawList) {
      if (rawRow is! Map) continue;
      final row = Map<String, dynamic>.from(rawRow);
      final id = int.tryParse(
        (row['planned_trip_id'] ?? row['id'] ?? '').toString(),
      );
      final time = (row['departure_time'] ?? row['start_time'] ?? '').toString();
      final date = (row['planned_date'] ?? '').toString().split(' ').first;
      if (id == null || id <= 0 || time.isEmpty || date.isEmpty) continue;

      final seatRaw = row['preliminary_available_seats'] ?? row['available_seats'];
      final int? seats = seatRaw != null
          ? int.tryParse(seatRaw.toString())
          : null;
      if (seats != null && seats <= 0) continue;

      items.add(
        TripOccurrenceItem(
          plannedTripId: id,
          routeId: int.tryParse(
            (row['route_id'] ?? routeInfo?['id'] ?? '').toString(),
          ),
          parentTripId: int.tryParse((row['trip_id'] ?? '').toString()),
          plannedDate: date,
          departureTime: time,
          arrivalTime:
              (row['arrival_time'] ?? row['expected_arrival_at'])?.toString(),
          availableSeats: seats,
          originStopName:
              (row['origin_stop_name'] ??
                      stops['pickup_stop_name'] ??
                      routeInfo?['start_stop_name'])
                  ?.toString(),
          destinationStopName:
              (row['destination_stop_name'] ??
                      stops['dropoff_stop_name'] ??
                      routeInfo?['end_stop_name'])
                  ?.toString(),
          durationMinutes: int.tryParse(
            (row['duration_minutes'] ?? '').toString(),
          ),
          roundTripGroupId: int.tryParse(
            (row['round_trip_group_id'] ?? '').toString(),
          ),
          supportsRoundTrip: true,
          tripDirection: 'return',
          price: null,
          rawData: row,
        ),
      );
    }
    return items;
  }
}
