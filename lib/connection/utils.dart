import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/loading_state.dart';
import 'package:beepgo_customer/utils/network_check.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:geolocator/geolocator.dart';

import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/utils/auth.dart';
import '../gui/languages/language_constants.dart';
import '../gui/screens/pin_code_verification_screen.dart';
import '../gui/screens/sign_in_screen.dart';
import '../main.dart';

void callEndpoint(Future<dynamic> apiCall,
    LoadingState loadingState,
    ChangeNotifier changeNotifier,
    FutureOr<dynamic>? Function(dynamic value) onValue, {BuildContext? context, VoidCallback? onFailure}) {
  bool errorExist = false;
  loadingState.setLoadingStatus(ScreenState.LOADING, changeNotifier);

  apiCall.then(onValue).catchError(
          (e) async {
            errorExist = true;
            onFailure?.call();
        await onError(e, loadingState);
      }
  ).whenComplete(() {
    loadingState.setLoadingStatus(ScreenState.FINISH, changeNotifier);
    if (context != null && context.mounted && !errorExist) {
      Future.delayed(const Duration(milliseconds: 50), () {
        Navigator.pop(context);
      });
    }
  });
}

onError(e, LoadingState loadState) async {
  List<ConnectivityResult>? connectivityResult = await NetworkCheck().initConnectivity();
  if (kDebugMode) {
    print(e.toString());
  }

  try {
    String message;
    if (e is TooManyRequestsException) {
      message = e.message;
    } else if (e is AuthFailureException) {
      message = e.message;
    } else if (e is OtpRequiredException) {
      message = e.message;
    } else if (e is OnlinePaymentsDisabledException) {
      message = e.message;
    } else if (e is AccountNotFoundException) {
      message = e.message;
    } else if (e is AccountPendingDeletionException) {
      message = e.message;
    } else if (e is String) {
      message = e;
    } else {
      message = e.toString().replaceAll("Exception: ", "");
    }
    loadState.loadError = 1;
    bool connect = connectivityResult != null &&
        (connectivityResult.contains(ConnectivityResult.mobile) ||
            connectivityResult.contains(ConnectivityResult.wifi));

    if (e is OtpRequiredException) {
      loadState.failState = FailState.GENERAL;
      loadState.error = message;
      _navigateToOtpScreenOnce();
    } else if (connect) {
      if (e is TooManyRequestsException ||
          e is AuthFailureException ||
          e is OnlinePaymentsDisabledException ||
          e is AccountNotFoundException ||
          e is AccountPendingDeletionException) {
        loadState.failState = FailState.GENERAL;
        loadState.error = message;
      } else if (message.contains("unauthenticated") || message.contains("unauthorized")) {
        loadState.failState = FailState.UNAUTHENTICATED;
        loadState.error = Constant.notAuthenticatedText;
      } else {
        loadState.failState = FailState.GENERAL;
        loadState.error = message;
      }
    } else {
      loadState.failState = FailState.INTERNET;
      loadState.error = "No internet. Please check your network settings.";
    }
  } catch (ee) {
    if (kDebugMode) {
      print(ee.toString());
    }
    loadState.failState = FailState.GENERAL;
    loadState.error = e.toString().replaceAll("Exception: ", "");
  }
  loadState.setError(1);
}

void _navigateToOtpScreenOnce() {
  if (PinCodeVerificationScreen.isCurrentlyOpen) return;
  final navState = appNavigatorKey.currentState;
  if (navState == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (PinCodeVerificationScreen.isCurrentlyOpen) return;
    final state = appNavigatorKey.currentState;
    if (state == null) return;
    state.push(
      MaterialPageRoute(
        builder: (_) => const PinCodeVerificationScreen(),
      ),
    );
  });
}


showAlertLogoutDialog(BuildContext context, ThisApplicationViewModel thisApplicationViewModel) {
  // set up the buttons
  Widget cancelButton = TextButton(
    child: Text(translation(context)?.cancel ?? "Cancel"),
    onPressed: () {
      Navigator.of(context, rootNavigator: true)
          .pop();
    },
  );
  Widget continueButton = TextButton(
    child: Text(translation(context)?.continueText ?? "Continue"),
    onPressed: () async {
      Navigator.of(context, rootNavigator: true).pop();
      await thisApplicationViewModel.signOut();
      if (context.mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const SignInScreen(null)),
          (Route<dynamic> route) => false,
        );
      }
    },
  );
  // set up the AlertDialog
  AlertDialog alert = AlertDialog(
    title: Text(translation(context)?.warning ?? "Warning"),
    content: Text(translation(context)?.areYouSureLogout ?? "Are you sure to log out?"),
    actions: [
      cancelButton,
      continueButton,
    ],
  );

  // show the dialog
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return alert;
    },
  );
}

enum LocationServicesStatus{
  disabled,
  enabled,
  denied,
  deniedForever
}

Future<LocationServicesStatus> checkLocationService(BuildContext context) async {
  LocationPermission permission;
  bool serviceStatus = await Geolocator.isLocationServiceEnabled();
  if (serviceStatus) {
    permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (kDebugMode) {
          print('Location permissions are denied');
        }
      } else if (permission == LocationPermission.deniedForever) {
        if (kDebugMode) {
          print("'Location permissions are permanently denied");
        }
      } else {
        return LocationServicesStatus.enabled;
      }
      return LocationServicesStatus.denied;
    } else {
      return LocationServicesStatus.enabled;
    }

    // if (hasPermission) {
    //   getLocation();
    // }
  } else {
    //display dialog to turn on location
    if (kDebugMode) {
      print('Location services are disabled.');
    }
    if(context.mounted) {
      showTurnOnLocationDialog(context);
    }
    return LocationServicesStatus.disabled;
  }
}
Future<Position> getLocation() async {
  Position currentGPSLocation =
  await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  if (kDebugMode) {
    print(currentGPSLocation.longitude);
    print(currentGPSLocation.latitude);
  }
  return currentGPSLocation;
}

void showTurnOnLocationDialog(BuildContext context) {
  showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Turn on location'),
          content: const Text('Please turn on location to continue'),
          actions: [
            TextButton(
              child: const Text('Ok'),
              onPressed: () {
                Navigator.of(context).pop();
                //open location settings
                Geolocator.openLocationSettings();
              },
            ),
          ],
        );
      });
}