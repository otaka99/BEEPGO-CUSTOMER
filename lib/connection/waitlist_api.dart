import 'dart:convert';

import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/waitlist.dart';
import 'package:http/http.dart' as http;

class WaitlistApiError implements Exception {
  final int status;
  final String message;

  const WaitlistApiError(this.status, this.message);

  @override
  String toString() => message;
}

/// Subscription availability check + waitlist (BeepGo_Customer_Full_Waitlist_AR.pdf).
class WaitlistApi {
  final String token;
  final http.Client? client;

  const WaitlistApi(this.token, {this.client});

  Future<dynamic> _request(
    String path, {
    Map<String, Object?>? body,
  }) async {
    final Uri uri = AllApis().getFullUrl('api/$path');
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
    final cleanBody = body == null
        ? null
        : (Map<String, Object?>.from(body)..removeWhere((_, v) => v == null));
    final response =
        await (cleanBody == null
                ? (client?.get ?? http.get)(uri, headers: headers)
                : (client?.post ?? http.post)(
                    uri,
                    headers: headers,
                    body: jsonEncode(cleanBody),
                  ))
            .timeout(
              Duration(seconds: Constant.timeOut),
              onTimeout: () => throw WaitlistApiError(
                408,
                'الخادم تأخر في الرد. حاول مرة أخرى.',
              ),
            );
    Object? payload;
    try {
      payload = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw WaitlistApiError(
        response.statusCode,
        'تعذر الاتصال بالخادم. حاول مرة أخرى.',
      );
    }
    if (payload is! Map<String, dynamic> ||
        response.statusCode >= 300 ||
        payload['success'] != true) {
      throw WaitlistApiError(
        response.statusCode,
        (payload is Map ? payload['message'] : null)?.toString() ??
            'تعذر إكمال الطلب.',
      );
    }
    return payload['data'];
  }

  /// The 4 checks before payment, with verified alternatives.
  Future<SubscriptionAvailability> check(Map<String, Object?> body) async {
    final data = await _request('subscription-availability/check', body: body);
    return SubscriptionAvailability.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// p.38: what changed on a subscription after it started (cancelled/rescheduled trips, time change, …).
  Future<Map<String, dynamic>> passAlerts(String passId) async {
    final data = await _request('route-passes/$passId/alerts');
    return Map<String, dynamic>.from(data as Map);
  }

  /// A-11: latest refund request on a pass + unused value + whether a new one can be made.
  Future<Map<String, dynamic>> passRefund(String passId) async {
    final data = await _request('route-passes/$passId/refund-request');
    return Map<String, dynamic>.from(data as Map);
  }

  /// A-11: ask for a refund of the unused part of a pass.
  Future<Map<String, dynamic>> requestPassRefund(String passId, String reason) async {
    final data = await _request('route-passes/$passId/refund-request', body: {'reason': reason});
    return Map<String, dynamic>.from(data as Map);
  }

  /// Renewal: start date (after the current pass) and an upcoming trip day to quote on.
  Future<Map<String, dynamic>> renewalOptions(String passId) async {
    final data = await _request('route-passes/$passId/renewal');
    return Map<String, dynamic>.from(data as Map);
  }

  /// A-09: other departure times on the pass's route + any open time-change request.
  Future<Map<String, dynamic>> timeChangeOptions(String passId) async {
    final data = await _request('route-passes/$passId/time-change');
    return Map<String, dynamic>.from(data as Map);
  }

  /// A-09: switch now if every remaining day has a seat, else wait in line for that time.
  /// Returns the server data: result = "switched" | "waiting".
  Future<Map<String, dynamic>> requestTimeChange(String passId, int tripId) async {
    final data = await _request('route-passes/$passId/time-change', body: {'trip_id': tripId});
    return Map<String, dynamic>.from(data as Map);
  }

  /// Next start dates for this subscription: each valid or with the reason it isn't.
  Future<List<Map<String, dynamic>>> startDates(Map<String, Object?> body) async {
    final data = await _request('subscription-availability/start-dates', body: body);
    return ((data as Map)['start_dates'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<WaitlistRequest> join(Map<String, Object?> body) async {
    final data = await _request('subscription-waitlist', body: body);
    return WaitlistRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<WaitlistRequest>> myRequests() async {
    final data = await _request('subscription-waitlist/my');
    return (data as List? ?? const [])
        .whereType<Map>()
        .map((e) => WaitlistRequest.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<WaitlistRequest> show(int id) async {
    final data = await _request('subscription-waitlist/$id');
    return WaitlistRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<WaitlistRequest> cancel(int id) async {
    final data = await _request('subscription-waitlist/$id/cancel', body: {});
    return WaitlistRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<WaitlistRequest> release(int id) async {
    final data = await _request('subscription-waitlist/$id/release', body: {});
    return WaitlistRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<WaitlistRequest> moveStart(int id) async {
    final data = await _request('subscription-waitlist/$id/move-start', body: {});
    return WaitlistRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Creates the pending pass that keeps the held seats; returns the purchase payload.
  Future<Map<String, dynamic>> checkout(int id) async {
    final data = await _request('subscription-waitlist/$id/checkout', body: {});
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> payPass(String passId, {bool policyAccepted = false}) async {
    final data = await _request('route-subscription-passes/$passId/pay-wallet',
        body: {if (policyAccepted) 'policy_accepted': true});
    return Map<String, dynamic>.from(data as Map);
  }

  /// "Notify me if a seat opens" on a full departure (regular booking).
  Future<void> seatAlert(int plannedTripId) async {
    await _request('seat-alerts', body: {'planned_trip_id': plannedTripId});
  }
}
