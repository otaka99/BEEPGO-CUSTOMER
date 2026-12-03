import 'package:flutter/material.dart';
import 'package:beepgo_customer/model/loading_state.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'connection/utils.dart';
import 'gui/languages/language_constants.dart';
import 'gui/screens/sign_in_screen.dart';
import 'gui/screens/customer_phone_verification_screen.dart';
import 'gui/widgets/direction_positioned.dart';
import 'model/constant.dart';
import 'model/push_notification.dart';

Widget showFailedView(BuildContext context, String? text, String? img, {bool showLogOut = false}) {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  return Center(
    child: Padding(
      padding: EdgeInsets.all(24.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: EdgeInsets.all(24.r),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.04),
              shape: BoxShape.circle,
            ),
            child: Image.asset(
              'assets/images/$img.png',
              width: 130.w,
              height: 130.h,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                IconData fallbackIcon = Icons.error_outline_rounded;
                if (img?.contains('internet') == true) {
                  fallbackIcon = Icons.wifi_off_rounded;
                } else if (img?.contains('no_item') == true || img?.contains('empty') == true) {
                  fallbackIcon = Icons.inbox_rounded;
                }
                return Icon(
                  fallbackIcon,
                  size: 70.sp,
                  color: AppTheme.primary.withOpacity(0.3),
                );
              },
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            text ?? "",
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          if (showLogOut) ...[
            SizedBox(height: 20.h),
            ElevatedButton.icon(
              onPressed: () {
                showAlertLogoutDialog(context, thisAppModel);
              },
              icon: Icon(Icons.logout_rounded, color: Colors.white, size: 18.sp),
              label: Text(
                translation(context)?.logout ?? "Sign out",
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14.sp),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                elevation: 0,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

onFailRequest(BuildContext context, FailState? reason, {LoadingState? loadSate}) {
  if(reason == null)
    {
      return showFailedView(context, Constant.noItem, "img_no_item");
    }
  if (reason == FailState.GENERAL) {
    if(loadSate != null) {
      return showFailedView(context, loadSate.error, "img_failed");
    } else {
      return showFailedView(context, Constant.failedText, "img_failed");
    }
  }
  else if (reason == FailState.UNAUTHENTICATED){
    return showFailedView(
        context, Constant.notAuthenticatedText, "lock", showLogOut: true);
  }
  else {
    return showFailedView(
        context, Constant.noInternetText, "img_no_internet");
  }
}

Widget failedScreen(BuildContext context, FailState? failState, {LoadingState? loadState}) {
  return
    Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: Column(
                children: [
                  Container(),
                ],
              ),
            ),
          ),
          Container(
            constraints: BoxConstraints(
              minHeight: Tools.getScreenHeight(context) - 150,
            ),
            child: Center(
              child: onFailRequest(context, failState!, loadSate: loadState),
            ),
          )
        ]
    );
}


Widget loadingScreen(BuildContext context) {
  return
    Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: Column(
                children: [
                  Container(),
                ],
              ),
            ),
          ),
          DirectionPositioned(
            top: 20,
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  height: 60,
                  width: 60,
                  child: CircularProgressIndicator(
                    strokeWidth: 8,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.primary),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: Column(
                    children: [
                      Text(translation(context)?.loading ?? "Loading ...",
                        style: AppTheme.caption,
                        textAlign: TextAlign.center,),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ]
    );
}
Widget signInOut(BuildContext context, Widget? widget) {
  return Center(
    child: SingleChildScrollView(
      child: Container(
        margin: EdgeInsets.all(24.w),
        padding: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ]
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(20.r),
              decoration: BoxDecoration(
                color: AppTheme.gold.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_rounded,
                size: 60.sp,
                color: AppTheme.gold,
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              translation(context)?.youNeedToLoginToContinue ?? "Login Required",
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12.h),
            Text(
              "Log in to benefit from this service and complete your journey",
              style: TextStyle(
                fontSize: 14.sp,
                color: AppTheme.normalGrey,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 28.h),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SignInScreen(widget),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                minimumSize: Size(double.infinity, 50.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.r),
                ),
                elevation: 0,
              ),
              child: Text(
                translation(context)?.login ?? 'Sign In',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: 12.h),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CustomerPhoneVerificationScreen(widget),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary.withOpacity(0.08),
                foregroundColor: AppTheme.primary,
                minimumSize: Size(double.infinity, 50.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.r),
                ),
                elevation: 0,
              ),
              child: Text(
                translation(context)?.signUp ?? 'Create Account',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: 20.h),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.normalGrey,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.arrow_back, size: 16.sp),
                  SizedBox(width: 8.w),
                  const Text(
                    "Continue Browsing",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 24.h),
            const Divider(height: 1),
            SizedBox(height: 16.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 12.r,
                      backgroundImage: const AssetImage("assets/images/avatar.png"),
                    ),
                    Positioned(
                      left: 16.w,
                      child: CircleAvatar(
                        radius: 12.r,
                        backgroundImage: const AssetImage("assets/images/avatar.png"),
                      ),
                    ),
                  ],
                ),
                SizedBox(width: 24.w),
                const Text(
                  "Join +10k travelers on BeepGo",
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.normalGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

void showLoginDialog(BuildContext context, StatefulWidget nextScreen,
    {int? popCount}) {

  BuildContext backContext = context;

  showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(translation(backContext)?.login ?? "Login"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset("assets/images/lock.png",
                  height: 200.h,
                  width: 200.w,
                  alignment: Alignment.center),
              const SizedBox(height: 30),
              Text(translation(backContext)?.youNeedToLoginToContinue ?? "You need to login to continue.",
                  style: AppTheme.textDarkBlueMedium),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(translation(backContext)?.cancel ?? "Cancel"),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                if (popCount != null) {
                  for (int i = 0; i < popCount; i++) {
                    Navigator.pop(backContext);
                  }
                }
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SignInScreen(nextScreen),
                  ),
                );
              },
              child: Text(translation(backContext)?.login ?? "Login"),
            ),
          ],
        );
      });
}

void showNotificationDialog(BuildContext context, PushNotification notification) {
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: Text(notification.title!),
        content: SingleChildScrollView(
          child: Column(
            //crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 100.0.h,
                width: 100.0.w,
                child: const ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                  child: CircleAvatar(
                    backgroundImage: AssetImage(
                        "assets/images/notification.png"),
                    backgroundColor: AppTheme.lightGrey,
                  ),
                ),
              ),
              SizedBox(height: 15.h),
              Text(notification.body!)
            ],
          ),
        ),
      );
    },
  );
}