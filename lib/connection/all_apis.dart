
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:io';

import 'package:beepgo_customer/connection/response/auth_response.dart';
import 'package:beepgo_customer/connection/response/prepare_booking_response.dart';
import 'package:beepgo_customer/connection/response/devices_response.dart';
import 'package:beepgo_customer/connection/response/notifications_response.dart';
import 'package:beepgo_customer/connection/response/pay_response.dart';
import 'package:beepgo_customer/connection/response/places_response.dart';
import 'package:beepgo_customer/connection/response/reservations_response.dart';
import 'package:beepgo_customer/connection/response/routes_response.dart';
import 'package:beepgo_customer/connection/response/trip_search_v2_response.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/driver_rating_status.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/model/route_details.dart';
import 'package:beepgo_customer/model/trip.dart';
import 'package:beepgo_customer/model/user.dart';
import 'package:http/http.dart';
import 'package:http/http.dart' as http;

import '../gui/languages/l10n/app_localizations.dart';
import '../gui/languages/language_constants.dart';
import '../model/place.dart';
import '../model/seat.dart';
import '../utils/config.dart';
import 'response/payments_response.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/private_car_type.dart';
import 'package:beepgo_customer/model/private_car.dart';
import 'package:beepgo_customer/model/private_car_request.dart';
import 'package:beepgo_customer/model/refund_request.dart';

class TooManyRequestsException implements Exception {
    final int retryAfterSeconds;
    final String message;

    const TooManyRequestsException(this.retryAfterSeconds, this.message);

    @override
    String toString() => message;
}

class OtpRequiredException implements Exception {
    final String message;

    const OtpRequiredException([this.message = 'OTP verification required']);

    @override
    String toString() => message;
}

class OnlinePaymentsDisabledException implements Exception {
    final String message;

    const OnlinePaymentsDisabledException([this.message = 'Coming soon']);

    @override
    String toString() => message;
}

class AccountNotFoundException implements Exception {
    final String message;

    const AccountNotFoundException([this.message = 'Account not found. Please sign up first.']);

    @override
    String toString() => message;
}

class AccountPendingDeletionException implements Exception {
    final String message;
    final String? deleteAfter;

    const AccountPendingDeletionException(this.message, {this.deleteAfter});

    @override
    String toString() => message;
}

class DeleteAccountResult {
    final String? message;
    final String? deleteAfter;

    const DeleteAccountResult({this.message, this.deleteAfter});
}

class AllApis {
    static bool quoteCalled = false;
    static String lastPlanId = '';
    static String lastPlannedTripId = '';
    static String lastStartStopId = '';
    static String lastEndStopId = '';
    static String lastStartDate = '';
    static Map<String, dynamic>? lastRequestBody;
    static int lastStatusCode = 0;
    static String lastRawResponse = '';
    static double lastParsedPrice = 0.0;
    static String lastQuoteError = '';

    static final Map<String, String> _routeNamesById = {};
    static Future<Map<String, String>>? _routeNamesInFlight;

    static void cacheRoutesCatalog(Iterable<dynamic>? routes) {
        if (routes == null) return;
        for (final item in routes) {
            if (item is Map) {
                final id = item['id']?.toString().trim();
                final name = item['name']?.toString().trim();
                if (id != null && id.isNotEmpty && name != null && name.isNotEmpty) {
                    _routeNamesById[id] = name;
                }
            } else {
                try {
                    final dynamic dyn = item;
                    final id = dyn.id?.toString().trim();
                    final name = dyn.name?.toString().trim();
                    if (id != null && id.isNotEmpty && name != null && name.isNotEmpty) {
                        _routeNamesById[id] = name;
                    }
                } catch (_) {}
            }
        }
    }

    static SubscriptionRoute enrichRouteFromCatalog(
        SubscriptionRoute route, [
        Map<String, String>? catalog,
    ]) {
        final map = catalog ?? _routeNamesById;
        if (map.isEmpty) return route;
        final resolvedMain = route.routeId != null ? map[route.routeId!.trim()] : null;
        final resolvedReturn = route.returnRouteId != null ? map[route.returnRouteId!.trim()] : null;
        if ((resolvedMain == null || resolvedMain.isEmpty) &&
            (resolvedReturn == null || resolvedReturn.isEmpty)) {
            return route;
        }
        return route.copyWith(
            routeName: (resolvedMain != null && resolvedMain.isNotEmpty)
                ? resolvedMain
                : route.routeName,
            returnRouteName: (resolvedReturn != null && resolvedReturn.isNotEmpty)
                ? resolvedReturn
                : route.returnRouteName,
        );
    }

    static SubscriptionPass enrichPassFromCatalog(
        SubscriptionPass pass, [
        Map<String, String>? catalog,
    ]) {
        final map = catalog ?? _routeNamesById;
        if (map.isEmpty) return pass;
        final resolvedMain = pass.routeId != null ? map[pass.routeId!.trim()] : null;
        final resolvedReturn = pass.returnRouteId != null ? map[pass.returnRouteId!.trim()] : null;
        if ((resolvedMain == null || resolvedMain.isEmpty) &&
            (resolvedReturn == null || resolvedReturn.isEmpty)) {
            return pass;
        }
        return pass.copyWith(
            routeName: (resolvedMain != null && resolvedMain.isNotEmpty)
                ? resolvedMain
                : pass.routeName,
            returnRouteName: (resolvedReturn != null && resolvedReturn.isNotEmpty)
                ? resolvedReturn
                : pass.returnRouteName,
        );
    }

    Future<Map<String, String>> ensureRouteNamesById(String token) async {
        if (_routeNamesById.isNotEmpty || token.trim().isEmpty) {
            return _routeNamesById;
        }
        if (_routeNamesInFlight != null) {
            return _routeNamesInFlight!;
        }
        final future = () async {
            try {
                final uri = getFullUrl('api/routes/all');
                final resp = await http.get(uri, headers: {
                    'Content-Type': 'application/json',
                    'Accept': 'application/json',
                    'Authorization': 'Bearer $token',
                }).timeout(const Duration(seconds: 5));
                await _checkCommonError(resp);
                if (resp.statusCode == 200) {
                    final body = jsonDecode(resp.body);
                    if (body is List) {
                        cacheRoutesCatalog(body);
                    } else if (body is Map && body['data'] is List) {
                        cacheRoutesCatalog(body['data'] as List);
                    }
                }
            } catch (_) {
                // Non-fatal: keep existing parsed routeName if offline or mocked.
            } finally {
                _routeNamesInFlight = null;
            }
            return _routeNamesById;
        }();
        _routeNamesInFlight = future;
        return future;
    }

    static Future<AppLocalizations?> _loadL10n() async {
        try {
            final locale = await getLocale();
            return lookupAppLocalizations(locale);
        } catch (_) {
            return null;
        }
    }

    static Future<void> checkCommonError(Response resp) async {
        await _checkRateLimit(resp);
        if (resp.statusCode == 403) {
            try {
                final body = jsonDecode(resp.body);
                if (body is Map) {
                    final code = body['code']?.toString();
                    if (code == 'otp_required') {
                        final l10n = await _loadL10n();
                        throw OtpRequiredException(
                            l10n?.emailVerification ?? 'OTP verification required',
                        );
                    }
                    if (code == 'online_payments_disabled') {
                        final l10n = await _loadL10n();
                        throw OnlinePaymentsDisabledException(
                            l10n?.comingSoon ?? 'Coming soon',
                        );
                    }
                    if (code == 'account_pending_deletion') {
                        final l10n = await _loadL10n();
                        final deleteAfter = body['delete_after']?.toString();
                        throw AccountPendingDeletionException(
                            l10n?.accountPendingDeletionLoginError ??
                                'This account is scheduled for permanent deletion within 3 days and cannot be accessed during this period.',
                            deleteAfter: deleteAfter,
                        );
                    }
                }
            } catch (e) {
                if (e is OtpRequiredException ||
                    e is OnlinePaymentsDisabledException ||
                    e is AccountPendingDeletionException) {
                    rethrow;
                }
            }
        }
    }

    Future<void> _checkCommonError(Response resp) => checkCommonError(resp);

    static Future<void> _checkRateLimit(Response resp) async {
        if (resp.statusCode != 429) return;
        final retryAfterHeader = resp.headers['retry-after'];
        int seconds = 60;
        if (retryAfterHeader != null && retryAfterHeader.trim().isNotEmpty) {
            final parsed = int.tryParse(retryAfterHeader.trim());
            if (parsed != null && parsed > 0) {
                seconds = parsed;
            }
        }
        final l10n = await _loadL10n();
        final message = l10n?.tooManyAttemptsRetryAfter(seconds) ??
            'Too many attempts, try again in $seconds seconds';
        throw TooManyRequestsException(seconds, message);
    }

    Future<AuthResponse?> loginViaToken(String token, String deviceName,
        String firebaseToken) async { // login via token
        final params = {
            'token': token,
            'device_name': deviceName,
            'fcm_token': firebaseToken
        };

        // check if http or https
        final uri = getFullUrl('api/auth/loginViaToken');

        Response resp = await http.post(
            uri, headers: {HttpHeaders.contentTypeHeader: 'application/json'},
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return AuthResponse.fromJson(body);
            } else if (resp.statusCode == 422 &&
                body is Map &&
                body["errors"] is Map &&
                body["errors"]["role"] != null) {
                final l10n = await _loadL10n();
                throw AccountNotFoundException(
                    l10n?.accountNotFoundSignUpFirst ??
                        'Account not found. Please sign up first.',
                );
            } else {
                var error = body["errors"]["authentication"][0];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error);
            }
        }
        catch(e)
        {
            if (e is AccountNotFoundException ||
                e is AccountPendingDeletionException ||
                e is OtpRequiredException ||
                e is OnlinePaymentsDisabledException ||
                e is TooManyRequestsException) {
                rethrow;
            }
            throw Exception(e.toString());
        }
    }

    Future<bool?> verifyOtp(String token, String? otp) async {

        final uri = getFullUrl('api/auth/verify-otp');

        final params = {
            'otp': otp,
        };

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkRateLimit(resp);

        try{
            if (resp.statusCode == 200) {
                return true;
            } else {
                return false;
            }
        }
        catch(e)
        {
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<AuthResponse?> verifyUser(String token, String deviceName) async {

        final uri = getFullUrl('api/auth/verify-user');

        final params = {
            'device_name': deviceName,
        };

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return AuthResponse.fromJson(body);
            } else if (resp.statusCode == 422 &&
                body is Map &&
                body["errors"] is Map &&
                body["errors"]["role"] != null) {
                final l10n = await _loadL10n();
                throw AccountNotFoundException(
                    l10n?.accountNotFoundSignUpFirst ??
                        'Account not found. Please sign up first.',
                );
            } else {
                var error = body["errors"]["authentication"][0];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error);
            }
        }
        catch(e)
        {
            if (e is AccountNotFoundException ||
                e is AccountPendingDeletionException ||
                e is OtpRequiredException ||
                e is OnlinePaymentsDisabledException ||
                e is TooManyRequestsException) {
                rethrow;
            }
            throw Exception(e.toString());
        }
    }

    Future<Map<String, dynamic>> sendCustomerPhoneOtp(String phone) async {
        final uri = getFullUrl('api/auth/phone/send-otp');
        final params = {'phone': phone};

        Response resp = await http.post(
            uri,
            headers: {
                HttpHeaders.contentTypeHeader: 'application/json',
                HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode(params),
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkRateLimit(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 && body['success'] == true) {
                return Map<String, dynamic>.from(body['data'] ?? body);
            } else {
                String error = body['message'] ?? (body['errors'] != null ? body['errors'].values.first[0] : 'Failed to send verification code');
                throw Exception(error);
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll("Exception: ", ""));
        }
    }

    Future<Map<String, dynamic>> verifyCustomerPhoneOtp(String phone, String otp) async {
        final uri = getFullUrl('api/auth/phone/verify-otp');
        final params = {
            'phone': phone,
            'otp': otp,
        };

        Response resp = await http.post(
            uri,
            headers: {
                HttpHeaders.contentTypeHeader: 'application/json',
                HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode(params),
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkRateLimit(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 && body['success'] == true) {
                return Map<String, dynamic>.from(body['data'] ?? body);
            } else {
                String error = body['message'] ?? (body['errors'] != null ? body['errors'].values.first[0] : 'Failed to verify code');
                throw Exception(error);
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll("Exception: ", ""));
        }
    }

    Future<AuthResponse?> createUser(String name, String token,
        String deviceName, String firebaseToken,
        {String? phone, String? phoneVerificationToken}) async { // create user
        final params = <String, dynamic>{
            'name': name,
            'token': token,
            'device_name': deviceName,
            'fcm_token': firebaseToken,
        };

        if (phone != null && phone.isNotEmpty) {
            params['phone'] = phone;
            params['tel_number'] = phone;
            params['verified_phone'] = phone;
        }

        if (phoneVerificationToken != null && phoneVerificationToken.isNotEmpty) {
            params['phone_verification_token'] = phoneVerificationToken;
        }

        final uri = getFullUrl('api/auth/createCustomer');

        Response resp = await http.post(
            uri, headers: {
                HttpHeaders.contentTypeHeader: 'application/json',
                HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkRateLimit(resp);

        try
        {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return AuthResponse.fromJson(body);
            } else {
                var error = body["message"] ?? (body["errors"] != null && body["errors"]["authentication"] != null
                    ? body["errors"]["authentication"][0]
                    : (body["errors"] != null ? body["errors"].values.first[0] : "Registration failed"));
                throw Exception(error);
            }
        }
        catch(e)
        {
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString().replaceAll("Exception: ", ""));
        }
    }


    Future<DevicesResponse> getAllDevices(String token) async { // get all devices of user including current device
        final uri = getFullUrl('api/users/devices');

        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var devices = body["devices"];
                // then parse the JSON.
                return DevicesResponse.fromJson(devices);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }

    }

    Future<String> deleteDevices(String token, int id) async { // deauthorize device
        final params = {
            'token_id': id.toString(),
        };

        final uri = getFullUrl('api/users/revoke-token');


        Response resp = await http.delete(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params)).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);

        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            // then parse the JSON.
            return "";
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    //upload-avatar
    Future<String?> uploadAvatar(String? token, String? avatarLocalFilePath) async {
        final uri = getFullUrl('api/users/upload-avatar');

        File uploadImage = File(avatarLocalFilePath!);
        List<int> imageBytes = uploadImage.readAsBytesSync();
        String avatarBase64 = base64Encode(imageBytes);

        final params = {
            'avatar': avatarBase64
        };


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);


        if (resp.statusCode == 200) {
            // then parse the JSON.
            //get avatar_url
            var body = jsonDecode(resp.body);
            var avatarUrl = body["avatar_url"];
            return avatarUrl;
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<DbUser> updateProfile(String? token, String? address, String? telNumber) async {
        final uri = getFullUrl('api/users/update-profile');

        final params = {
            'address': address.toString(),
            'tel_number': telNumber.toString(),
        };


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);


        if (resp.statusCode == 200) {
            // then parse the JSON.
            var body = jsonDecode(resp.body);
            var user = body["user"];
            return DbUser.fromJson(user);
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<PlacesResponse> getFavoritesOrRecentPlaces(String token, bool fav) async {
        final uri = fav ? getFullUrl('api/places/favorite-places') : getFullUrl('api/places/recent-places');


        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var places = fav? body["favorite_places"] : body["recent_places"];
                // then parse the JSON.
                return PlacesResponse.fromJson(places);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<RoutesResponse> getRoutes(String token) async {
        final uri = getFullUrl('api/routes/all');


        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var routes = body;
                if (routes is List) {
                    cacheRoutesCatalog(routes);
                }
                // then parse the JSON.
                return RoutesResponse.fromJson(routes);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }
    //Get RouteDetails
    Future<RouteDetails> getRouteDetails(String token, int? id) async {
        final uri = getFullUrl('api/routes/$id');


        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        );
        await _checkCommonError(resp);
        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return RouteDetails.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    // getTripDetails
    Future<Trip> getPlannedTripDetails(String token, int? id) async {

        final uri = getFullUrl('api/planned-trips/$id');


        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        );
        await _checkCommonError(resp);
        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var trip = body["trip"];
                // then parse the JSON.
                return Trip.fromJson(trip);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<PrepareBookingResponse> prepareBookingFromPlannedTrip(
      String token,
      int plannedTripId, {
      int? startStopId,
      int? endStopId,
      int? seatsCount,
    }) async {
        final uri = getFullUrl('api/planned-trips/$plannedTripId/prepare-booking');
        final Map<String, dynamic> bodyParams = {};
        if (startStopId != null) bodyParams['start_stop_id'] = startStopId;
        if (endStopId != null) bodyParams['end_stop_id'] = endStopId;
        if (seatsCount != null) bodyParams['seats_count'] = seatsCount;

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(bodyParams),
        ).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        );
        await _checkCommonError(resp);

        dynamic body;
        try {
            body = jsonDecode(resp.body);
        } catch (_) {
            // body is not json
        }

        if (resp.statusCode == 200 || resp.statusCode == 201) {
            if (body != null && body is Map<String, dynamic>) {
                return PrepareBookingResponse.fromJson(body);
            } else {
                throw Exception('Invalid response format');
            }
        } else {
            throw PrepareBookingException.fromResponse(resp.statusCode, body);
        }
    }

    //get trip search v2 results
    Future<TripSearchV2Response> getTripSearchResultsV2(String? token,
        String? startAddress, String? destinationAddress,
        double? startLat,
        double? startLng, double? endLat, double? endLng, DateTime? date,
        {Map<String, String>? extraParams}) async {
        String formattedDate = "";
        if (date != null) {
          formattedDate = "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
        }
        final params = <String, String>{
            'start_address': startAddress?.toString() ?? '',
            'destination_address': destinationAddress?.toString() ?? '',
            'start_lat': startLat?.toString() ?? '',
            'start_lng': startLng?.toString() ?? '',
            'end_lat': endLat?.toString() ?? '',
            'end_lng': endLng?.toString() ?? '',
            'date': formattedDate,
        };
        if (extraParams != null) {
          params.addAll(extraParams);
        }

        Uri uri = getFullUrl('api/trips/search-v2', params);


        Map<String, String> headers = {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
        };
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }

        Response resp = await http.get(uri,
            headers: headers).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            debugPrint('[TripSearchV2 Raw Response]: ${resp.body}');
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                return TripSearchV2Response.fromJson(body is Map<String, dynamic> ? body : Map<String, dynamic>.from(body), rawBody: resp.body);
            }
            else if (resp.statusCode == 401) {
                var msg = (body is Map && body["message"] != null) ? body["message"] : "unauthenticated";
                throw Exception(msg);
            }
            else {
                var error = (body is Map && body["message"] != null)
                    ? body["message"]
                    : ((body is Map && body["errors"] != null) ? body["errors"] : resp.reasonPhrase);
                throw Exception(error.toString());
            }
        } catch (e, stackTrace) {
            if (kDebugMode) {
                debugPrint('HTTP Status: ${resp.statusCode}');
                debugPrint('Raw Response: ${resp.body}');
                debugPrint('Parsing Exception: $e');
                debugPrint('Stack Trace:\n$stackTrace');
            }
            throw Exception(e.toString());
        }
    }

    Future<PayResponse> payForTrip(String token, {
        int? tripSearchResultID,
        int? plannedTripID,
        required PayMethod paymentMethod,
        String? promoCode,
        Seat? seat,
        int? startStopID,
        int? endStopID,
        double? price,
        String? startAddress,
        String? destinationAddress,
        String? plannedStartTime,
        double? endPointLat,
        double? endPointLng,
        int? seatsCount,
        String? idempotencyKey,
    }) async {
        final String paymentMethodValue = paymentMethod == PayMethod.WALLET ? '0' : '1';
        final String paymentMethodLabel = paymentMethod == PayMethod.WALLET ? 'Wallet' : 'Cash';

        if (kDebugMode) {
            debugPrint('[Payment Debug Log] Selected Payment Method Label: $paymentMethodLabel');
            debugPrint('[Payment Debug Log] Payment Method Value Sent: $paymentMethodValue');
            debugPrint('[Payment Debug Log] Planned Trip ID: $plannedTripID');
            debugPrint('[Payment Debug Log] Price: $price');
            debugPrint('[Payment Debug Log] Idempotency Key: $idempotencyKey');
        }

        final params = <String, String>{
            'payment_method': paymentMethodValue,
        };
        if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
            params['idempotency_key'] = idempotencyKey;
        }
        if (seatsCount != null && seatsCount > 0) {
            params['seats_count'] = seatsCount.toString();
        }
        if (tripSearchResultID != null) {
            params['trip_search_result_id'] = tripSearchResultID.toString();
        }
        if (plannedTripID != null) {
            params['planned_trip_id'] = plannedTripID.toString();
        }
        if (promoCode != null) {
            params['coupon_code'] = promoCode;
        }
        if (seat != null) {
            if (seat.seatNumber != null && seat.seatNumber != -1) {
                params['seat_number'] = seat.seatNumber.toString();
            }
            if (seat.row != null && seat.row != -1) {
                params['row'] = seat.row.toString();
            }
            if (seat.column != null && seat.column != -1) {
                params['column'] = seat.column.toString();
            }
        }
        if (startStopID != null) {
            params['start_stop_id'] = startStopID.toString();
        }
        if (endStopID != null) {
            params['end_stop_id'] = endStopID.toString();
        }
        if (startAddress != null) {
            params['start_address'] = startAddress;
        }
        if (destinationAddress != null) {
            params['destination_address'] = destinationAddress;
        }
        if (plannedStartTime != null) {
            params['planned_start_time'] = plannedStartTime;
        }
        if (endPointLat != null) {
            params['end_point_lat'] = endPointLat.toString();
        }
        if (endPointLng != null) {
            params['end_point_lng'] = endPointLng.toString();
        }

        final uri = getFullUrl('api/trips/pay');


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return PayResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<PaymentsResponse> sendNonceForTrip(String token, String nonce, String amount) async {
        final params = {
            'nonce': nonce,
            'amount': amount,
        };

        final uri = getFullUrl('api/users/nonce');


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return PaymentsResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<PaymentsResponse> sendRazorPayPaymentID(String token, String? paymentID) async {
        final params = {
            'paymentId': paymentID,
        };

        final uri = getFullUrl('api/users/capture-razorpay-payment');


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return PaymentsResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<PaymentsResponse> sendPaytabsTransRef(String token, String? tranRef) async {
        final params = {
            'tran_ref': tranRef,
        };

        final uri = getFullUrl('api/users/capture-paytabs-payment');


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return PaymentsResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<PaymentsResponse> sendFlutterwaveTransactionID(String token, String? transactionID) async {
        final params = {
            'transactionId': transactionID,
        };

        final uri = getFullUrl('api/users/verify-transaction');


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        await _checkCommonError(resp);

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return PaymentsResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e){
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    //apply promo code
    Future<double> applyPromoCode(String? token, String? promoCode, {int? tripSearchResultID, int? plannedTripID, double? price}) async {
        final uri = getFullUrl('api/coupons/apply-coupon');

        final params = <String, String>{
            'coupon_code': promoCode ?? '',
            'price': price?.toString() ?? '0.0',
        };
        if (tripSearchResultID != null) {
            params['trip_search_result_id'] = tripSearchResultID.toString();
        }
        if (plannedTripID != null) {
            params['planned_trip_id'] = plannedTripID.toString();
        }


        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);


        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            var body = jsonDecode(resp.body);
            var discount = body["discount"];
            // then parse the JSON.
            return discount;
        }
        else {
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var body = jsonDecode(resp.body);
                var error = body["error"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
    }


    Future<DeleteAccountResult> requestDeleteAccount(String token) async {
        final uri = getFullUrl('api/users/request-delete-customer');

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        dynamic body;
        if (resp.body.trim().isNotEmpty) {
            try {
                body = jsonDecode(resp.body);
            } catch (_) {
                body = null;
            }
        }

        if (resp.statusCode == 200) {
            return DeleteAccountResult(
                message: body is Map ? body['message']?.toString() : null,
                deleteAfter: body is Map ? body['delete_after']?.toString() : null,
            );
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            String errorMessage = 'Request failed (${resp.statusCode})';
            if (body is Map) {
                final msg = body['message']?.toString();
                if (msg != null && msg.trim().isNotEmpty) {
                    errorMessage = msg.trim();
                } else if (body['errors'] is Map && (body['errors'] as Map).isNotEmpty) {
                    final firstVal = (body['errors'] as Map).values.first;
                    if (firstVal is List && firstVal.isNotEmpty) {
                        errorMessage = firstVal.first.toString();
                    } else if (firstVal != null) {
                        errorMessage = firstVal.toString();
                    }
                } else if (body['errors'] != null) {
                    errorMessage = body['errors'].toString();
                }
            }
            throw Exception(errorMessage);
        }
    }

    //getPayments
    Future<PaymentsResponse> getWalletCharges(String token) async {
        final uri = getFullUrl('api/users/wallet-charges');

        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                // then parse the JSON.
                return PaymentsResponse.fromJson(body);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }

    }

    //getReservationDetails
    Future<Reservation> getReservationDetails(String token, int? id) async {
        final uri = getFullUrl('api/reservations/reservation/$id');


        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token'
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                return http.Response('Error: time out',
                    500);
            },
        );
        await _checkCommonError(resp);
        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var reservation = body["reservation"];
                // then parse the JSON.
                return Reservation.fromJson(reservation);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else
            if (resp.statusCode == 404 && resp.reasonPhrase == "Not Found") {
                throw Exception("not found");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch (e) {
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<ReservationsResponse> getReservations(String token) async {
        final uri = getFullUrl('api/users/reservations');


        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var reservations = body["reservations"];
                // then parse the JSON.
                return ReservationsResponse.fromJson(reservations);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            if (e is OtpRequiredException || e is OnlinePaymentsDisabledException || e is TooManyRequestsException || e is AccountNotFoundException) rethrow;
            throw Exception(e.toString());
        }

    }

    Future<Place> createEditPlace(String token, Place place) async {
        final params = {
            'place': place.toJson(),
        };
        //token = token+"11";
        final uri = getFullUrl('api/places/add-edit-place');

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);


        if (resp.statusCode == 200) {
            // then parse the JSON.
            var body = jsonDecode(resp.body);
            var place = body["place"];
            return Place.fromJson(place);
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<String> deletePlace(String token, int id) async {
        final params = {
            'id': id,
        };


        final uri = getFullUrl('api/places/delete-place');

        Response resp = await http.delete(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params)).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);

        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            // then parse the JSON.
            return "";
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    getFullUrl(String s, [Map<String, String>? params]) {
        Uri uri;
        String webUrl = Config.webUrl;
        String? path;

        Map<String, String> queryParams = {};
        if (params != null) {
            queryParams.addAll(params);
        }
        if (s.contains('?')) {
            final parts = s.split('?');
            s = parts[0];
            if (parts.length > 1 && parts[1].isNotEmpty) {
                final parsedQuery = Uri.splitQueryString(parts[1]);
                queryParams.addAll(parsedQuery);
            }
        }

        //get substring from first / if exists
        if (webUrl.contains("/")) {
            path = "${webUrl.substring(webUrl.indexOf("/"))}/";
            webUrl = webUrl.substring(0, webUrl.indexOf("/"));
        }
        if(path != null) {
            s = path + s;
        }

        final effectiveParams = queryParams.isNotEmpty ? queryParams : null;
        if (Config.serverUrl.startsWith("https")) {
            uri = Uri.https(
                webUrl, s, effectiveParams);
        } else {
            uri = Uri.http(
                webUrl, s, effectiveParams);
        }
        return uri;
    }

    //To be included in the next release
    /// ********************************************************************
    Future<NotificationsResponse> getNotifications(String token) async
    {
        Uri uri = getFullUrl('api/notifications/list-all');

        Response resp = await http.get(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);


        if (resp.statusCode == 200) {
            var body = jsonDecode(resp.body);
            // If the server did return a 200 OK response,
            var notifications = body["notifications"];
            // then parse the JSON.
            return NotificationsResponse.fromJson(notifications);
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<String> markNotificationAsSeen(String token, int id) async {
        final params = {
            'id': id.toString(),
        };

        Uri uri = getFullUrl('api/notifications/mark-as-seen');

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params))
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            // then parse the JSON.
            return "";
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<String> markAllNotificationAsSeen(String token) async {
        //token = token+"11";
        Uri uri = getFullUrl('api/notifications/mark-all-as-seen');

        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },)
            .timeout(Duration(seconds: Constant.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            // then parse the JSON.
            return "";
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    // Subscription Pass Endpoints
    Future<List<SubscriptionRoute>> getAvailableSubscriptionTrips({
        required String token,
        String? startAddress,
        String? destinationAddress,
        double? startLat,
        double? startLng,
        double? endLat,
        double? endLng,
        String? date,
        String? dateFrom,
        String? dateTo,
        String? startStopId,
        String? endStopId,
        void Function(Map<String, dynamic> debugInfo)? onDebugInfo,
    }) async {
        final Map<String, String> params = {};
        if (startAddress != null && startAddress.isNotEmpty) params['start_address'] = startAddress;
        if (destinationAddress != null && destinationAddress.isNotEmpty) params['destination_address'] = destinationAddress;
        if (startLat != null) params['start_lat'] = startLat.toString();
        if (startLng != null) params['start_lng'] = startLng.toString();
        if (endLat != null) params['end_lat'] = endLat.toString();
        if (endLng != null) params['end_lng'] = endLng.toString();
        if (date != null && date.isNotEmpty) params['date'] = date;
        if (dateFrom != null && dateFrom.isNotEmpty) params['date_from'] = dateFrom;
        if (dateTo != null && dateTo.isNotEmpty) params['date_to'] = dateTo;
        if (startStopId != null && startStopId.isNotEmpty) params['start_stop_id'] = startStopId;
        if (endStopId != null && endStopId.isNotEmpty) params['end_stop_id'] = endStopId;

        final uri = getFullUrl('api/route-subscription-passes/available-trips', params);
        
        if (onDebugInfo != null) {
            onDebugInfo({
                'endpoint': '/route-subscription-passes/available-trips',
                'queryParams': Map<String, String>.from(params),
                'status': 'Calling available-trips...',
            });
        }

        if (kDebugMode) {
            print('[RoutePassFlutter] calling available-trips url=$uri query=$params');
        }

        Response resp;
        try {
            resp = await http.get(uri, headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            }).timeout(Duration(seconds: Constant.timeOut));
            await _checkCommonError(resp);
        } catch (e) {
            if (onDebugInfo != null) {
                onDebugInfo({
                    'endpoint': '/route-subscription-passes/available-trips',
                    'queryParams': Map<String, String>.from(params),
                    'status': 'Error = $e',
                    'error': e.toString(),
                });
            }
            if (kDebugMode) {
                print('[RoutePassFlutter] no trips reason=Request failed: $e');
            }
            rethrow;
        }

        if (kDebugMode) {
            print('[RoutePassFlutter] available-trips status=${resp.statusCode}');
        }

        var body = jsonDecode(resp.body);
        List<dynamic> targetList = [];
        String parsedListSource = 'None';
        String dataType = 'Unknown';
        List<dynamic> nestedDataKeys = [];

        if (body is Map) {
            dataType = 'Map';
            if (body['available_trips'] is List) {
                targetList = body['available_trips'];
                parsedListSource = 'available_trips';
            } else if (body['trips'] is List) {
                targetList = body['trips'];
                parsedListSource = 'trips';
            } else if (body['data'] is List) {
                targetList = body['data'];
                parsedListSource = 'body.data';
            } else if (body['items'] is List) {
                targetList = body['items'];
                parsedListSource = 'items';
            } else if (body['data'] is Map) {
                dataType = 'Map with nested Map data';
                nestedDataKeys = (body['data'] as Map).keys.toList();
                final nestedMap = body['data'] as Map;
                if (nestedMap['data'] is List) {
                    targetList = nestedMap['data'];
                    parsedListSource = 'body.data.data';
                } else if (nestedMap['available_trips'] is List) {
                    targetList = nestedMap['available_trips'];
                    parsedListSource = 'body.data.available_trips';
                } else if (nestedMap['trips'] is List) {
                    targetList = nestedMap['trips'];
                    parsedListSource = 'body.data.trips';
                } else if (nestedMap['items'] is List) {
                    targetList = nestedMap['items'];
                    parsedListSource = 'body.data.items';
                }
            }
        } else if (body is List) {
            dataType = 'List';
            targetList = body;
            parsedListSource = 'root_list';
        }

        int parsedCount = targetList.length;

        if (kDebugMode) {
            final keys = body is Map ? body.keys.toList() : [];
            print('[RoutePassFlutter] available-trips raw keys=$keys, dataType=$dataType, parsedListSource=$parsedListSource, parsedCount=$parsedCount');
        }

        if (onDebugInfo != null) {
            onDebugInfo({
                'endpoint': '/route-subscription-passes/available-trips',
                'queryParams': Map<String, String>.from(params),
                'status': resp.statusCode == 200 ? 'Success' : 'Error Status = ${resp.statusCode}',
                'statusCode': resp.statusCode,
                'rawKeys': body is Map ? body.keys.toList() : [],
                'dataType': dataType,
                'nestedDataKeys': nestedDataKeys,
                'parsedListSource': parsedListSource,
                'parsedCount': parsedCount,
            });
        }

        if (resp.statusCode == 200) {
            if (parsedListSource == 'None') {
                if (kDebugMode) {
                    print('[RoutePassFlutter] no trips reason=Response data does not contain a list under expected keys');
                }
                throw const FormatException('Subscription response has no list');
            }
            final catalog = await ensureRouteNamesById(token);
            final list = targetList
                .map((x) => enrichRouteFromCatalog(SubscriptionRoute.fromJson(x), catalog))
                .toList();
            if (kDebugMode) {
                print('[RoutePassFlutter] available-trips count=${list.length}');
                if (list.isEmpty) {
                    print('[RoutePassFlutter] no trips reason=Empty subscription trips list returned');
                }
            }
            return list;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            if (kDebugMode) {
                print('[RoutePassFlutter] no trips reason=Unauthorized');
            }
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch available trips";
            if (kDebugMode) {
                print('[RoutePassFlutter] no trips reason=Status ${resp.statusCode}: $error');
            }
            throw Exception(error.toString());
        }
    }

    Future<SubscriptionRoute> getAvailableSubscriptionTripDetails(String token, String plannedTripId) async {
        final uri = getFullUrl('api/route-subscription-passes/available-trips/$plannedTripId');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            var data = body;
            if (body is Map) {
                data = body['data'] ?? body['trip'] ?? body['route'] ?? body;
            }
            if (data is Map) {
                final merged = Map<String, dynamic>.from(data);
                if (merged['planned_trip'] is Map) {
                    final pt = Map<String, dynamic>.from(merged['planned_trip'] as Map);
                    for (final entry in pt.entries) {
                        merged.putIfAbsent(entry.key, () => entry.value);
                    }
                }
                if (merged['plans'] == null && merged['active_plans'] is List) {
                    merged['plans'] = merged['active_plans'];
                }
                final catalog = await ensureRouteNamesById(token);
                return enrichRouteFromCatalog(SubscriptionRoute.fromJson(merged), catalog);
            }
            return SubscriptionRoute.fromJson({});
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch trip details";
            throw Exception(error.toString());
        }
    }

    Future<List<SubscriptionPlan>> getSubscriptionPlans(
        String token, {
        String? routeId,
        String? plannedTripId,
    }) async {
        final Map<String, String> params = {};
        if (routeId != null && routeId.isNotEmpty) params['route_id'] = routeId;
        if (plannedTripId != null && plannedTripId.isNotEmpty) params['planned_trip_id'] = plannedTripId;
        final uri = getFullUrl('api/route-subscription-passes/plans', params.isEmpty ? null : params);
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (kDebugMode) {
            debugPrint('[RoutePassPlans] statusCode = ${resp.statusCode}');
            String rawBodyText = resp.body;
            if (rawBodyText.length > 1000) {
                rawBodyText = rawBodyText.substring(0, 1000);
            }
            debugPrint('[RoutePassPlans] raw body = $rawBodyText');
            debugPrint('[RoutePassPlans] body type = ${body.runtimeType}');
            if (body is Map) {
                debugPrint('[RoutePassPlans] body keys = ${body.keys.toList()}');
                var bodyData = body['data'];
                debugPrint('[RoutePassPlans] body.data type = ${bodyData.runtimeType}');
                if (bodyData is Map) {
                    debugPrint('[RoutePassPlans] body.data keys = ${bodyData.keys.toList()}');
                }
            }
        }

        if (resp.statusCode == 200) {
            var data = body;
            if (body is Map) {
                data = body['plans'] ?? body['data'] ?? body['items'] ?? body;
            }
            int resultCount = 0;
            if (data is List) {
                var list = data
                    .whereType<Map>()
                    .map((x) => SubscriptionPlan.fromJson(Map<String, dynamic>.from(x)))
                    .where((p) => p.isSupportedPeriod)
                    .toList();
                list.sort((a, b) => (a.isWeekly ? 0 : 1).compareTo(b.isWeekly ? 0 : 1));
                resultCount = list.length;
                if (kDebugMode) {
                    debugPrint('[RoutePassPlans] current parser result count = $resultCount');
                }
                return list;
            }
            if (kDebugMode) {
                debugPrint('[RoutePassPlans] current parser result count = $resultCount');
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch plans";
            throw Exception(error.toString());
        }
    }

    Future<SubscriptionQuote> getSubscriptionQuote({
        required String token,
        required String planId,
        required String plannedTripId,
        required String startStopId,
        required String endStopId,
        required String startDate,
    }) async {
        AllApis.quoteCalled = true;
        AllApis.lastPlanId = planId;
        AllApis.lastPlannedTripId = plannedTripId;
        AllApis.lastStartStopId = startStopId;
        AllApis.lastEndStopId = endStopId;
        AllApis.lastStartDate = startDate;
        AllApis.lastQuoteError = '';

        final uri = getFullUrl('api/route-subscription-passes/quote');
        final bodyParams = {
            'plan_id': int.tryParse(planId) ?? planId,
            'planned_trip_id': int.tryParse(plannedTripId) ?? plannedTripId,
            'pickup_stop_id': int.tryParse(startStopId) ?? startStopId,
            'dropoff_stop_id': int.tryParse(endStopId) ?? endStopId,
            'starts_at': startDate,
        };
        AllApis.lastRequestBody = bodyParams;

        if (kDebugMode) {
            debugPrint('[RoutePassQuote] request body = $bodyParams');
        }

        try {
            Response resp = await http.post(uri,
                headers: {
                    'Content-Type': 'application/json',
                    'Accept': 'application/json',
                    'Authorization': 'Bearer $token',
                },
                body: jsonEncode(bodyParams),
            ).timeout(Duration(seconds: Constant.timeOut));
            await _checkCommonError(resp);

            AllApis.lastStatusCode = resp.statusCode;
            AllApis.lastRawResponse = resp.body;

            if (kDebugMode) {
                debugPrint('[RoutePassQuote] statusCode = ${resp.statusCode}');
                debugPrint('[RoutePassQuote] response body = ${resp.body}');
            }

            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 || resp.statusCode == 201) {
                AllApis.lastQuoteError = '';
                var data = body;
                if (body is Map) {
                    data = body['quote'] ?? body['data'] ?? body;
                }
                final quote = SubscriptionQuote.fromJson(
                    data is Map ? Map<String, dynamic>.from(data) : {},
                    planId: planId,
                    success: body is Map ? (body['success'] as bool? ?? false) : false,
                );
                AllApis.lastParsedPrice = quote.price;
                if (kDebugMode) {
                    debugPrint('[RoutePassQuote] parsed price = ${quote.price}');
                }
                return quote;
            } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            } else {
                var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to calculate quote";
                AllApis.lastQuoteError = error.toString();
                throw Exception(error.toString());
            }
        } catch (e) {
            AllApis.lastQuoteError = e.toString();
            rethrow;
        }
    }

    Future<SubscriptionPass> purchaseSubscriptionPass({
        required String token,
        required String planId,
        required String plannedTripId,
        required String startStopId,
        required String endStopId,
        required String startDate,
        required String paymentMethod,
    }) async {
        final uri = getFullUrl('api/route-subscription-passes/purchase');
        final bodyParams = {
            'plan_id': int.tryParse(planId) ?? planId,
            'planned_trip_id': int.tryParse(plannedTripId) ?? plannedTripId,
            'pickup_stop_id': int.tryParse(startStopId) ?? startStopId,
            'dropoff_stop_id': int.tryParse(endStopId) ?? endStopId,
            'starts_at': startDate,
            'payment_method': paymentMethod,
        };
        if (kDebugMode) {
            debugPrint('[RoutePassPurchase] request body = ${jsonEncode(bodyParams)}');
        }
        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(bodyParams),
        ).timeout(Duration(seconds: Constant.timeOut));

        if (kDebugMode) {
            debugPrint('[RoutePassPurchase] raw response = ${resp.body}');
        }
        await _checkCommonError(resp);
        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            var data = body;
            if (body is Map) {
                data = body['pass'] ?? body['data'] ?? body;
            }
            final catalog = await ensureRouteNamesById(token);
            final pass = enrichPassFromCatalog(SubscriptionPass.fromJson(data), catalog);
            if (kDebugMode) {
                debugPrint('[RoutePassPurchase] extracted pass_id = ${pass.id}');
            }
            return pass;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to purchase pass";
            throw Exception(error.toString());
        }
    }

    Future<SubscriptionPass> paySubscriptionPassWithWallet(String token, String passId) async {
        final uri = getFullUrl('api/route-subscription-passes/$passId/pay-wallet');
        if (kDebugMode) {
            debugPrint('[RoutePassPayment] final pay-wallet url = $uri');
        }
        Response resp = await http.post(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));

        if (kDebugMode) {
            debugPrint('[RoutePassPayment] payment response = ${resp.body}');
        }
        await _checkCommonError(resp);
        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            var data = body;
            if (body is Map) {
                data = body['pass'] ?? body['data'] ?? body;
            }
            final catalog = await ensureRouteNamesById(token);
            return enrichPassFromCatalog(SubscriptionPass.fromJson(data), catalog);
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to pay with wallet";
            throw Exception(error.toString());
        }
    }

    Future<List<SubscriptionPass>> getMySubscriptionPasses(String token) async {
        final uri = getFullUrl('api/route-subscription-passes/my-passes');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            dynamic data;
            if (body is Map) {
                if (body['data'] is Map && body['data']['data'] is List) {
                    data = body['data']['data'];
                } else if (body['data'] is List) {
                    data = body['data'];
                } else if (body['passes'] is List) {
                    data = body['passes'];
                } else if (body['items'] is List) {
                    data = body['items'];
                } else {
                    final extracted = body['passes'] ?? body['data'] ?? body['items'] ?? body;
                    if (extracted is List) {
                        data = extracted;
                    }
                }
            } else if (body is List) {
                data = body;
            }

            if (data is List) {
                final catalog = await ensureRouteNamesById(token);
                return data.map((x) {
                  if (x is Map<String, dynamic>) {
                    return enrichPassFromCatalog(SubscriptionPass.fromJson(x), catalog);
                  } else if (x is Map) {
                    return enrichPassFromCatalog(
                      SubscriptionPass.fromJson(Map<String, dynamic>.from(x)),
                      catalog,
                    );
                  }
                  return SubscriptionPass.fromJson({});
                }).toList();
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch my passes";
            throw Exception(error.toString());
        }
    }

    Future<SubscriptionPass> getSubscriptionPassDetails(String token, String passId) async {
        final uri = getFullUrl('api/route-subscription-passes/my-passes/$passId');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            var data = body;
            if (body is Map) {
                data = body['pass'] ?? body['data'] ?? body;
            }
            final catalog = await ensureRouteNamesById(token);
            return enrichPassFromCatalog(SubscriptionPass.fromJson(data), catalog);
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch pass details";
            throw Exception(error.toString());
        }
    }

    Future<dynamic> bookTripWithPass({
        required String token,
        required String passId,
        required String plannedTripId,
        required String startStopId,
        required String endStopId,
    }) async {
        final uri = getFullUrl('api/route-subscription-passes/$passId/book-trip');
        final bodyParams = {
            'planned_trip_id': int.tryParse(plannedTripId) ?? plannedTripId,
            'pickup_stop_id': int.tryParse(startStopId) ?? startStopId,
            'dropoff_stop_id': int.tryParse(endStopId) ?? endStopId,
            'start_stop_id': int.tryParse(startStopId) ?? startStopId,
            'end_stop_id': int.tryParse(endStopId) ?? endStopId,
        };
        Response resp = await http.post(uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(bodyParams),
        ).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return body;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to book trip with pass";
            throw Exception(error.toString());
        }
    }

    Future<List<SubscriptionRoute>> getPassAvailableTrips(String token, String passId, {String? direction}) async {
        final uri = getFullUrl('api/route-subscription-passes/my-passes/$passId/available-trips',
            direction == null ? null : {'direction': direction});
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            var data = body;
            if (body is Map) {
                data = body['available_trips'] ?? body['trips'] ?? body['data'] ?? body['items'] ?? body;
            }
            if (data is List) {
                final catalog = await ensureRouteNamesById(token);
                return data
                    .map((x) => enrichRouteFromCatalog(SubscriptionRoute.fromJson(x), catalog))
                    .toList();
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch pass available trips";
            throw Exception(error.toString());
        }
    }

    Future<List<PrivateCarType>> getPrivateCarTypes(String token) async {
        final uri = getFullUrl('api/private-cars/types');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            dynamic data = body is Map ? (body['types'] ?? body['data'] ?? body) : body;
            if (data is List) {
                return data.map((x) {
                  if (x is Map<String, dynamic>) {
                    return PrivateCarType.fromJson(x);
                  } else if (x is Map) {
                    return PrivateCarType.fromJson(Map<String, dynamic>.from(x));
                  }
                  return PrivateCarType.fromJson({});
                }).toList();
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch car types";
            throw Exception(error.toString());
        }
    }

    Future<List<PrivateCar>> getPrivateCarsByType(String token, int carTypeId) async {
        final uri = getFullUrl('api/private-cars/cars/by-type/$carTypeId');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            dynamic data = body is Map ? (body['cars'] ?? body['data'] ?? body) : body;
            if (data is List) {
                return data.map((x) {
                  Map<String, dynamic> jsonMap;
                  if (x is Map<String, dynamic>) {
                    jsonMap = x;
                  } else if (x is Map) {
                    jsonMap = Map<String, dynamic>.from(x);
                  } else {
                    jsonMap = {};
                  }
                  final car = PrivateCar.fromJson(jsonMap);
                  debugPrint('PrivateCar ID: ${car.id}');
                  debugPrint('  - raw image field: ${jsonMap['image']}');
                  debugPrint('  - raw image_url field: ${jsonMap['image_url']}');
                  debugPrint('  - raw photo field: ${jsonMap['photo']}');
                  debugPrint('  - raw path field: ${jsonMap['path']}');
                  debugPrint('  - raw filename field: ${jsonMap['filename']}');
                  debugPrint('  - final resolvedImageUrl: ${car.resolvedImageUrl}');
                  return car;
                }).toList();
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch cars by type";
            throw Exception(error.toString());
        }
    }

    Future<bool> submitPrivateTripRequest(String token, Map<String, dynamic> payload) async {
        final uri = getFullUrl('api/private-cars/requests/trip');
        Response resp = await http.post(
            uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
        ).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return body['success'] == true;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"] ?? body["error"]) : "Failed to submit trip request";
            throw Exception(error.toString());
        }
    }

    Future<bool> submitPrivateCarContractRequest(String token, Map<String, dynamic> payload) async {
        final uri = getFullUrl('api/private-cars/requests/contract');
        Response resp = await http.post(
            uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
        ).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return body['success'] == true;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"] ?? body["error"]) : "Failed to submit contract request";
            throw Exception(error.toString());
        }
    }

    Future<List<PrivateCarRequest>> getMyPrivateCarRequests(String token) async {
        final uri = getFullUrl('api/private-cars/requests/my-requests');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            if (body is List) {
                return body.map((x) {
                  if (x is Map<String, dynamic>) {
                    return PrivateCarRequest.fromJson(x);
                  } else if (x is Map) {
                    return PrivateCarRequest.fromJson(Map<String, dynamic>.from(x));
                  }
                  return PrivateCarRequest.fromJson({});
                }).toList();
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch requests";
            throw Exception(error.toString());
        }
    }

    Future<PrivateCarRequest> getPrivateCarRequestDetails(String token, int id) async {
        final uri = getFullUrl('api/private-cars/requests/$id');
        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            if (body is Map<String, dynamic>) {
                return PrivateCarRequest.fromJson(body);
            } else if (body is Map) {
                return PrivateCarRequest.fromJson(Map<String, dynamic>.from(body));
            }
            throw Exception("Invalid details response format");
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["errors"] ?? body["message"]) : "Failed to fetch request details";
            throw Exception(error.toString());
        }
    }

    Future<Map<String, dynamic>> payPrivateCarRequest(String token, int id) async {
        final uri = getFullUrl('api/private-cars/requests/$id/pay');
        Response resp = await http.post(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut));
        await _checkCommonError(resp);

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            if (body is Map<String, dynamic>) {
                return body;
            } else if (body is Map) {
                return Map<String, dynamic>.from(body);
            }
            return {'success': true};
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body is Map ? (body["message"] ?? body["errors"]) : "Payment failed";
            throw Exception(error.toString());
        }
    }

    Future<DriverRatingStatus> getDriverRatingStatus(String token, int reservationId) async {
        final uri = getFullUrl('api/customer/reservations/$reservationId/driver-rating');

        Response resp = await http.get(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }).timeout(Duration(seconds: Constant.timeOut), onTimeout: () {
            throw Exception('Time out. Please try again later');
        }).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return DriverRatingStatus.fromJson(Map<String, dynamic>.from(body));
            } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            } else {
                var error = body is Map ? (body["message"] ?? body["errors"]) : "Failed to fetch rating status";
                throw Exception(error.toString());
            }
        } catch (e) {
            throw Exception(e.toString());
        }
    }

    Future<Map<String, dynamic>> rateDriver(String token, int reservationId, int rating, String? comment) async {
        final uri = getFullUrl('api/customer/rate-driver');
        final params = <String, dynamic>{
            'reservation_id': reservationId,
            'rating': rating,
        };
        if (comment != null && comment.trim().isNotEmpty) {
            params['comment'] = comment.trim();
        }


        Response resp = await http.post(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }, body: jsonEncode(params)).timeout(Duration(seconds: Constant.timeOut), onTimeout: () {
            throw Exception('Time out. Please try again later');
        }).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (body is Map<String, dynamic>) {
                return body;
            } else if (body is Map) {
                return Map<String, dynamic>.from(body);
            }
            throw Exception("Invalid response format");
        } catch (e) {
            throw Exception(e.toString());
        }
    }

    Future<Map<String, dynamic>> cancelReservation(String token, int reservationId, {String? reason}) async {
        final uri = getFullUrl('api/customer/reservations/$reservationId/cancel');
        final params = <String, dynamic>{};
        if (reason != null && reason.trim().isNotEmpty) {
            params['reason'] = reason.trim();
        }


        Response resp = await http.post(uri, headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
        }, body: jsonEncode(params)).timeout(Duration(seconds: Constant.timeOut), onTimeout: () {
            throw Exception('Time out. Please try again later');
        }).catchError((e) {
            throw Exception(e.toString());
        });
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 || resp.statusCode == 201) {
                if (body is Map<String, dynamic>) {
                    return body;
                } else if (body is Map) {
                    return Map<String, dynamic>.from(body);
                }
                return {'success': true, 'message': 'Reservation cancelled successfully'};
            } else {
                var errorMsg = body is Map ? (body['message'] ?? body['errors'] ?? 'Failed to cancel reservation') : 'Failed to cancel reservation';
                throw Exception(errorMsg.toString());
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<RefundEligibility> checkRefundEligibility(String token, dynamic bookingId) async {
        final uri = getFullUrl('api/customer/refund-requests/eligibility');
        final params = <String, dynamic>{
            'booking_id': bookingId,
        };

        Response resp = await http.post(
            uri,
            headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(params),
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () => throw Exception('Time out. Please try again later'),
        ).catchError((e) => throw Exception(e.toString()));
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                if (body is Map<String, dynamic>) {
                    return RefundEligibility.fromJson(body);
                } else if (body is Map) {
                    return RefundEligibility.fromJson(Map<String, dynamic>.from(body));
                }
                return RefundEligibility(
                    isEligible: false,
                    reason: 'Invalid response from server',
                    maxRefundableAmount: 0.0,
                    seatsCount: 0,
                    seats: [],
                );
            } else if (resp.statusCode == 422) {
                String? msg;
                if (body is Map) {
                    msg = body['message']?.toString();
                }
                return RefundEligibility(
                    isEligible: false,
                    reason: msg ?? 'الحجز غير مؤهل لطلب الاسترداد حالياً.',
                    maxRefundableAmount: 0.0,
                    seatsCount: 0,
                    seats: [],
                );
            } else {
                var errorMsg = body is Map ? (body['message'] ?? body['errors'] ?? 'Server error') : 'Server error';
                throw Exception(errorMsg.toString());
            }
        } catch (e) {
            if (e is Exception && e.toString().contains('Time out')) rethrow;
            if (e is Exception && !e.toString().contains('Exception:')) rethrow;
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<RefundRequest> submitRefundRequest(
        String token, {
        required dynamic bookingId,
        required String reason,
        List<File>? attachments,
    }) async {
        final uri = getFullUrl('api/customer/refund-requests');

        Response resp;
        if (attachments != null && attachments.isNotEmpty) {
            var multipartRequest = http.MultipartRequest('POST', uri);
            multipartRequest.headers.addAll({
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            });
            multipartRequest.fields['booking_id'] = bookingId.toString();
            multipartRequest.fields['reason'] = reason.trim();

            for (var file in attachments) {
                if (await file.exists()) {
                    var multipartFile = await http.MultipartFile.fromPath('attachments[]', file.path);
                    multipartRequest.files.add(multipartFile);
                }
            }

            var streamedResponse = await multipartRequest.send().timeout(
                Duration(seconds: Constant.timeOut * 2),
                onTimeout: () => throw Exception('Time out. Please try again later'),
            );
            resp = await http.Response.fromStream(streamedResponse);
            await _checkCommonError(resp);
        } else {
            final params = {
                'booking_id': bookingId,
                'reason': reason.trim(),
            };
            resp = await http.post(
                uri,
                headers: {
                    'Content-Type': 'application/json',
                    'Accept': 'application/json',
                    'Authorization': 'Bearer $token',
                },
                body: jsonEncode(params),
            ).timeout(
                Duration(seconds: Constant.timeOut),
                onTimeout: () => throw Exception('Time out. Please try again later'),
            ).catchError((e) => throw Exception(e.toString()));
            await _checkCommonError(resp);
        }

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 || resp.statusCode == 201) {
                var data = body is Map ? body['data'] : null;
                if (data is Map) {
                    return RefundRequest.fromJson(Map<String, dynamic>.from(data));
                }
                throw Exception('Invalid response structure');
            } else {
                var errorMsg = body is Map ? (body['message'] ?? body['errors'] ?? 'فشل تقديم طلب الاسترداد') : 'فشل تقديم طلب الاسترداد';
                throw Exception(errorMsg.toString());
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<List<RefundRequest>> getRefundRequests(String token) async {
        final uri = getFullUrl('api/customer/refund-requests');

        Response resp = await http.get(
            uri,
            headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () => throw Exception('Time out. Please try again later'),
        ).catchError((e) => throw Exception(e.toString()));
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                var data = body is Map ? body['data'] : null;
                if (data is List) {
                    return data
                        .whereType<Map>()
                        .map((i) => RefundRequest.fromJson(Map<String, dynamic>.from(i)))
                        .toList();
                }
                return [];
            } else {
                var errorMsg = body is Map ? (body['message'] ?? body['errors'] ?? 'Failed to load refund requests') : 'Failed to load refund requests';
                throw Exception(errorMsg.toString());
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<RefundRequest> getRefundRequestDetails(String token, int requestId) async {
        final uri = getFullUrl('api/customer/refund-requests/$requestId');

        Response resp = await http.get(
            uri,
            headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () => throw Exception('Time out. Please try again later'),
        ).catchError((e) => throw Exception(e.toString()));
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                var data = body is Map ? body['data'] : null;
                if (data is Map) {
                    return RefundRequest.fromJson(Map<String, dynamic>.from(data));
                }
                throw Exception('Invalid refund request details data');
            } else {
                var errorMsg = body is Map ? (body['message'] ?? body['errors'] ?? 'Failed to load refund request details') : 'Failed to load refund request details';
                throw Exception(errorMsg.toString());
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    //////////////////////////// Customer Support & Tickets (Phase 05) ////////////////////////////
    Future<Map<String, dynamic>> createCustomerTicket({
        required String token,
        required String category,
        required String subject,
        required String message,
        int? reservationId,
        int? refundRequestId,
        List<File>? attachments,
        double? customerLat,
        double? customerLng,
    }) async {
        final uri = getFullUrl('api/complaints/create');
        Response resp;

        if (attachments != null && attachments.isNotEmpty) {
            var multipartRequest = http.MultipartRequest('POST', uri);
            multipartRequest.headers.addAll({
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            });
            multipartRequest.fields['category'] = category;
            multipartRequest.fields['subject'] = subject;
            multipartRequest.fields['message'] = message;
            if (reservationId != null && reservationId > 0) {
                multipartRequest.fields['reservation_id'] = reservationId.toString();
            }
            if (refundRequestId != null && refundRequestId > 0) {
                multipartRequest.fields['refund_request_id'] = refundRequestId.toString();
            }
            if (customerLat != null) {
                multipartRequest.fields['customer_lat'] = customerLat.toString();
            }
            if (customerLng != null) {
                multipartRequest.fields['customer_lng'] = customerLng.toString();
            }

            for (var file in attachments) {
                if (await file.exists()) {
                    var multipartFile = await http.MultipartFile.fromPath('attachments[]', file.path);
                    multipartRequest.files.add(multipartFile);
                }
            }

            var streamedResponse = await multipartRequest.send().timeout(
                Duration(seconds: Constant.timeOut * 2),
                onTimeout: () => throw Exception('انتهت مهلة الاتصال. يرجى المحاولة لاحقاً.'),
            );
            resp = await http.Response.fromStream(streamedResponse);
            await _checkCommonError(resp);
        } else {
            final params = <String, dynamic>{
                'category': category,
                'subject': subject,
                'message': message,
            };
            if (reservationId != null && reservationId > 0) {
                params['reservation_id'] = reservationId;
            }
            if (refundRequestId != null && refundRequestId > 0) {
                params['refund_request_id'] = refundRequestId;
            }
            if (customerLat != null) {
                params['customer_lat'] = customerLat;
            }
            if (customerLng != null) {
                params['customer_lng'] = customerLng;
            }

            resp = await http.post(
                uri,
                headers: {
                    'Content-Type': 'application/json',
                    'Accept': 'application/json',
                    'Authorization': 'Bearer $token',
                },
                body: jsonEncode(params),
            ).timeout(
                Duration(seconds: Constant.timeOut),
                onTimeout: () => throw Exception('انتهت مهلة الاتصال. يرجى المحاولة لاحقاً.'),
            ).catchError((e) => throw Exception(e.toString()));
            await _checkCommonError(resp);
        }

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 || resp.statusCode == 201) {
                return Map<String, dynamic>.from(body);
            } else {
                var error = body["errors"] ?? body["message"] ?? 'فشل إرسال التذكرة.';
                throw Exception(error.toString());
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<Map<String, dynamic>> getCustomerTickets({
        required String token,
        String status = 'all',
        String? search,
        int page = 1,
    }) async {
        final params = <String, String>{
            'status': status,
            'page': page.toString(),
        };
        if (search != null && search.trim().isNotEmpty) {
            params['search'] = search.trim();
        }
        final uri = getFullUrl('api/complaints/my-tickets', params);

        Response resp = await http.get(
            uri,
            headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () => throw Exception('انتهت مهلة الاتصال.'),
        ).catchError((e) => throw Exception(e.toString()));
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return Map<String, dynamic>.from(body);
            } else {
                throw Exception(body['message'] ?? 'فشل تحميل التذاكر');
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<Map<String, dynamic>> getCustomerEligibleContext({required String token}) async {
        final uri = getFullUrl('api/complaints/eligible-context');

        Response resp = await http.get(
            uri,
            headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () => throw Exception('انتهت مهلة الاتصال.'),
        ).catchError((e) => throw Exception(e.toString()));
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return Map<String, dynamic>.from(body['data'] ?? {});
            } else {
                throw Exception(body['message'] ?? 'فشل تحميل البيانات');
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<Map<String, dynamic>> getCustomerTicketDetail({
        required String token,
        required int ticketId,
    }) async {
        final uri = getFullUrl('api/complaints/tickets/$ticketId');

        Response resp = await http.get(
            uri,
            headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            },
        ).timeout(
            Duration(seconds: Constant.timeOut),
            onTimeout: () => throw Exception('انتهت مهلة الاتصال.'),
        ).catchError((e) => throw Exception(e.toString()));
        await _checkCommonError(resp);

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return Map<String, dynamic>.from(body['data'] ?? {});
            } else {
                throw Exception(body['message'] ?? 'فشل تحميل تفاصيل التذكرة');
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }

    Future<Map<String, dynamic>> replyCustomerTicket({
        required String token,
        required int ticketId,
        required String message,
        List<File>? attachments,
    }) async {
        final uri = getFullUrl('api/complaints/tickets/$ticketId/reply');
        Response resp;

        if (attachments != null && attachments.isNotEmpty) {
            var multipartRequest = http.MultipartRequest('POST', uri);
            multipartRequest.headers.addAll({
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
            });
            multipartRequest.fields['message'] = message;

            for (var file in attachments) {
                if (await file.exists()) {
                    var multipartFile = await http.MultipartFile.fromPath('attachments[]', file.path);
                    multipartRequest.files.add(multipartFile);
                }
            }

            var streamedResponse = await multipartRequest.send().timeout(
                Duration(seconds: Constant.timeOut * 2),
                onTimeout: () => throw Exception('انتهت مهلة الاتصال.'),
            );
            resp = await http.Response.fromStream(streamedResponse);
            await _checkCommonError(resp);
        } else {
            resp = await http.post(
                uri,
                headers: {
                    'Content-Type': 'application/json',
                    'Accept': 'application/json',
                    'Authorization': 'Bearer $token',
                },
                body: jsonEncode({'message': message}),
            ).timeout(
                Duration(seconds: Constant.timeOut),
                onTimeout: () => throw Exception('انتهت مهلة الاتصال.'),
            ).catchError((e) => throw Exception(e.toString()));
            await _checkCommonError(resp);
        }

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return Map<String, dynamic>.from(body['data'] ?? {});
            } else {
                throw Exception(body['message'] ?? 'فشل إرسال الرد');
            }
        } catch (e) {
            throw Exception(e.toString().replaceAll('Exception: ', ''));
        }
    }
/// ********************************************************************
}
