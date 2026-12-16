

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:beepgo_customer/connection/response/trip_search_v2_response.dart';
import 'package:beepgo_customer/model/route_details.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/response/auth_response.dart';
import 'package:beepgo_customer/connection/response/prepare_booking_response.dart';
import 'package:beepgo_customer/connection/utils.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/device.dart';
import 'package:beepgo_customer/model/driver_rating_status.dart';
import 'package:beepgo_customer/model/loading_state.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/model/private_car_type.dart';
import 'package:beepgo_customer/model/private_car.dart';
import 'package:beepgo_customer/model/private_car_request.dart';
import 'package:beepgo_customer/model/refund_request.dart';
import 'package:beepgo_customer/model/customer_ticket.dart';
import 'package:beepgo_customer/model/my_notification.dart';
import 'package:beepgo_customer/model/push_notification.dart';
import 'package:beepgo_customer/model/setting.dart';
import 'package:beepgo_customer/model/trip.dart';
import 'package:beepgo_customer/model/user.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/auth.dart';
import 'package:beepgo_customer/utils/twitter_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import '../gui/screens/reservations_screen.dart';
import '../model/payment_info.dart';
import '../model/place.dart';
import '../model/reservation.dart';
import '../model/route_info.dart';
import '../model/seat.dart';
import '../model/stop.dart';
import '../utils/config.dart';

class MapData{
  LatLng? _latLng;
  String? _address;
  String? _displayName;

  LatLng? get currentLatLng => _latLng;
  String? get currentAddress => _address;
  String? get currentDisplayName => _displayName;


  set currentLatLng(LatLng? latLng) {
    _latLng = latLng;
  }

  set currentAddress(String? address) {
    _address = address;
  }

  set currentDisplayName(String? displayName) {
    _displayName = displayName;
  }

  void clear() {
    _latLng = null;
    _address = null;
    _displayName = null;
  }
}

class ThisApplicationViewModel extends ChangeNotifier {
  final AllApis _apiService = serviceLocator<AllApis>();

  // Subscription Pass properties
  List<SubscriptionRoute> subscriptionRoutes = [];
  List<SubscriptionPlan> subscriptionPlans = [];
  SubscriptionQuote? subscriptionQuote;
  List<SubscriptionPass> mySubscriptionPasses = [];

  // Private Car Booking properties
  List<PrivateCarType> privateCarTypes = [];
  List<PrivateCar> privateCars = [];
  LoadingState privateCarTypesLoadingState = LoadingState();
  LoadingState privateCarsLoadingState = LoadingState();

  // Private Car Requests
  List<PrivateCarRequest> privateCarRequests = [];
  LoadingState privateCarRequestsLoadingState = LoadingState();
  LoadingState privateCarRequestDetailsLoadingState = LoadingState();
  LoadingState payPrivateCarRequestLoadingState = LoadingState();

  LoadingState subscriptionRoutesLoadingState = LoadingState();
  LoadingState subscriptionPlansLoadingState = LoadingState();
  LoadingState subscriptionQuoteLoadingState = LoadingState();
  LoadingState purchaseSubscriptionLoadingState = LoadingState();
  LoadingState myPassesLoadingState = LoadingState();
  LoadingState passAvailableTripsLoadingState = LoadingState();
  LoadingState bookTripWithPassLoadingState = LoadingState();

  late String firebaseToken;

  MapData? mapData;
  int nameTextFeildMaxLength = 30;
  GoogleMapController? mapController;

  var showAds = true;
  void setCurrentMapAddress(String? address) { // this is the function that is called when the address is changed
    mapData?.currentAddress = address;
    notifyListeners();
  }

  void setCurrentMapDisplayName(String? displayName) {
    mapData?.currentDisplayName = displayName;
    notifyListeners();
  }

  void setCurrentMapLatLng(LatLng? latLng) { // When the latlng is changed this function is called
    mapData?.currentLatLng = latLng;
    notifyListeners();
  }

  /////////////////////////////////////////////Auth///////////////////////////

  Auth auth = serviceLocator<Auth>();
  bool? isLoggedIn;
  String? apiToken;
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _apiTokenKey = 'apiToken';
  DbUser? currentUser;



  IO.Socket? _trackingSocket;
  String? _trackingChannel;
  bool echoConnected = false;
  double? busLat, busLng;
  DateTime? lastSocketPositionAt;

  void _clearSocketPosition() {
    busLat = null;
    busLng = null;
    lastSocketPositionAt = null;
  }

  void leaveChannel(String? channelId) {
    if (channelId == null || channelId != _trackingChannel) return;
    final client = _trackingSocket;
    _trackingSocket = null;
    _trackingChannel = null;
    echoConnected = false;
    _clearSocketPosition();
    client?.dispose();
  }

  void listenToEcho(String? channelId, String eventName) {
    if (!Config.liveSocketEnabled || channelId == null || apiToken == null) return;
    if (channelId == _trackingChannel) return;
    leaveChannel(_trackingChannel);

    // Echo's Socket.IO wire format, with the current bearer read on every connect.
    final client = IO.io(
      '${Config.socketUrl}:${Config.socketPort}',
      IO.OptionBuilder()
          .enableForceNew()
          .disableAutoConnect()
          .setTransports(['websocket'])
          .setReconnectionAttempts(5)
          .setReconnectionDelay(1000)
          .build(),
    );
    _trackingSocket = client;
    _trackingChannel = channelId;
    final privateChannel = 'private-$channelId';
    String? connectedToken;
    bool isCurrent() => identical(_trackingSocket, client);

    client.on('connect', (_) {
      if (!isCurrent()) return;
      final token = apiToken;
      if (token == null || token.isEmpty) {
        leaveChannel(channelId);
        return;
      }
      connectedToken = token;
      echoConnected = true;
      _clearSocketPosition();
      client.emit('subscribe', {
        'channel': privateChannel,
        'auth': {
          'headers': {'Authorization': 'Bearer $token'},
        },
      });
    });

    client.on('disconnect', (_) {
      if (!isCurrent()) return;
      echoConnected = false;
      _clearSocketPosition();
      notifyListeners();
    });

    client.on('subscription_error', (_) {
      if (!isCurrent()) return;
      _clearSocketPosition();
      notifyListeners();
    });

    client.on('App\\Events\\$eventName', (message) {
      if (!isCurrent() || connectedToken == null || connectedToken != apiToken ||
          message is! List || message.length != 2 || message[0] != privateChannel) {
        return;
      }
      final envelope = message[1];
      final data = envelope is Map ? envelope['data'] : null;
      if (data is! Map) return;
      final lat = data['lat'];
      final lng = data['lng'];
      if (lat is! num || lng is! num) return;

      busLat = lat.toDouble();
      busLng = lng.toDouble();
      lastSocketPositionAt = DateTime.now();
      notifyListeners();
    });

    client.connect();
  }

  int? trackedReservationId;
  int _quietRefreshSeq = 0;
  bool _quietRefreshInFlight = false;

  Future<void> refreshReservationDetailsQuietly(int id) async {
    final token = apiToken;
    if (token == null) return;
    if (_quietRefreshInFlight || trackedReservationId != id) return;
    _quietRefreshInFlight = true;
    final currentSeq = ++_quietRefreshSeq;
    try {
      final resp = await _apiService.getReservationDetails(token, id);
      if (trackedReservationId == id && apiToken == token && resp.id == id && _quietRefreshSeq == currentSeq) {
        reservationDetails = resp;
        reservationDetailsLoadingState.setError(null);
        notifyListeners();
      }
    } catch (error) {
      if (trackedReservationId != id || apiToken != token || _quietRefreshSeq != currentSeq) return;
      final message = error.toString().toLowerCase();
      final unauthenticated = message.contains('unauthenticated');
      if (unauthenticated || message.contains('not found')) {
        reservationDetails = null;
        reservationDetailsLoadingState
          ..setError(1)
          ..failState = unauthenticated ? FailState.UNAUTHENTICATED : FailState.GENERAL
          ..error = message;
        notifyListeners();
      }
    } finally {
      _quietRefreshInFlight = false;
    }
  }


  LoadingState? signInLoadingState = LoadingState();
  LoadingState? signOutLoadingState = LoadingState();
  LoadingState? signUpLoadingState = LoadingState();

  Future<void> initPlatformState() async { // Initialize the platform state
    final DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        deviceData = _readAndroidBuildData(await deviceInfoPlugin.androidInfo);
      } else if (Platform.isIOS) {
        deviceData = _readIosDeviceInfo(await deviceInfoPlugin.iosInfo);
      }
    } on PlatformException {
      deviceData = <String, dynamic>{
        'Error:': 'Failed to get platform version.'
      };
    }
  }

  Map<String, dynamic> _readAndroidBuildData(AndroidDeviceInfo build) { // Gets the android device info and build data
    return <String, dynamic>{
      'version.securityPatch': build.version.securityPatch,
      'version.sdkInt': build.version.sdkInt,
      'version.release': build.version.release,
      'version.previewSdkInt': build.version.previewSdkInt,
      'version.incremental': build.version.incremental,
      'version.codename': build.version.codename,
      'version.baseOS': build.version.baseOS,
      'board': build.board,
      'bootloader': build.bootloader,
      'brand': build.brand,
      'device': build.device,
      'display': build.display,
      'fingerprint': build.fingerprint,
      'hardware': build.hardware,
      'host': build.host,
      'id': build.id,
      'manufacturer': build.manufacturer,
      'model': build.model,
      'product': build.product,
      'supported32BitAbis': build.supported32BitAbis,
      'supported64BitAbis': build.supported64BitAbis,
      'supportedAbis': build.supportedAbis,
      'tags': build.tags,
      'type': build.type,
      'isPhysicalDevice': build.isPhysicalDevice,
      'androidId': build.id,
      'systemFeatures': build.systemFeatures,
    };
  }

  Map<String, dynamic> _readIosDeviceInfo(IosDeviceInfo data) { // Gets the ios device info and build data
    return <String, dynamic>{
      'name': data.name,
      'systemName': data.systemName,
      'systemVersion': data.systemVersion,
      'model': data.model,
      'localizedModel': data.localizedModel,
      'identifierForVendor': data.identifierForVendor,
      'isPhysicalDevice': data.isPhysicalDevice,
      'utsname.sysname:': data.utsname.sysname,
      'utsname.nodename:': data.utsname.nodename,
      'utsname.release:': data.utsname.release,
      'utsname.version:': data.utsname.version,
      'utsname.machine:': data.utsname.machine,
    };
  }

  //set OTP required
  Future<void> setOtpRequired(bool otpRequired) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('otpRequired', otpRequired);
  }

  Future<void> isUserLoggedIn() async { // Checks if the user is logged in
    await getCurrentUser();
    String? t = await getApiToken();
    bool isUserLoggedIn = (t != null);
    if(isUserLoggedIn == true) {
      try {
        AuthResponse? resp = await _apiService.verifyUser(
            apiToken!, deviceData["model"]);
        if (resp == null) {
          signOut();
        }
        else {
          currentUser = resp.user;
          settings ??= Setting();
          settings = resp.settings;
          if (currentUser?.role != 1) {
            signOut();
          }
        }
      }
      catch (e) {
        if (kDebugMode) {
          print(e);
        }
        signOut();
      }
    }
    //check if otp is required
    bool? otpRequired = settings?.otpRequired ?? false;
    if(otpRequired == false) {
      isLoggedIn = isUserLoggedIn;
    }
    notifyListeners();
  }

  Future<String?> getApiToken() async { // Gets the api token from secure storage (migrating from shared preferences if needed)
    if (apiToken == null) {
      apiToken = await _secureStorage.read(key: _apiTokenKey);
      if (apiToken == null || apiToken!.isEmpty) {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        String? legacyToken = prefs.getString(_apiTokenKey);
        if (legacyToken != null && legacyToken.isNotEmpty) {
          await _secureStorage.write(key: _apiTokenKey, value: legacyToken);
          await prefs.remove(_apiTokenKey);
          apiToken = legacyToken;
        }
      }
    }
    if (kDebugMode) {
      print(apiToken);
    }
    return apiToken;
  }

  Future<DbUser?> getCurrentUser() async { // Gets the current user from the shared preferences
    if (currentUser == null) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? currentUserString = prefs.getString('currentUser');

      if (currentUserString == null) return null;

      dynamic currentUserDynamic = jsonDecode(currentUserString);
      currentUser = DbUser.fromJson(currentUserDynamic);
    }
    return currentUser;
  }

  Future<String?> signOut() async { // Signs out the user
    signOutLoadingState?.setLoadingStatus(ScreenState.LOADING, this);
    try {
      await auth.signOut();
    } catch (e) {
      if (kDebugMode) {
        print("Firebase auth sign out error (proceeding with local cleanup): $e");
      }
    } finally {
      clearAllUserData();

      apiToken = null;
      currentUser = null;
      isLoggedIn = false;

      try {
        await _secureStorage.delete(key: _apiTokenKey);
      } catch (e) {
        if (kDebugMode) {
          print("Secure storage removal error during sign out: $e");
        }
      }

      try {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.remove(_apiTokenKey);
        await prefs.remove('currentUser');
        await prefs.remove('otpRequired');
      } catch (e) {
        if (kDebugMode) {
          print("Preferences removal error during sign out: $e");
        }
      }

      signOutLoadingState?.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    }
    return null;
  }

  Future<void> authWithOurServer(String? name, String token, bool signIn,
      {String? phone, String? phoneVerificationToken}) async { // Authenticates with our server
    AuthResponse? authResponse;
    if (signIn) {
      signInLoadingState?.setError(null);
      authResponse = await _apiService
          .loginViaToken(token, deviceData["model"], firebaseToken)
          .catchError((e) async {
        if (e is AccountPendingDeletionException) {
          try {
            await auth.signOut();
          } catch (_) {}
        }
        await onError(e, signInLoadingState!);
        signInLoadingState?.setLoadingStatus(ScreenState.FINISH, this);
        return null;
      });
      if (authResponse != null) {
        currentUser = authResponse.user;
        //check if user is customer
        if (currentUser?.role != 1) {
          await signOut();
          signInLoadingState?.setError(1);
          signInLoadingState?.error = "You are not a customer";
          signInLoadingState?.setLoadingStatus(ScreenState.FINISH, this);
          return;
        }
        apiToken = authResponse.token;
        // settings = authResponse.settings;
        getPaymentsEndpoint();
        getReservationsEndpoint();
        getFavoritesEndpoint();
        getNotificationsEndpoint();
      }
    } else {
      //sign up
      signUpLoadingState?.setError(null);
      authResponse = await _apiService
          .createUser(name!, token, deviceData["model"], firebaseToken,
              phone: phone, phoneVerificationToken: phoneVerificationToken)
          .catchError((e) async {
        await onError(e, signUpLoadingState!);
        return null;
      });
      if (authResponse != null) {
        currentUser = authResponse.user;
        apiToken = authResponse.token;
        getPaymentsEndpoint();
        getReservationsEndpoint();
        getFavoritesEndpoint();
        // settings = authResponse.settings;
      }
    }

    if (apiToken != null && currentUser != null) {
      //save token to secure storage and non-sensitive data to shared pref
      await _secureStorage.write(key: _apiTokenKey, value: apiToken!);
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_apiTokenKey);
      //check if otp is required
      if (authResponse != null && authResponse.settings != null) {
        settings ??= Setting();
        settings = authResponse.settings;
        if (settings?.otpRequired == true) {
          await setOtpRequired(true);
        }
        else {
          await setOtpRequired(false);
        }
      }
      String currentUserString = jsonEncode(currentUser?.toJson());
      await prefs.setString('currentUser', currentUserString);
      signInLoadingState?.setError(null);
    }

    if (authResponse != null &&
        authResponse.userNotifications != null &&
        authResponse.userNotifications!.isNotEmpty) {
      notificationsList.clear();
      notificationsList.addAll(authResponse.userNotifications as Iterable<MyNotification>);
      notifyListeners();
    }
  }

  void clearAllUserData() {
    refundRequests.clear();
    bookingEligibilityCache.clear();
    notificationsList.clear();
    unseenNotificationsCount = 0;
    //favoritePlaces
    // add two dummy favoritePlaces
    favoritePlaces?.clear();
    favoritePlaces?.add(Place(
        name: "Home",
        address: "Home Address",
        latitude: 0,
        longitude: 0,
        type: 1));
    favoritePlaces?.add(Place(
        name: "Work",
        address: "Work Address",
        latitude: 0,
        longitude: 0,
        type: 2));

    activeReservations.clear();
    pastReservations.clear();
    mySubscriptionPasses.clear();
    payments.clear();
    ratingStatuses.clear();
    dismissedRatingPrompts.clear();
    recentPlaces?.clear();
    devices.clear();
    customerTickets.clear();
    customerTicketsTotal = 0;
    selectedTicketDetail = null;
    eligibleReservations.clear();
    eligibleRefundRequests.clear();
  }
  LoadingState resetPasswordLoadingState = LoadingState();

  void resetPassword(String email, BuildContext context) { //Forgot password
    resetPasswordLoadingState.setError(null);
    resetPasswordLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    auth.sendPasswordResetEmail(email).then((value) {
      resetPasswordLoadingState.setError(null);
      Fluttertoast.showToast(
          msg:
          'Password reset link sent to your email successfully.',
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: AppTheme.normalGrey,
          textColor: Colors.white);

      Future.delayed(const Duration(milliseconds: 50), () {
        Navigator.pop(context);
      });
    }).catchError((e) async {
      await onError(e, resetPasswordLoadingState);
    }).whenComplete(() {
      resetPasswordLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    });
  }

  Future<String?> signIn(String? email, String? password) async { // Signs in the user using email and password
    signInLoadingState?.setError(null);
    apiToken = null;
    signInLoadingState?.setLoadingStatus(ScreenState.LOADING, this);
    String? token;
    try {
      token = await auth.signIn(email!, password!);
    } on FirebaseAuthException catch (e) {
      signInLoadingState?.setLoadingStatus(ScreenState.FINISH, this);
      final localizedMessage = await Auth.mapFirebaseAuthError(e);
      await onError(AuthFailureException(e.code, localizedMessage), signInLoadingState!);
      return null;
    } catch (e) {
      signInLoadingState?.setLoadingStatus(ScreenState.FINISH, this);
      await onError(e, signInLoadingState!);
      return null;
    }
    if (token != null) {
      await authWithOurServer(null, token, true);
    }
    await isUserLoggedIn();
    return apiToken;
  }

  LoadingState sendPhoneOtpLoadingState = LoadingState();
  LoadingState verifyPhoneOtpLoadingState = LoadingState();

  Future<Map<String, dynamic>?> sendPhoneOtp(String phone) async {
    sendPhoneOtpLoadingState.setError(null);
    sendPhoneOtpLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      final result = await _apiService.sendCustomerPhoneOtp(phone);
      sendPhoneOtpLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      return result;
    } catch (e) {
      sendPhoneOtpLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      await onError(e, sendPhoneOtpLoadingState);
      return null;
    }
  }

  Future<Map<String, dynamic>?> verifyPhoneOtp(String phone, String otp) async {
    verifyPhoneOtpLoadingState.setError(null);
    verifyPhoneOtpLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      final result = await _apiService.verifyCustomerPhoneOtp(phone, otp);
      verifyPhoneOtpLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      return result;
    } catch (e) {
      verifyPhoneOtpLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      await onError(e, verifyPhoneOtpLoadingState);
      return null;
    }
  }

  Future<String?> signUp(String? name, String? email, String? password,
      {String? phone, String? phoneVerificationToken}) async { // Signs up the user using email and password
    signUpLoadingState?.setError(null);
    apiToken = null;
    signUpLoadingState?.setLoadingStatus(ScreenState.LOADING, this);
    String? token = await auth.createUser(email, password).catchError((e) async {
      signUpLoadingState?.setLoadingStatus(ScreenState.FINISH, this);
      await onError(e, signUpLoadingState!);
      return null;
    });
    if (token != null) {
      await authWithOurServer(name, token, false,
          phone: phone, phoneVerificationToken: phoneVerificationToken);
    }
    await isUserLoggedIn();
    return apiToken;
  }

  Future<String?> authWithFacebook(bool signIn) async { // Authenticates with facebook
    signIn
        ? signInLoadingState?.setError(null)
        : signUpLoadingState?.setError(null);
    apiToken = null;
    signIn
        ? signInLoadingState?.setLoadingStatus(ScreenState.LOADING, this)
        : signUpLoadingState?.setLoadingStatus(ScreenState.LOADING, this);

    UserCredential? userCredential =
        await auth.signInWithFacebook().catchError((e) async {
      await onError(e, signIn ? signInLoadingState! : signUpLoadingState!);
      return null;
    });
    if (userCredential != null) {
      String? token = await userCredential.user?.getIdToken(true);
      await authWithOurServer(
          userCredential.additionalUserInfo!.profile!["name"], token!, signIn);
    }
    await isUserLoggedIn();
    if (apiToken != null) {
      if (kDebugMode) {
        print("apiToken: ${apiToken!}");
      }
    }
    return apiToken;
  }

  Future<String?> authWithTwitter(bool signIn) async { // Authenticates with twitter
    signIn
        ? signInLoadingState?.setError(null)
        : signUpLoadingState?.setError(null);
    apiToken = null;
    signIn
        ? signInLoadingState?.setLoadingStatus(ScreenState.LOADING, this)
        : signUpLoadingState?.setLoadingStatus(ScreenState.LOADING, this);
    UserCredential? userCredential =
        await signInWithTwitter().catchError((e) async {
      await onError(e, signIn ? signInLoadingState! : signUpLoadingState!);
      return null;
    });
    if (userCredential != null) {
      String? token = await userCredential.user?.getIdToken(true);
      await authWithOurServer(
          userCredential.additionalUserInfo?.profile!["name"], token!, signIn);
    }
    await isUserLoggedIn();
    if (apiToken != null)
      {if (kDebugMode) {
        print("apiToken: ${apiToken!}");
      }}
    return apiToken;
  }

  /// Generates a cryptographically secure random nonce, to be included in a
  /// credential request.
  String generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)])
        .join();
  }

  /// Returns the sha256 hash of [input] in hex notation.
  String sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<UserCredential?> signInWithApple() async { // Authenticates with apple (firebase function)
    // To prevent replay attacks with the credential returned from Apple, we
    // include a nonce in the credential request. When signing in with
    // Firebase, the nonce in the id token returned by Apple, is expected to
    // match the sha256 hash of `rawNonce`.
    final rawNonce = generateNonce();
    final nonce = sha256ofString(rawNonce);

    // Request credential for the currently signed in Apple account.
    final appleCredential = await SignInWithApple.getAppleIDCredential(
      scopes: [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: nonce,
    );

    // Create an `OAuthCredential` from the credential returned by Apple.
    final oauthCredential = OAuthProvider("apple.com").credential(
      idToken: appleCredential.identityToken,
      rawNonce: rawNonce,
    );

    // Sign in the user with Firebase. If the nonce we generated earlier does
    // not match the nonce in `appleCredential.identityToken`, sign in will fail.
    return await FirebaseAuth.instance.signInWithCredential(oauthCredential);
  }

  Future<String?> authWithApple(bool signIn) async {
    // Authenticates with apple
    signIn
        ? signInLoadingState?.setError(null)
        : signUpLoadingState?.setError(null);
    apiToken = null;
    signIn
        ? signInLoadingState?.setLoadingStatus(ScreenState.LOADING, this)
        : signUpLoadingState?.setLoadingStatus(ScreenState.LOADING, this);
    UserCredential? userCredential =
    await signInWithApple().catchError((e) async {
      await onError(e, signIn ? signInLoadingState! : signUpLoadingState!);
      return null;
    });
    if (userCredential != null) {
      String? token = await userCredential.user?.getIdToken(true);
      String name = "";
      if (userCredential.additionalUserInfo?.profile!["name"] != null) {
        name = userCredential.additionalUserInfo?.profile!["name"];
      } else {
        String email = userCredential.additionalUserInfo?.profile!["email"];
        final startIndex = email.indexOf('@');
        name = email.substring(0, startIndex);
      }
      await authWithOurServer(name, token!, signIn);
      await isUserLoggedIn();
      if (apiToken != null) {
        if (kDebugMode) {
          print("apiToken: ${apiToken!}");
        }
      }
      return apiToken;
    }
    else {
      return null;
    }
  }

  Future<String?> authWithGoogle(bool signIn) async { // Authenticates with google
    signIn
        ? signInLoadingState?.setError(null)
        : signUpLoadingState?.setError(null);
    apiToken = null;
    signIn
        ? signInLoadingState?.setLoadingStatus(ScreenState.LOADING, this)
        : signUpLoadingState?.setLoadingStatus(ScreenState.LOADING, this);
    UserCredential? userCredential =
        await auth.signInWithGoogle().catchError((e) async {
      await onError(e, signIn ? signInLoadingState! : signUpLoadingState!);
      return null;
    });
    if (userCredential != null) {
      String? token = await userCredential.user?.getIdToken(true);
      await authWithOurServer(
          userCredential.additionalUserInfo?.profile!["name"], token!, signIn);
    }
    await isUserLoggedIn();
    if (apiToken != null) {if (kDebugMode) {
      print("apiToken: ${apiToken!}");
    }}
    return apiToken;
  }

  /////////////////////////////////////////////Devices///////////////////////////

  Map<String, dynamic> deviceData = <String, dynamic>{};

  List<Device> devices = [];
  LoadingState devicesLoadingState = LoadingState();

  LoadingState deviceDeletingState = LoadingState();
  int? deviceDeletingIdx;

  void getDevicesEndpoint() { // Gets all devices from the server
    print("Api token in getDevices: $apiToken");
    if (apiToken == null) return;
    callEndpoint(_apiService.getAllDevices(apiToken!), devicesLoadingState, this,
        (resp) {
      devices = resp.items;
      for (int i = 0; i < devices.length; i++) {
        if (devices[i].name == deviceData["model"]) {
          Device tmp = devices[0];
          devices[0] = devices[i];
          devices[i] = tmp;
          break;
        }
      }
      devicesLoadingState.setError(null);
    });
  }

  void deleteDeviceEndpoint(int idx, int id) { //Deauthenticates a device
    if (apiToken == null) return;
    deviceDeletingIdx = idx;
    callEndpoint(_apiService.deleteDevices(apiToken!, id),
        deviceDeletingState, this, (_) {
      deviceDeletingState.setError(null);
      devices.removeAt(idx);
      notifyListeners();
    });
  }



  //////////////////////////// Complaints //////////////////////////////////////
  LoadingState createComplaintLoadingState = LoadingState();

  //////////////////////////// Customer Support & Tickets (Phase 05) ////////////////////////////
  List<CustomerTicketSummary> customerTickets = [];
  int customerTicketsTotal = 0;
  LoadingState customerTicketsLoadingState = LoadingState();

  CustomerTicketDetail? selectedTicketDetail;
  LoadingState ticketDetailLoadingState = LoadingState();
  LoadingState ticketReplyLoadingState = LoadingState();
  LoadingState createTicketLoadingState = LoadingState();

  List<EligibleReservation> eligibleReservations = [];
  List<EligibleRefundRequest> eligibleRefundRequests = [];
  List<TicketCategoryInfo> ticketCategories = [];
  LoadingState eligibleContextLoadingState = LoadingState();

  Future<void> loadCustomerTickets({String status = 'all', String? search, int page = 1}) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return;
    customerTicketsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      var res = await _apiService.getCustomerTickets(token: apiToken!, status: status, search: search, page: page);
      var listRaw = res['data'];
      List<CustomerTicketSummary> parsed = [];
      if (listRaw is List) {
        parsed = listRaw
            .whereType<Map>()
            .map((item) => CustomerTicketSummary.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
      customerTickets = parsed;
      customerTicketsTotal = res['pagination']?['total'] ?? parsed.length;
      customerTicketsLoadingState.setError(null);
      customerTicketsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    } catch (e) {
      customerTicketsLoadingState.error = e.toString().replaceAll('Exception: ', '');
      customerTicketsLoadingState.setError(1);
      customerTicketsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    }
  }

  Future<void> loadEligibleContext() async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return;
    eligibleContextLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      var data = await _apiService.getCustomerEligibleContext(token: apiToken!);
      var resRaw = data['reservations'];
      var refRaw = data['refund_requests'];
      var catRaw = data['categories'];

      List<EligibleReservation> parsedRes = [];
      if (resRaw is List) {
        parsedRes = resRaw
            .whereType<Map>()
            .map((r) => EligibleReservation.fromJson(Map<String, dynamic>.from(r)))
            .toList();
      }

      List<EligibleRefundRequest> parsedRef = [];
      if (refRaw is List) {
        parsedRef = refRaw
            .whereType<Map>()
            .map((rf) => EligibleRefundRequest.fromJson(Map<String, dynamic>.from(rf)))
            .toList();
      }

      List<TicketCategoryInfo> parsedCat = [];
      if (catRaw is List) {
        parsedCat = catRaw
            .whereType<Map>()
            .map((c) => TicketCategoryInfo.fromJson(Map<String, dynamic>.from(c)))
            .toList();
      }

      eligibleReservations = parsedRes;
      eligibleRefundRequests = parsedRef;
      ticketCategories = parsedCat;

      eligibleContextLoadingState.setError(null);
      eligibleContextLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    } catch (e) {
      eligibleContextLoadingState.error = e.toString().replaceAll('Exception: ', '');
      eligibleContextLoadingState.setError(1);
      eligibleContextLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    }
  }

  Future<void> loadTicketDetail(int ticketId) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return;
    ticketDetailLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      var data = await _apiService.getCustomerTicketDetail(token: apiToken!, ticketId: ticketId);
      selectedTicketDetail = CustomerTicketDetail.fromJson(data);
      ticketDetailLoadingState.setError(null);
      ticketDetailLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    } catch (e) {
      ticketDetailLoadingState.error = e.toString().replaceAll('Exception: ', '');
      ticketDetailLoadingState.setError(1);
      ticketDetailLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
    }
  }

  Future<bool> sendTicketReply({
    required int ticketId,
    required String message,
    List<File>? attachments,
    Function(String)? onError,
  }) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return false;
    ticketReplyLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      var data = await _apiService.replyCustomerTicket(
        token: apiToken!,
        ticketId: ticketId,
        message: message,
        attachments: attachments,
      );
      selectedTicketDetail = CustomerTicketDetail.fromJson(data);
      ticketReplyLoadingState.setError(null);
      ticketReplyLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
      return true;
    } catch (e) {
      String msg = e.toString().replaceAll('Exception: ', '');
      ticketReplyLoadingState.error = msg;
      ticketReplyLoadingState.setError(1);
      ticketReplyLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
      if (onError != null) onError(msg);
      return false;
    }
  }

  Future<Map<String, dynamic>?> submitNewCustomerTicket({
    required String category,
    required String subject,
    required String message,
    int? reservationId,
    int? refundRequestId,
    List<File>? attachments,
    double? customerLat,
    double? customerLng,
    Function(String)? onError,
  }) async {
    if (apiToken == null) return null;
    createTicketLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      var res = await _apiService.createCustomerTicket(
        token: apiToken!,
        category: category,
        subject: subject,
        message: message,
        reservationId: reservationId,
        refundRequestId: refundRequestId,
        attachments: attachments,
        customerLat: customerLat,
        customerLng: customerLng,
      );
      createTicketLoadingState.setError(null);
      createTicketLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      return res;
    } catch (e) {
      String msg = e.toString().replaceAll('Exception: ', '');
      createTicketLoadingState.error = msg;
      createTicketLoadingState.setError(1);
      createTicketLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      if (onError != null) onError(msg);
      return null;
    }
  }

  ////////////////////////////Stops//////////////////////////////////////
  LoadingState stopsLoadingState = LoadingState();
  List<Stop> stops = [];

  ////////////////////////Routes////////////////////////////////////////
  LoadingState routesLoadingState = LoadingState();
  List<RouteInfo> routes = [];
  void getRoutesEndpoint() { // Gets all routes from the server
    if (apiToken == null) return;
    callEndpoint(_apiService.getRoutes(apiToken!), routesLoadingState, this,
        (resp) {
      routes = resp.items;
      routesLoadingState.setError(null);
    });
  }
////////////////////////verify otp//////////////////////////////////////////
  LoadingState verifyOtpLoadingState = LoadingState();
  Future<bool?> verifyOtpEndpoint(String? otp) async {
    if (apiToken == null) return null;

    verifyOtpLoadingState.setError(null);
    verifyOtpLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    bool? verified = await _apiService.verifyOtp(apiToken!, otp).catchError((e) async {
      await onError(e, verifyOtpLoadingState);
      return null;
    });
    if (verified != null && verified) {
      setOtpRequired(false);
      await isUserLoggedIn();
      String? t = await getApiToken();
      isLoggedIn = (t != null);
      verifyOtpLoadingState.setError(null);
      verifyOtpLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      return true;
    }
    else {
      verifyOtpLoadingState.setError(1);
      verifyOtpLoadingState.error = "Invalid OTP";
      verifyOtpLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      return false;
    }
  }
  ////////////////////////Route Details////////////////////////////////////////
  LoadingState routeDetailsLoadingState = LoadingState();
  RouteDetails? routeDetails;
  void getRouteDetailsEndpoint(int? routeId) { // Gets details of a route from the server
    if (apiToken == null) return;
    callEndpoint(_apiService.getRouteDetails(apiToken!, routeId), routeDetailsLoadingState, this,
        (resp) {
      routeDetails = resp;
      routeDetailsLoadingState.setError(null);
    });
  }

  /////////////////////////////Trips/////////////////////////////////
  LoadingState tripSearchLoadingState = LoadingState();
  int _searchToken = 0;
  int get searchToken => _searchToken;

  List<TripSearchV2Item> tripSearchV2Results = [];
  TripSearchV2Response? tripSearchV2Response;

  void getTripSearchV2Endpoint(
      String? startAddress,
      String? destinationAddress,
      double? startLat,
      double? startLng,
      double? endLat,
      double? endLng,
      DateTime? date) async {
    String? token = await getApiToken();
    tripSearchV2Results = [];
    tripSearchV2Response = null;
    final int currentToken = ++_searchToken;
    tripSearchLoadingState.setLoadingStatus(ScreenState.LOADING, this);

    callEndpoint(
        _apiService.getTripSearchResultsV2(
            token,
            startAddress,
            destinationAddress,
            startLat,
            startLng,
            endLat,
            endLng,
            date),
        tripSearchLoadingState,
        this, (resp) {
      if (currentToken != _searchToken) {
        if (kDebugMode) {
          print(
              "[Search Token V2] Ignored response for outdated token $currentToken (latest is $_searchToken)");
        }
        return;
      }

      final v2Resp = resp as TripSearchV2Response;
      tripSearchV2Response = v2Resp;
      tripSearchV2Results = v2Resp.results ?? [];

      if (v2Resp.meta?.currencyCode != null && v2Resp.meta!.currencyCode!.isNotEmpty) {
        settings ??= Setting();
        settings?.currencyCode = v2Resp.meta!.currencyCode;
      }

      tripSearchLoadingState.setError(null);
    });
  }

  //getTripDetailsEndpoint
  LoadingState plannedTripDetailsLoadingState = LoadingState();
  Trip? plannedTrip;

  Future<PrepareBookingResponse> prepareBookingEndpoint(
    int plannedTripId, {
    int? startStopId,
    int? endStopId,
    int? seatsCount,
  }) async {
    if (apiToken == null) {
      throw PrepareBookingException(401, 'unauthenticated');
    }
    final response = await _apiService.prepareBookingFromPlannedTrip(
      apiToken!,
      plannedTripId,
      startStopId: startStopId,
      endStopId: endStopId,
      seatsCount: seatsCount,
    );
    
    print('[Prepare Booking Debug] planned_trip_id: $plannedTripId');
    print('[Prepare Booking Debug] prepare-booking HTTP status: 200');
    print('[Prepare Booking Debug] trip_search_result_id: ${response.tripSearchResultId}');
    print('[Prepare Booking Debug] price: ${response.price}');
    print('[Prepare Booking Debug] currency: ${response.currency}');
    print('[Prepare Booking Debug] path points count: ${response.path?.length ?? 0}');

    if (response.currency != null && response.currency!.isNotEmpty) {
      settings ??= Setting();
      settings?.currencyCode = response.currency;
    }

    return response;
  }

  ///////////////////////Notifications//////////////////////////////////
  MyNotification myNotifications = MyNotification();

  List<MyNotification> notificationsList = [];

  LoadingState notificationsLoadingState = LoadingState();
  int unseenNotificationsCount = 0;
  void getNotificationsEndpoint() { // Gets unread notifications
    if (apiToken == null) return;

    callEndpoint(_apiService.getNotifications(apiToken!),
        notificationsLoadingState, this, (resp) {
      notificationsList = resp.items;
      //update unseenNotificationsCount
      unseenNotificationsCount = 0;
      for (int i = 0; i < notificationsList.length; i++) {
        if (notificationsList[i].seen == 0) {
          unseenNotificationsCount++;
        }
      }
      notificationsLoadingState.setError(null);
      notifyListeners();
    });
  }

  void addNewUnseenNotification(PushNotification notification) { //Add unseen notifications
    MyNotification n = MyNotification(
        message: notification.body,
        createdAt: DateFormat("yyyy-MM-dd hh:mm aa").format(DateTime.now()),
        seen: 0,
        id: notification.id != null ? int.parse(notification.id!) : null);
    notificationsList.insert(0, n);
    unseenNotificationsCount++;
    notifyListeners();
  }

  LoadingState markAllAsSeenNotificationsLoadingState = LoadingState();

  void markAllNotificationsAsReadEndpoint() { //Mark all notifications as read
    if (apiToken == null) return;

    callEndpoint(_apiService.markAllNotificationAsSeen(apiToken!),
        markAllAsSeenNotificationsLoadingState, this, (_) {
      markAllAsSeenNotificationsLoadingState.setError(null);
      for (int i = 0; i < notificationsList.length; i++) {
        notificationsList[i].seen = 1;
      }
      unseenNotificationsCount = 0;
      notifyListeners();
    });
  }

  LoadingState markNotificationSeenLoadingState = LoadingState();
  void markNotificationEndpoint(int notificationIdx, int id) {
    // Mark notification as read
    if (apiToken == null) return;
    callEndpoint(_apiService.markNotificationAsSeen(apiToken!, id),
        markNotificationSeenLoadingState,
        this, (_) {
          markNotificationSeenLoadingState.setError(null);
          notificationsList[notificationIdx].seen = 1;
          unseenNotificationsCount--;
          notifyListeners();
        });
  }

  /////////////////////Reservations////////////////////////////////
  List<Reservation> activeReservations = [];
  List<Reservation> pastReservations = [];
  LoadingState reservationsLoadingState = LoadingState();
  void getReservationsEndpoint() { //Get all reservations
    if (apiToken == null) return;

    callEndpoint(_apiService.getReservations(apiToken!), reservationsLoadingState,
        this, (resp) {
      activeReservations = [];
      pastReservations = [];
      final now = DateTime.now();
      final nowWithoutTime = DateTime(now.year, now.month, now.day);

      for (int i = 0; i < resp.items.length; i++) {
        final item = resp.items[i];
        final status = item.rideStatus ?? 0;
        final hasEnded = item.trip?.endedAt != null;
        DateTime? plannedDate;
        try {
          if (item.trip?.plannedDate != null) {
            plannedDate = DateFormat("yyyy-MM-dd").parse(item.trip!.plannedDate!);
          }
        } catch (_) {}
        final DateTime? plannedDateWithoutTime = plannedDate != null
            ? DateTime(plannedDate.year, plannedDate.month, plannedDate.day)
            : null;

        // Canonical departure time check: if planned_date + departure_time + 5 hours has passed, treat as past
        DateTime? tripStartDateTime;
        try {
          final dateStr = item.trip?.plannedDate ?? item.reservationDate;
          final timeStr = item.plannedStartTime ?? item.trip?.firstStopTime;
          if (dateStr != null && timeStr != null) {
            final cleanDate = dateStr.trim().length >= 10 ? dateStr.trim().substring(0, 10) : dateStr.trim();
            tripStartDateTime = DateTime.tryParse('$cleanDate ${timeStr.trim()}');
          }
        } catch (_) {}

        final bool isExpiredBy5Hours = tripStartDateTime != null &&
            now.isAfter(tripStartDateTime.add(const Duration(hours: 5)));

        // Canonical: 0 = upcoming, 1 = boarded, 2 = missed, 3 = completed, 4 = cancelled
        final bool isPast = status >= 2 ||
            hasEnded ||
            isExpiredBy5Hours ||
            (status == 0 && plannedDateWithoutTime != null && plannedDateWithoutTime.isBefore(nowWithoutTime));

        if (isPast) {
          pastReservations.add(item);
        } else {
          activeReservations.add(item);
        }
      }
      reservationsLoadingState.setError(null);
    });
  }

  /// Resolves the logged-in customer's next relevant reservation for Home
  Reservation? getNearestUpcomingReservation() {
    if (activeReservations.isEmpty) return null;

    final candidates = activeReservations.where((r) {
      final status = r.rideStatus ?? 0;
      if (status != 0 && status != 1) return false;
      if (r.trip?.endedAt != null) return false;
      return true;
    }).toList();

    if (candidates.isEmpty) return null;

    DateTime? parseReservationStart(Reservation r) {
      final dateStr = r.trip?.plannedDate ?? r.reservationDate;
      final timeStr = r.plannedStartTime ?? r.trip?.firstStopTime;
      if (dateStr == null || timeStr == null) return null;
      try {
        final cleanDate = dateStr.length >= 10 ? dateStr.substring(0, 10) : dateStr;
        return DateTime.tryParse('$cleanDate ${timeStr.trim()}');
      } catch (_) {
        return null;
      }
    }

    candidates.sort((a, b) {
      final dtA = parseReservationStart(a);
      final dtB = parseReservationStart(b);
      if (dtA == null && dtB == null) return 0;
      if (dtA == null) return 1;
      if (dtB == null) return -1;
      return dtA.compareTo(dtB);
    });

    for (final r in candidates) {
      if (r.rideStatus == 1 || (r.trip?.startedAt != null && r.trip?.endedAt == null)) {
        return r;
      }
    }

    return candidates.first;
  }

  /////////////////////Cancel Reservation///////////////////////////
  LoadingState cancelReservationLoadingState = LoadingState();

  Future<Map<String, dynamic>?> cancelReservationEndpoint(int reservationId, {String? reason}) async {
    if (apiToken == null) return null;
    cancelReservationLoadingState.setLoadingStatus(ScreenState.LOADING, this);

    try {
      final res = await _apiService.cancelReservation(apiToken!, reservationId, reason: reason);
      cancelReservationLoadingState.setError(null);

      // Customer cancellation is financially passive; sync wallet only if the server actually refunded.
      final refunded = double.tryParse(res['refunded_amount']?.toString() ?? '0') ?? 0.0;
      if (refunded > 0 && res['wallet_balance'] != null && currentUser != null) {
        currentUser!.wallet = double.tryParse(res['wallet_balance'].toString()) ?? currentUser!.wallet;
      }

      // Refresh reservations + refund requests immediately
      getReservationsEndpoint();
      getRefundRequestsEndpoint(forceRefresh: true);
      notifyListeners();
      return res;
    } catch (e) {
      cancelReservationLoadingState.loadError = 1;
      cancelReservationLoadingState.error = e.toString().replaceAll('Exception: ', '');
      cancelReservationLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      rethrow;
    }
  }

  /////////////////////Driver Rating////////////////////////////////
  Map<int, DriverRatingStatus> ratingStatuses = {};
  Map<int, LoadingState> ratingLoadingStates = {};
  Set<int> dismissedRatingPrompts = {};
  bool isAutoPromptActive = false;

  void dismissRatingPrompt(int reservationId) {
    dismissedRatingPrompts.add(reservationId);
    isAutoPromptActive = false;
    notifyListeners();
  }

  Future<DriverRatingStatus?> fetchDriverRatingStatus(int reservationId, {bool force = false}) async {
    if (apiToken == null) return null;
    if (!force && ratingStatuses.containsKey(reservationId)) {
      return ratingStatuses[reservationId];
    }

    final loading = ratingLoadingStates.putIfAbsent(reservationId, () => LoadingState());
    loading.setLoadingStatus(ScreenState.LOADING, this);

    try {
      final status = await _apiService.getDriverRatingStatus(apiToken!, reservationId);
      ratingStatuses[reservationId] = status;
      loading.setError(null);
      notifyListeners();
      return status;
    } catch (e) {
      loading.loadError = 1;
      loading.error = e.toString();
      loading.setLoadingStatus(ScreenState.FINISH, this);
      return null;
    }
  }

  Future<Map<String, dynamic>> submitDriverRating(int reservationId, int rating, String? comment) async {
    if (apiToken == null) {
      throw Exception("unauthenticated");
    }

    final result = await _apiService.rateDriver(apiToken!, reservationId, rating, comment);

    bool isSuccess = result['success'] == true;
    bool alreadyRated = result['already_rated'] == true || isSuccess;

    DriverRating? ratingObj;
    if (result['rating'] is Map) {
      ratingObj = DriverRating.fromJson(Map<String, dynamic>.from(result['rating']));
    }

    ratingStatuses[reservationId] = DriverRatingStatus(
      success: isSuccess || alreadyRated,
      canRate: false,
      alreadyRated: alreadyRated,
      reason: alreadyRated ? 'ALREADY_RATED' : null,
      existingRating: ratingObj ?? ratingStatuses[reservationId]?.existingRating,
    );

    notifyListeners();
    return result;
  }

  Reservation? reservationDetails;
  Position? reservationGPSLocation;
  LoadingState reservationDetailsLoadingState = LoadingState();
  void getReservationDetailsEndpoint(int? reservationId, BuildContext context) { // Gets details of a reservation from the server
    final token = apiToken;
    if (token == null) return;

    final loadState = reservationDetailsLoadingState;
    bool? locationServiceStatus;
    reservationDetailsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    checkLocationService(context).then((LocationServicesStatus value) async {
      locationServiceStatus = value == LocationServicesStatus.enabled;
      if (locationServiceStatus != null && locationServiceStatus!) {
        reservationGPSLocation = await getLocation();
      }
    }).whenComplete(() {
      if (apiToken != token || trackedReservationId != reservationId || loadState != reservationDetailsLoadingState) return;
      callEndpoint(_apiService.getReservationDetails(token, reservationId),
          loadState, this, (resp) {
            if (apiToken != token || trackedReservationId != reservationId || loadState != reservationDetailsLoadingState) return;
            reservationDetails = resp;
            loadState.setError(null);
          });
    });


  }

  /////////////////////Pay//////////////////////////////////////
  LoadingState payForTripLoadingState = LoadingState();
  void payForTripEndpoint(
    BuildContext? context, {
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
  }) { // Pay for a trip
    if (apiToken == null) return;

    if (kDebugMode) {
      debugPrint('[Payment Debug] planned_trip_id: $plannedTripID');
      debugPrint('[Payment Debug] trip_search_result_id: $tripSearchResultID');
      debugPrint('[Payment Debug] idempotency_key: $idempotencyKey');
    }

    callEndpoint(_apiService.payForTrip(
      apiToken!,
      tripSearchResultID: tripSearchResultID,
      plannedTripID: plannedTripID,
      paymentMethod: paymentMethod,
      promoCode: promoCode,
      seat: seat,
      startStopID: startStopID,
      endStopID: endStopID,
      price: price,
      startAddress: startAddress,
      destinationAddress: destinationAddress,
      plannedStartTime: plannedStartTime,
      endPointLat: endPointLat,
      endPointLng: endPointLng,
      seatsCount: seatsCount,
      idempotencyKey: idempotencyKey,
    ),
        payForTripLoadingState, this,
            (resp) {
          if (resp.success) {
            currentUser!.wallet = resp.newWalletBalance;
            payForTripLoadingState.setError(null);
            if (context != null && context.mounted) {
              Future.delayed(const Duration(milliseconds: 50), () {
                //pop back to home screen
                Navigator.of(context).popUntil((route) => route.isFirst);
              });
              Future.delayed(const Duration(milliseconds: 50), () {
                //push reservation screen
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          const ReservationsScreen(showBar: true,)
                  ),
                );
              });
            }
          }
          else {
            payForTripLoadingState.setError(resp.message);
          }
        });
  }

  Future<bool> submitPrivateTrip(Map<String, dynamic> payload) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) {
      throw Exception("unauthenticated");
    }
    return await _apiService.submitPrivateTripRequest(apiToken!, payload);
  }

  Future<bool> submitPrivateCarContract(Map<String, dynamic> payload) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) {
      throw Exception("unauthenticated");
    }
    return await _apiService.submitPrivateCarContractRequest(apiToken!, payload);
  }

  Future<void> fetchPrivateCarRequests() async {
    privateCarRequestsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      if (apiToken == null) {
        await isUserLoggedIn();
      }
      if (apiToken != null) {
        privateCarRequests = await _apiService.getMyPrivateCarRequests(apiToken!);
        privateCarRequestsLoadingState.loadError = 0;
        privateCarRequestsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      } else {
        throw Exception("Not logged in");
      }
    } catch (e) {
      privateCarRequestsLoadingState.loadError = 1;
      privateCarRequestsLoadingState.error = e.toString();
      privateCarRequestsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
    }
  }

  Future<PrivateCarRequest> fetchPrivateCarRequestDetails(int id) async {
    privateCarRequestDetailsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      if (apiToken == null) {
        await isUserLoggedIn();
      }
      if (apiToken != null) {
        final details = await _apiService.getPrivateCarRequestDetails(apiToken!, id);
        privateCarRequestDetailsLoadingState.loadError = 0;
        privateCarRequestDetailsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
        return details;
      } else {
        throw Exception("Not logged in");
      }
    } catch (e) {
      privateCarRequestDetailsLoadingState.loadError = 1;
      privateCarRequestDetailsLoadingState.error = e.toString();
      privateCarRequestDetailsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> payPrivateCarRequest(int id) async {
    payPrivateCarRequestLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      if (apiToken == null) {
        await isUserLoggedIn();
      }
      if (apiToken != null) {
        final result = await _apiService.payPrivateCarRequest(apiToken!, id);
        if (result['success'] == true && result['data'] != null) {
          final data = result['data'];
          if (data['new_wallet_balance'] != null) {
            currentUser!.wallet = double.tryParse(data['new_wallet_balance'].toString()) ?? currentUser!.wallet;
          }
        }
        payPrivateCarRequestLoadingState.loadError = 0;
        payPrivateCarRequestLoadingState.setLoadingStatus(ScreenState.FINISH, this);
        return result;
      } else {
        throw Exception("Not logged in");
      }
    } catch (e) {
      payPrivateCarRequestLoadingState.loadError = 1;
      payPrivateCarRequestLoadingState.error = e.toString();
      payPrivateCarRequestLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      rethrow;
    }
  }

  //sendNonceForTrip
  LoadingState sendNonceForTripLoadingState = LoadingState();
  void sendNonceForTripEndpoint(String nonce, String amount) { // Send invoice to server
    if (apiToken == null) return;

    callEndpoint(_apiService.sendNonceForTrip(apiToken!, nonce, amount),
        sendNonceForTripLoadingState, this,
            (resp) {
          if (resp.success) {
            settings ??= Setting();
            settings?.currencyCode = resp.currencyCode;
            settings?.paymentMethod = resp.paymentMethod;
            currentUser!.wallet = resp.walletBalance;
            payments = resp.items;
            sendNonceForTripLoadingState.setError(null);
          }
          else {
            sendNonceForTripLoadingState.setError(resp.message);
          }
        });
  }

  //sendPaymentID for RazorPay
  LoadingState sendRazorPayPaymentIDLoadingState = LoadingState();
  void sendRazorPayPaymentIDEndpoint(String? paymentID) { // Send payment id to server
    if (apiToken == null) return;

    callEndpoint(_apiService.sendRazorPayPaymentID(apiToken!, paymentID),
        sendRazorPayPaymentIDLoadingState, this,
            (resp) {
          if (resp.success) {
            settings ??= Setting();
            settings?.currencyCode = resp.currencyCode;
            settings?.paymentMethod = resp.paymentMethod;
            currentUser!.wallet = resp.walletBalance;
            payments = resp.items;
            sendRazorPayPaymentIDLoadingState.setError(null);
          }
          else {
            sendRazorPayPaymentIDLoadingState.setError(resp.message);
          }
        });
  }

  //send transactionId for Flutterwave
  LoadingState sendFlutterwaveTransactionIDLoadingState = LoadingState();
  void sendFlutterwaveTransactionIDEndpoint(String? transactionID) { // Send transaction id to server
    if (apiToken == null) return;

    callEndpoint(_apiService.sendFlutterwaveTransactionID(apiToken!, transactionID),
        sendFlutterwaveTransactionIDLoadingState, this,
            (resp) {
          if (resp.success) {
            settings ??= Setting();
            settings?.currencyCode = resp.currencyCode;
            settings?.paymentMethod = resp.paymentMethod;
            currentUser!.wallet = resp.walletBalance;
            payments = resp.items;
            sendFlutterwaveTransactionIDLoadingState.setError(null);
          }
          else {
            sendFlutterwaveTransactionIDLoadingState.setError(resp.message);
          }
        });
  }

  //sendTranRef for Paytabs
  LoadingState sendPaytabsTransRefLoadingState = LoadingState();
  void sendPaytabsTransRefEndpoint(String? tranRef) { // Send TranRef to server
    if (apiToken == null) return;

    callEndpoint(_apiService.sendPaytabsTransRef(apiToken!, tranRef),
        sendPaytabsTransRefLoadingState, this,
            (resp) {
          if (resp.success) {
            settings ??= Setting();
            settings?.currencyCode = resp.currencyCode;
            settings?.paymentMethod = resp.paymentMethod;
            currentUser!.wallet = resp.walletBalance;
            payments = resp.items;
            sendPaytabsTransRefLoadingState.setError(null);
          }
          else {
            sendPaytabsTransRefLoadingState.setError(resp.message);
          }
        });
  }

  //fetch all previous payments
  List<PaymentInfo> payments = [];
  LoadingState paymentsLoadingState = LoadingState();
  void getPaymentsEndpoint() {
    if (apiToken == null) return;

    callEndpoint(_apiService.getWalletCharges(apiToken!), paymentsLoadingState, this,
            (resp) {
              if (resp.success) {
                settings ??= Setting();
                settings?.currencyCode = resp.currencyCode;
                settings?.paymentMethod = resp.paymentMethod;
                settings?.showAds = resp.showAds;
                payments = resp.items;
                var oldUser = currentUser;
                oldUser!.wallet = resp.walletBalance;
                currentUser = oldUser;
                paymentsLoadingState.setError(null);
              }
              else {
                paymentsLoadingState.setError(resp.message);
              }
        });
  }

  ////////////////////////////////delete account///////////////////////////////
  //requestDeleteAccount
  LoadingState requestDeleteAccountLoadingState = LoadingState();
  DeleteAccountResult? lastDeleteAccountResult;

  Future<bool> submitDeleteAccountRequest() async {
    if (apiToken == null) {
      await getApiToken();
    }
    if (apiToken == null) {
      requestDeleteAccountLoadingState.loadError = 1;
      requestDeleteAccountLoadingState.failState = FailState.UNAUTHENTICATED;
      requestDeleteAccountLoadingState.error = Constant.notAuthenticatedText;
      notifyListeners();
      return false;
    }
    requestDeleteAccountLoadingState.setError(null);
    requestDeleteAccountLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    notifyListeners();
    try {
      lastDeleteAccountResult = await _apiService.requestDeleteAccount(apiToken!);
      requestDeleteAccountLoadingState.setError(null);
      requestDeleteAccountLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
      return true;
    } catch (e) {
      await onError(e, requestDeleteAccountLoadingState);
      requestDeleteAccountLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
      return false;
    }
  }

  Future<void> requestDeleteAccountEndpoint() async {
    final ok = await submitDeleteAccountRequest();
    if (ok) {
      await signOut();
    }
  }

  /////////////////////////apply promo code ///////////////////////////////
  LoadingState applyPromoCodeLoadingState = LoadingState();
  double? promoCodeDiscount;
  void applyPromoCodeEndpoint(String? promoCode, {int? tripSearchResultID, int? plannedTripID, double? price, required BuildContext context})
  { // Apply promo code
    if (apiToken == null) return;

    callEndpoint(_apiService.applyPromoCode(apiToken!, promoCode, tripSearchResultID: tripSearchResultID, plannedTripID: plannedTripID, price: price),
        applyPromoCodeLoadingState, this, (resp) {
      applyPromoCodeLoadingState.setError(null);
      promoCodeDiscount = resp;
      //round to 2 decimal places
      promoCodeDiscount = double.parse((promoCodeDiscount!).toStringAsFixed(2));
      Fluttertoast.showToast(
          msg: 'Promo code applied successfully.',
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: AppTheme.normalGrey,
          textColor: Colors.white);
    });
  }


/////////////////////////////UserPublicProfile///////////////////////////////

  //uploadAvatar
  LoadingState uploadAvatarLoadingState = LoadingState();
  void uploadAvatarEndpoint(String? imagePath) { // Upload avatar
    if (apiToken == null) return;

    callEndpoint(_apiService.uploadAvatar(apiToken!, imagePath),
        uploadAvatarLoadingState, this, (resp) {
      currentUser!.avatar = resp;
      uploadAvatarLoadingState.setError(null);
    });
  }

  LoadingState updateProfileLoadingState = LoadingState();

  void updateProfileEndpoint(BuildContext context,
      String? telNumber, String? address,
      ) { //Update profile
    if (apiToken == null) return;

    callEndpoint(
        _apiService.updateProfile(
            apiToken!,
            address,
            telNumber),
        updateProfileLoadingState,
        this, (resp) {
      currentUser!.address = resp.address;
      currentUser!.telNumber = resp.telNumber;
      updateProfileLoadingState.setError(null);
    }, context: context);
  }
  
  /////////////////////// Settings //////////////////////////////////
  Setting? settings;
  bool get onlinePaymentsEnabled =>
      settings?.onlinePaymentsEnabled ?? Config.onlinePaymentsEnabled;
  ///////////////////////////////Favorite places //////////////////////////////
  List<Place>? favoritePlaces = [];
  List<LoadingState> deleteFavoritePlacesLoadingStates = [];
  List<LoadingState> deleteRecentPlacesLoadingStates = [];

  LoadingState favoritePlacesLoadingState = LoadingState();
  getFavoritesEndpoint() { //get favorite places
    if (apiToken == null) return;

    callEndpoint(_apiService.getFavoritesOrRecentPlaces(apiToken!, true),
        favoritePlacesLoadingState, this, (resp) {
      favoritePlaces = resp.items;
      deleteFavoritePlacesLoadingStates = List.generate(favoritePlaces!.length, (index) => LoadingState());
      favoritePlacesLoadingState.setError(null);
    });
  }

  List<Place>? recentPlaces = [];
  LoadingState recentPlacesLoadingState = LoadingState();
  
  getRecentPlacesEndpoint() {
    if (apiToken == null) return;

    callEndpoint(_apiService.getFavoritesOrRecentPlaces(apiToken!, false),
        recentPlacesLoadingState, this, (resp) {
          recentPlaces = resp.items;
          deleteRecentPlacesLoadingStates = List.generate(recentPlaces!.length, (index) => LoadingState());
          recentPlacesLoadingState.setError(null);
        });
  }

  LoadingState createPlaceLoadingState = LoadingState();
  void addPlaceEndpoint(Place place, BuildContext context) {
    if (apiToken == null) return;
    createPlaceLoadingState.setError(null);

    callEndpoint(
        _apiService.createEditPlace(apiToken!, place), createPlaceLoadingState,
        this,
            (resp) {
          if (place.favorite == 1) {
            if (place.id == null) {
              //insert at first
              favoritePlaces?.add(resp);
            }
            else {
              //update
              //find index of place
              int index = favoritePlaces!.indexWhere((element) => element.id == place.id);
              if (index != -1) {
                favoritePlaces?[index] = resp;
              }
            }
            getFavoritesEndpoint();
          }
          else {
            // Todo: recent places
          }
          deleteFavoritePlacesLoadingStates.add(LoadingState());
          notifyListeners();
          createPlaceLoadingState.setError(null);
          
          String successMsg;
          if (place.type == 1) {
            successMsg = Localizations.localeOf(context).languageCode == 'ar'
                ? 'تم حفظ المنزل بنجاح'
                : 'Home saved successfully';
          } else if (place.type == 2) {
            successMsg = Localizations.localeOf(context).languageCode == 'ar'
                ? 'تم حفظ العمل بنجاح'
                : 'Work saved successfully';
          } else {
            successMsg = translation(context)?.locationSavedSuccessfully ?? 'Location saved successfully';
          }

          Fluttertoast.showToast(
              msg: successMsg,
              toastLength: Toast.LENGTH_LONG,
              gravity: ToastGravity.BOTTOM,
              backgroundColor: AppTheme.normalGrey,
              textColor: Colors.white);
        }, context: context);
  }

  void deletePlaceEndpoint(int placeId, bool isFav, BuildContext? context) {
    if (apiToken == null) return;

    int index = isFav ? favoritePlaces!.indexWhere((element) =>
    element.id == placeId) :
    recentPlaces!.indexWhere((element) => element.id == placeId);

    if (isFav) {
      deleteFavoritePlacesLoadingStates[index] = LoadingState();
    } else {
      deleteRecentPlacesLoadingStates[index] = LoadingState();
    }

    callEndpoint(
        _apiService.deletePlace(apiToken!, placeId), isFav
        ? deleteFavoritePlacesLoadingStates[index]
        : deleteRecentPlacesLoadingStates[index],
        this,
            (resp) {
          (isFav ? favoritePlaces! : recentPlaces!).removeAt(index);
          (isFav
              ? deleteFavoritePlacesLoadingStates
              : deleteRecentPlacesLoadingStates).removeAt(index);
          notifyListeners();
        }, context: context);
  }

  void getAvailableSubscriptionTripsEndpoint({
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
    void Function()? onFailure,
    void Function(List<SubscriptionRoute>)? onFinished,
    void Function(Map<String, dynamic> debugInfo)? onDebugInfo,
  }) async {
    if (apiToken == null) {
      await getApiToken();
    }
    if (apiToken == null) {
      if (onFailure != null) {
        onFailure();
      } else {
        onFinished?.call([]);
      }
      return;
    }
    callEndpoint(
      _apiService.getAvailableSubscriptionTrips(
        token: apiToken!,
        startAddress: startAddress,
        destinationAddress: destinationAddress,
        startLat: startLat,
        startLng: startLng,
        endLat: endLat,
        endLng: endLng,
        date: date,
        dateFrom: dateFrom,
        dateTo: dateTo,
        startStopId: startStopId,
        endStopId: endStopId,
        onDebugInfo: onDebugInfo,
      ),
      subscriptionRoutesLoadingState,
      this,
      (resp) {
        final filteredList = <SubscriptionRoute>[];
        for (var route in resp) {
          final avail = route.availableForSubscription == true;
          
          final plannedTripId = route.plannedTripId ?? route.id;
          final tripId = route.tripId ?? route.parentTripId;
          final routeId = route.routeId ?? route.id;
          final subOnly = route.subscriptionOnly;

          if (avail) {
            filteredList.add(route);
            if (kDebugMode) {
              print("[Subscription Route Filter] Filtered IN: planned_trip_id: $plannedTripId, trip_id: $tripId, route_id: $routeId, available_for_subscription: $avail, subscription_only: $subOnly");
            }
          } else {
            if (kDebugMode) {
              print("[Subscription Route Filter] Filtered OUT: planned_trip_id: $plannedTripId, trip_id: $tripId, route_id: $routeId, available_for_subscription: $avail, subscription_only: $subOnly (available_for_subscription is false/null)");
            }
          }
        }
        subscriptionRoutes = filteredList;
        subscriptionRoutesLoadingState.setError(null);
        if (onFinished != null) {
          onFinished(filteredList);
        }
      },
      onFailure: onFailure,
    );
  }

  void getSubscriptionPlansEndpoint({String? routeId, String? plannedTripId}) {
    if (apiToken == null) return;
    callEndpoint(
      _apiService.getSubscriptionPlans(
        apiToken!,
        routeId: routeId,
        plannedTripId: plannedTripId,
      ),
      subscriptionPlansLoadingState,
      this,
      (resp) {
        subscriptionPlans = resp;
        subscriptionPlansLoadingState.setError(null);
      },
    );
  }

  void getMySubscriptionPassesEndpoint() {
    if (apiToken == null) return;
    callEndpoint(
      _apiService.getMySubscriptionPasses(apiToken!),
      myPassesLoadingState,
      this,
      (resp) {
        mySubscriptionPasses = resp;
        myPassesLoadingState.setError(null);
      },
    );
  }

  Future<SubscriptionPass> purchaseSubscriptionPassDirect({
    required String planId,
    required String plannedTripId,
    required String startStopId,
    required String endStopId,
    required String startDate,
    required String paymentMethod,
  }) async {
    if (apiToken == null) throw Exception("unauthenticated");
    return await _apiService.purchaseSubscriptionPass(
      token: apiToken!,
      planId: planId,
      plannedTripId: plannedTripId,
      startStopId: startStopId,
      endStopId: endStopId,
      startDate: startDate,
      paymentMethod: paymentMethod,
    );
  }

  Future<SubscriptionPass> paySubscriptionPassWithWalletDirect(String passId) async {
    if (apiToken == null) throw Exception("unauthenticated");
    return await _apiService.paySubscriptionPassWithWallet(apiToken!, passId);
  }

  Future<dynamic> bookTripWithPassDirect({
    required String passId,
    required String plannedTripId,
    required String startStopId,
    required String endStopId,
  }) async {
    if (apiToken == null) throw Exception("unauthenticated");
    return await _apiService.bookTripWithPass(
      token: apiToken!,
      passId: passId,
      plannedTripId: plannedTripId,
      startStopId: startStopId,
      endStopId: endStopId,
    );
  }

  Future<void> fetchPrivateCarTypes() async {
    privateCarTypesLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      if (apiToken == null) {
        await isUserLoggedIn();
      }
      if (apiToken != null) {
        privateCarTypes = await _apiService.getPrivateCarTypes(apiToken!);
        privateCarTypes.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        privateCarTypesLoadingState.loadError = 0;
        privateCarTypesLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      } else {
        throw Exception("Not logged in");
      }
    } catch (e) {
      privateCarTypesLoadingState.loadError = 1;
      privateCarTypesLoadingState.error = e.toString();
      privateCarTypesLoadingState.setLoadingStatus(ScreenState.FINISH, this);
    }
  }

  Future<void> fetchPrivateCarsByType(int carTypeId) async {
    privateCarsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      if (apiToken == null) {
        await isUserLoggedIn();
      }
      if (apiToken != null) {
        privateCars = await _apiService.getPrivateCarsByType(apiToken!, carTypeId);
        privateCarsLoadingState.loadError = 0;
        privateCarsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      } else {
        throw Exception("Not logged in");
      }
    } catch (e) {
      privateCarsLoadingState.loadError = 1;
      privateCarsLoadingState.error = e.toString();
      privateCarsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
    }
  }

  ///////////////////// Refund Requests ///////////////////////////
  List<RefundRequest> refundRequests = [];
  LoadingState refundRequestsLoadingState = LoadingState();
  LoadingState submitRefundLoadingState = LoadingState();
  Map<String, RefundEligibility> bookingEligibilityCache = {};

  Future<RefundEligibility?> checkRefundEligibility(dynamic bookingId) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return null;
    try {
      final res = await _apiService.checkRefundEligibility(apiToken!, bookingId);
      bookingEligibilityCache[bookingId.toString()] = res;
      notifyListeners();
      return res;
    } catch (e) {
      if (kDebugMode) {
        print("checkRefundEligibility error: $e");
      }
      return null;
    }
  }

  Future<RefundRequest?> submitRefundRequest({
    required dynamic bookingId,
    required String reason,
    List<File>? attachments,
  }) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) throw Exception("Not logged in");
    submitRefundLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      final req = await _apiService.submitRefundRequest(
        apiToken!,
        bookingId: bookingId,
        reason: reason,
        attachments: attachments,
      );
      submitRefundLoadingState.setError(null);
      submitRefundLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      bookingEligibilityCache.remove(bookingId.toString());
      getRefundRequestsEndpoint(forceRefresh: true);
      return req;
    } catch (e) {
      submitRefundLoadingState.loadError = 1;
      submitRefundLoadingState.error = e.toString().replaceAll('Exception: ', '');
      submitRefundLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      rethrow;
    }
  }

  Future<List<RefundRequest>?> getRefundRequestsEndpoint({bool forceRefresh = false}) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return null;
    if (refundRequests.isNotEmpty && !forceRefresh) {
      return refundRequests;
    }
    refundRequestsLoadingState.setLoadingStatus(ScreenState.LOADING, this);
    try {
      final list = await _apiService.getRefundRequests(apiToken!);
      refundRequests = list;
      refundRequestsLoadingState.setError(null);
      refundRequestsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      notifyListeners();
      return list;
    } catch (e) {
      refundRequestsLoadingState.loadError = 1;
      refundRequestsLoadingState.error = e.toString().replaceAll('Exception: ', '');
      refundRequestsLoadingState.setLoadingStatus(ScreenState.FINISH, this);
      return null;
    }
  }

  Future<RefundRequest?> getRefundRequestDetailsEndpoint(int requestId) async {
    if (apiToken == null) {
      await isUserLoggedIn();
    }
    if (apiToken == null) return null;
    try {
      final req = await _apiService.getRefundRequestDetails(apiToken!, requestId);
      int idx = refundRequests.indexWhere((r) => r.id == req.id);
      if (idx != -1) {
        refundRequests[idx] = req;
      } else {
        refundRequests.insert(0, req);
      }
      notifyListeners();
      return req;
    } catch (e) {
      if (kDebugMode) {
        print("getRefundRequestDetails error: $e");
      }
      return null;
    }
  }

  @override
  void notifyListeners() {
    if (WidgetsBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        super.notifyListeners();
      });
    } else {
      super.notifyListeners();
    }
  }
}
