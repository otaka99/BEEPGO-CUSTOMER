import 'dart:async';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/model/loading_state.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/keyboard.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../languages/language_constants.dart';

class ForgetPasswordWidget extends StatefulWidget {
  final Widget? nextScreen;

  const ForgetPasswordWidget(this.nextScreen, {super.key});

  @override
  ForgetPasswordWidgetState createState() => ForgetPasswordWidgetState();
}

class ForgetPasswordWidgetState extends State<ForgetPasswordWidget> {
  final _formKey = GlobalKey<FormState>();
  String? email;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  static const int _cooldownSeconds = 60;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    thisAppModel.resetPasswordLoadingState = LoadingState();
    super.initState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startResendTimer() {
    setState(() {
      _resendSeconds = _cooldownSeconds;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds > 0) {
        setState(() {
          _resendSeconds--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void addError({String? error}) {
    if (!errors.contains(error)) {
      setState(() {
        errors.add(error!);
      });
    }
  }

  void removeError({String? error}) {
    if (errors.contains(error)) {
      setState(() {
        errors.remove(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
        builder: (context, thisAppModel, child) {
          return Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Visual representation matching the mockup: shield, key, circular rings
                Center(
                  child: SizedBox(
                    width: 180.w,
                    height: 180.w,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Soft orange/gold ambient glow circle
                        Positioned(
                          right: 15.w,
                          top: 15.h,
                          child: Container(
                            width: 24.r,
                            height: 24.r,
                            decoration: const BoxDecoration(
                              color: AppTheme.colorSecondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        // Soft blue ambient glow circle
                        Positioned(
                          left: 15.w,
                          bottom: 15.h,
                          child: Container(
                            width: 20.r,
                            height: 20.r,
                            decoration: BoxDecoration(
                              color: AppTheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        // Outer light gray circle ring
                        Container(
                          width: 140.r,
                          height: 140.r,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F8FB),
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFEFF2F6), width: 2),
                          ),
                        ),
                        // Main illustration card
                        Container(
                          width: 110.r,
                          height: 110.r,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Glowing background for lock
                                Container(
                                  width: 80.r,
                                  height: 80.r,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppTheme.primary,
                                        AppTheme.primary.withOpacity(0.8),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(16.r),
                                  ),
                                  child: Icon(
                                    Icons.shield_outlined,
                                    size: 40.sp,
                                    color: Colors.white.withOpacity(0.2),
                                  ),
                                ),
                                // Golden key floating in front
                                Icon(
                                  Icons.vpn_key_rounded,
                                  size: 32.sp,
                                  color: AppTheme.colorSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                Text(
                  translation(context)?.forgetPassword ?? 'Forgot Password',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 26.sp,
                    
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  "Enter your email address and we'll send you a verification code.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.normalGrey.withOpacity(0.8),
                    fontSize: 13.sp,
                    
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 32.h),

                // Email Input
                Text(
                  translation(context)?.email ?? "Email Address",
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 13.sp,
                    
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 6.h),
                TextFormField(
                  textInputAction: TextInputAction.done,
                  keyboardType: TextInputType.emailAddress,
                  onSaved: (newValue) => email = newValue,
                  onChanged: (value) {
                    if (value.isNotEmpty) {
                      removeError(error: AppTheme.kEmailNullError);
                    }
                    if (AppTheme.emailValidatorRegExp.hasMatch(value)) {
                      removeError(error: AppTheme.kInvalidEmailError);
                    }
                    setState(() {
                      email = value;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      addError(error: AppTheme.kEmailNullError);
                      return "";
                    } else if (!AppTheme.emailValidatorRegExp.hasMatch(value)) {
                      addError(error: AppTheme.kInvalidEmailError);
                      return "";
                    }
                    return null;
                  },
                  style: TextStyle(
                    fontSize: 14.sp,
                    
                    color: AppTheme.primary,
                  ),
                  decoration: InputDecoration(
                    hintText: "example@beepgo.com",
                    hintStyle: TextStyle(color: AppTheme.normalGrey.withOpacity(0.4), fontSize: 13.sp),
                    suffixIcon: Icon(Icons.email_outlined, color: AppTheme.primary.withOpacity(0.5), size: 20.sp),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 16.w),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                      borderSide: BorderSide(color: AppTheme.lightGrey, width: 1),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                      borderSide: BorderSide(color: AppTheme.lightGrey.withOpacity(0.5), width: 1),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10.r),
                      borderSide: const BorderSide(color: AppTheme.colorSecondary, width: 1.5),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                FormError(errors: errors),
                thisAppModel.resetPasswordLoadingState.loadError == 1 ?
                Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: FormError(errors: [thisAppModel.resetPasswordLoadingState.error]),
                ) : Container(),

                SizedBox(height: 24.h),
                // Reset Button
                SizedBox(
                  height: 52.h,
                  child: ElevatedButton(
                    onPressed: (thisAppModel.resetPasswordLoadingState.inLoading() == true || _resendSeconds > 0)
                        ? null
                        : () {
                            if (_formKey.currentState!.validate()) {
                              _formKey.currentState!.save();
                              KeyboardUtil.hideKeyboard(context);
                              _startResendTimer();
                              thisAppModel.resetPassword(email!, context);
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
                    ),
                    child: thisAppModel.resetPasswordLoadingState.inLoading() == true
                        ? SizedBox(
                            height: 24.h,
                            width: 24.h,
                            child: const CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : _resendSeconds > 0
                            ? Text(
                                translation(context)?.resendInSeconds(_resendSeconds) ??
                                    'Resend in ${_resendSeconds}s',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    translation(context)?.resetPassword ?? 'Send Verification Code',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.sp,
                                      
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 18.sp,
                                  ),
                                ],
                              ),
                  ),
                ),
                SizedBox(height: 24.h),

                // Back to Login Link
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Text(
                    "Back to Sign In",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.colorSecondary,
                      fontSize: 14.sp,
                      
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(height: 60.h),
                // BeepGo logo/text bullet point footer
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 6.r,
                      height: 6.r,
                      decoration: const BoxDecoration(
                        color: AppTheme.colorSecondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      "BeepGo",
                      style: TextStyle(
                        color: AppTheme.normalGrey.withOpacity(0.8),
                        fontSize: 18.sp,
                        
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        });
  }
}
