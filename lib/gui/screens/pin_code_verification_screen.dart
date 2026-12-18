import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:pin_code_fields/pin_code_fields.dart';

import '../../main.dart';
import '../../services/service_locator.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/language_constants.dart';

class PinCodeVerificationScreen extends StatefulWidget {
  static bool isCurrentlyOpen = false;

  const PinCodeVerificationScreen({
    Key? key,
    this.emailAddress, this.nextScreen,
  }) : super(key: key);

  final String? emailAddress;
  final Widget? nextScreen;

  @override
  State<PinCodeVerificationScreen> createState() =>
      _PinCodeVerificationScreenState();
}

class _PinCodeVerificationScreenState extends State<PinCodeVerificationScreen> {
  TextEditingController textEditingController = TextEditingController();

  // ignore: close_sinks
  StreamController<ErrorAnimationType>? errorController;

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  bool hasError = false;
  bool loading = false;
  String currentText = "";
  final formKey = GlobalKey<FormState>();

  @override
  void initState() {
    PinCodeVerificationScreen.isCurrentlyOpen = true;
    errorController = StreamController<ErrorAnimationType>();
    super.initState();
  }

  @override
  void dispose() {
    PinCodeVerificationScreen.isCurrentlyOpen = false;
    errorController!.close();

    super.dispose();
  }

  // snackBar Widget
  snackBar(String? message) {
    return ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message!),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Custom floating-style back button top left
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: EdgeInsets.all(8.r),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: AppTheme.primary,
                          size: 20.sp,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                // Illustration
                Center(
                  child: Container(
                    height: 180.h,
                    padding: EdgeInsets.all(16.r),
                    child: Image.asset(
                      'assets/images/otp.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                SizedBox(height: 24.h),
                Text(
                  translation(context)?.emailVerification ?? 'Verification Code',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 26.sp,
                    
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 12.h),
                RichText(
                  text: TextSpan(
                    text: translation(context)?.enterCode ?? 'Enter the 6-digit code sent to \n',
                    children: [
                      TextSpan(
                        text: "${widget.emailAddress}",
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.sp,
                        ),
                      ),
                    ],
                    style: TextStyle(
                      color: AppTheme.normalGrey,
                      fontSize: 13.sp,
                      
                      height: 1.5,
                    ),
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 32.h),

                // OTP Form fields
                Form(
                  key: formKey,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: PinCodeTextField(
                      appContext: context,
                      pastedTextStyle: TextStyle(
                        color: Colors.green.shade600,
                        fontWeight: FontWeight.bold,
                      ),
                      length: 6,
                      obscureText: false,
                      animationType: AnimationType.fade,
                      pinTheme: PinTheme(
                        shape: PinCodeFieldShape.box,
                        borderRadius: BorderRadius.circular(10.r),
                        fieldHeight: 48.h,
                        fieldWidth: 42.w,
                        activeFillColor: Colors.white,
                        inactiveFillColor: const Color(0xFFF5F7FB),
                        selectedFillColor: Colors.white,
                        activeColor: AppTheme.colorSecondary,
                        inactiveColor: const Color(0xFFE4E8EE),
                        selectedColor: AppTheme.primary,
                        borderWidth: 1.5,
                      ),
                      cursorColor: AppTheme.primary,
                      animationDuration: const Duration(milliseconds: 300),
                      enableActiveFill: true,
                      errorAnimationController: errorController,
                      controller: textEditingController,
                      keyboardType: TextInputType.number,
                      onCompleted: (v) {
                        debugPrint("Completed");
                      },
                      onChanged: (value) {
                        setState(() {
                          currentText = value;
                        });
                      },
                    ),
                  ),
                ),
                SizedBox(height: 40.h),

                // Button options
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52.h,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            side: BorderSide(color: AppTheme.gold.withOpacity(0.4), width: 1.5),
                          ),
                          child: Text(
                            translation(context)?.back ?? 'Back',
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 16.sp,
                              
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: SizedBox(
                        height: 52.h,
                        child: ElevatedButton(
                          onPressed: loading ? null : () {
                            formKey.currentState!.validate();
                            if (currentText.length != 6) {
                              errorController!.add(ErrorAnimationType.shake);
                              setState(() => hasError = true);
                            } else {
                              setState(() {
                                hasError = false;
                                loading = true;
                              });
                              thisAppModel.verifyOtpEndpoint(currentText).then((value) {
                                if (!mounted) return;
                                if (value != null && value == true) {
                                  snackBar("OTP Verified!!");
                                  if (widget.nextScreen == null && Navigator.canPop(context)) {
                                    Navigator.pop(context, true);
                                  } else {
                                    Navigator.pushAndRemoveUntil(
                                      context,
                                      MaterialPageRoute(builder: (context) => widget.nextScreen ?? MyHomePage()),
                                      (Route<dynamic> route) => false,
                                    );
                                  }
                                } else {
                                  snackBar(translation(context)?.invalidOtp ?? 'Invalid OTP');
                                  errorController!.add(ErrorAnimationType.shake);
                                  setState(() {
                                    loading = false;
                                    hasError = true;
                                  });
                                }
                              });
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            elevation: 0,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                translation(context)?.verify ?? 'Verify',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.sp,
                                  
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (loading) ...[
                                SizedBox(width: 8.w),
                                SizedBox(
                                  height: 18.h,
                                  width: 18.h,
                                  child: const CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}