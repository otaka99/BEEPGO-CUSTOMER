
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:beepgo_customer/gui/screens/forget_password_screen.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/keyboard.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:beepgo_customer/main.dart';
import '../../model/constant.dart';
import '../../model/loading_state.dart';
import '../languages/language_constants.dart';
import '../screens/pin_code_verification_screen.dart';
import '../screens/customer_phone_verification_screen.dart';
import 'form_error.dart';

class SignInWithEmailPasswordForm extends StatefulWidget {
  final Widget? nextScreen;

  const SignInWithEmailPasswordForm(this.nextScreen, {super.key});

  @override
  SignInWithEmailPasswordFormState createState() => SignInWithEmailPasswordFormState();
}

class SignInWithEmailPasswordFormState extends State<SignInWithEmailPasswordForm> {
  final _formKey = GlobalKey<FormState>();
  String? email;
  String? password;
  bool remember = false;
  bool isLoading = false;
  bool obscurePassword = true;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  bool rememberMe=false;

  static const int _maxFailedAttempts = 5;
  static const int _lockoutDurationSeconds = 60;
  static const String _failedAttemptsKey = 'login_failed_attempts';
  static const String _lockoutUntilKey = 'login_lockout_until_ms';

  int _failedAttempts = 0;
  int _lockoutSecondsRemaining = 0;
  Timer? _lockoutTimer;

  bool get _isLockedOut => _lockoutSecondsRemaining > 0;

  @override
  void initState() {
    thisAppModel.signInLoadingState = LoadingState();
    super.initState();
    _loadThrottleState();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadThrottleState() async {
    final prefs = await SharedPreferences.getInstance();
    final attempts = prefs.getInt(_failedAttemptsKey) ?? 0;
    final lockoutUntilMs = prefs.getInt(_lockoutUntilKey) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final remaining = ((lockoutUntilMs - nowMs) / 1000).ceil();

    if (!mounted) return;
    if (remaining > 0) {
      setState(() {
        _failedAttempts = attempts;
        _lockoutSecondsRemaining = remaining;
      });
      _startLockoutTimer(lockoutUntilMs);
    } else if (lockoutUntilMs > 0) {
      await prefs.remove(_lockoutUntilKey);
      await prefs.setInt(_failedAttemptsKey, 0);
      if (!mounted) return;
      setState(() {
        _failedAttempts = 0;
        _lockoutSecondsRemaining = 0;
      });
    } else {
      setState(() {
        _failedAttempts = attempts;
      });
    }
  }

  void _startLockoutTimer(int lockoutUntilMs) {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final remaining = ((lockoutUntilMs - nowMs) / 1000).ceil();
      if (remaining > 0) {
        setState(() {
          _lockoutSecondsRemaining = remaining;
        });
      } else {
        timer.cancel();
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_lockoutUntilKey);
        await prefs.setInt(_failedAttemptsKey, 0);
        if (!mounted) return;
        setState(() {
          _failedAttempts = 0;
          _lockoutSecondsRemaining = 0;
        });
      }
    });
  }

  Future<void> _recordFailedAttempt() async {
    final prefs = await SharedPreferences.getInstance();
    _failedAttempts += 1;
    await prefs.setInt(_failedAttemptsKey, _failedAttempts);
    if (_failedAttempts >= _maxFailedAttempts) {
      final lockoutUntilMs = DateTime.now()
          .add(const Duration(seconds: _lockoutDurationSeconds))
          .millisecondsSinceEpoch;
      await prefs.setInt(_lockoutUntilKey, lockoutUntilMs);
      if (!mounted) return;
      setState(() {
        _lockoutSecondsRemaining = _lockoutDurationSeconds;
      });
      _startLockoutTimer(lockoutUntilMs);
    }
  }

  Future<void> _resetThrottleState() async {
    _lockoutTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_failedAttemptsKey);
    await prefs.remove(_lockoutUntilKey);
    if (!mounted) return;
    setState(() {
      _failedAttempts = 0;
      _lockoutSecondsRemaining = 0;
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
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 30.h),
                // Header Logo
                Center(
                  child: Image.asset(
                    'assets/images/beepgo_logo.png',
                    height: 55.h,
                    fit: BoxFit.contain,
                  ),
                ),
                SizedBox(height: 24.h),
                Text(
                  translation(context)?.welcomeBack ?? 'Welcome Back',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 26.sp,
                    
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  translation(context)?.pleaseSignInToContinue ?? "Please sign in to your account to continue.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                SizedBox(height: 32.h),

                // Email field
                _buildInputField(
                  label: translation(context)?.emailAddress ?? "Email Address",
                  hint: "example@beepgo.com",
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  onSaved: (newValue) => email = newValue,
                  onChanged: (value) {
                    if (value != null && value.isNotEmpty) {
                      removeError(error: AppTheme.kEmailNullError);
                    }
                    if (value != null && AppTheme.emailValidatorRegExp.hasMatch(value)) {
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
                ),
                SizedBox(height: 20.h),

                // Password field
                _buildInputField(
                  label: translation(context)?.password ?? "Password",
                  hint: "••••••••",
                  icon: Icons.lock_outline_rounded,
                  obscure: obscurePassword,
                  onSaved: (newValue) => password = newValue,
                  onChanged: (value) {
                    if (value != null && value.isNotEmpty) {
                      removeError(error: AppTheme.kPassNullError);
                    }
                    if (value != null && value.length >= 8) {
                      removeError(error: AppTheme.kShortPassError);
                    }
                    setState(() {
                      password = value;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      addError(error: AppTheme.kPassNullError);
                      return "";
                    } else if (value.length < 8) {
                      addError(error: AppTheme.kShortPassError);
                      return "";
                    }
                    return null;
                  },
                  suffix: IconButton(
                    icon: Icon(
                      obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      color: AppTheme.normalGrey,
                    ),
                    onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  ),
                ),
                SizedBox(height: 16.h),

                // Remember me and Forgot Password
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 24.w,
                            height: 24.h,
                            child: Checkbox(
                              value: rememberMe,
                              activeColor: AppTheme.colorSecondary,
                              checkColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4.r)),
                              onChanged: (value) {
                                setState(() {
                                  rememberMe = value ?? false;
                                });
                              },
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              translation(context)?.rememberMe ?? 'Remember me',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: rememberMe ? AppTheme.primary : AppTheme.normalGrey,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8.w),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ForgetPasswordScreen(null),
                        ),
                      ),
                      child: Text(
                        translation(context)?.forgetPassword ?? 'Forgot Password?',
                        style: TextStyle(
                          color: AppTheme.colorSecondary,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24.h),

                FormError(errors: errors),
                SizedBox(height: 16.h),

                // Sign In Button
                SizedBox(
                  height: 52.h,
                  child: ElevatedButton(
                    onPressed: (isLoading || _isLockedOut) ? null : () {
                      errors.clear();
                      if (_formKey.currentState!.validate()) {
                        _formKey.currentState!.save();
                        KeyboardUtil.hideKeyboard(context);
                        setState(() {
                          isLoading = true;
                        });

                        thisAppModel.signIn(email, password).then((token) async {
                          if (!mounted) return;
                          setState(() {
                            isLoading = false;
                          });
                          if (token != null) {
                            await _resetThrottleState();
                            if (!context.mounted) return;
                            thisAppModel.signInLoadingState!.setError(0);
                            thisAppModel.signInLoadingState!.loadState = ScreenState.FINISH;
                            if (thisAppModel.settings?.otpRequired == true) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => PinCodeVerificationScreen(
                                    emailAddress: email,
                                    nextScreen: widget.nextScreen,
                                  ),
                                ),
                              );
                            } else {
                              if (widget.nextScreen != null) {
                                Navigator.popUntil(context, (route) => route.isFirst);
                              } else if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (context) => MyHomePage()),
                                  (route) => false,
                                );
                              }
                            }
                          } else {
                            await _recordFailedAttempt();
                            if (!mounted) return;
                            if (thisAppModel.signInLoadingState!.loadError == 1) {
                              errors.clear();
                              addError(error: thisAppModel.signInLoadingState!.error);
                            }
                          }
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
                    ),
                    child: isLoading
                        ? SizedBox(
                            height: 24.h,
                            width: 24.h,
                            child: const CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            _isLockedOut
                                ? (translation(context)?.tooManyLoginAttemptsWait(_lockoutSecondsRemaining) ??
                                    'Too many failed attempts. Try again in ${_lockoutSecondsRemaining}s')
                                : (translation(context)?.login ?? 'Sign In'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: _isLockedOut ? 13.sp : 16.sp,
                              
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                SizedBox(height: 32.h),

                // Register Navigation Link
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      translation(context)?.dontHaveAccount ?? "Don't have an account? ",
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 13.sp,
                        
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CustomerPhoneVerificationScreen(widget.nextScreen),
                          ),
                        );
                      },
                      child: Text(
                        translation(context)?.signUp ?? "Sign Up",
                        style: TextStyle(
                          color: AppTheme.colorSecondary,
                          fontSize: 13.sp,
                          
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required IconData icon,
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
    required FormFieldSetter<String> onSaved,
    FormFieldSetter<String>? onChanged,
    required FormFieldValidator<String> validator,
    Widget? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 13.sp,
            
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 6.h),
        TextFormField(
          obscureText: obscure,
          keyboardType: keyboardType,
          onSaved: onSaved,
          onChanged: onChanged,
          validator: validator,
          style: TextStyle(
            fontSize: 14.sp,
            
            color: AppTheme.primary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: AppTheme.normalGrey.withOpacity(0.6), fontSize: 13.sp),
            prefixIcon: Icon(icon, color: AppTheme.primary.withOpacity(0.7), size: 20.sp),
            suffixIcon: suffix,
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10.r),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10.r),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
            errorStyle: const TextStyle(height: 0),
          ),
        ),
      ],
    );
  }
  void signIn(String provider) {
    // Social login (Google/Apple) disabled on iOS; email/password only.
    if (Platform.isIOS) return;

    setState(() {
      errors.clear();
    });

    Future<String?>? result;

    int idx = 0;

    switch (provider) {
      case "Google":
        idx = 0;
        break;
      case "Facebook":
        idx = 1;
        break;
      case "Twitter":
        idx = 2;
        break;
      case "Apple":
        idx = 3;
        break;
    }

    if (isLoading) return;

    setState(() {
      isLoading = true;
    });

    switch (provider) {
      case "Google":
        result = thisAppModel.authWithGoogle(false);
        break;
      case "Facebook":
        result = thisAppModel.authWithFacebook(false);
        break;
      case "Twitter":
        result = thisAppModel.authWithTwitter(false);
        break;
      case "Apple":
        result = thisAppModel.authWithApple(false);
        break;
    }

    if (result == null) return;

    result.then((token) {
      setState(() {
        isLoading = false;
      });
      if (token != null) {
        if (widget.nextScreen != null) {
          Navigator.pushReplacement(
              context, MaterialPageRoute(builder: (context) => widget.nextScreen!));
        } else {
          Navigator.pop(context);
        }
      } else {
        if (thisAppModel.signInLoadingState?.loadError == 1) {
          errors.clear();
          addError(error: thisAppModel.signInLoadingState?.error);
        }
      }
    });
  }

}
