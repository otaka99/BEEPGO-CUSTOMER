import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:beepgo_customer/gui/screens/sign_up_screen.dart';
import 'package:beepgo_customer/gui/widgets/app_bar.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/keyboard.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

class CustomerPhoneOtpScreen extends StatefulWidget {
  final String phone;
  final Widget? nextScreen;

  const CustomerPhoneOtpScreen({
    super.key,
    required this.phone,
    this.nextScreen,
  });

  @override
  State<CustomerPhoneOtpScreen> createState() => _CustomerPhoneOtpScreenState();
}

class _CustomerPhoneOtpScreenState extends State<CustomerPhoneOtpScreen> {
  final TextEditingController _otpController = TextEditingController();
  final StreamController<ErrorAnimationType> _errorController = StreamController<ErrorAnimationType>();
  final ThisApplicationViewModel _viewModel = serviceLocator<ThisApplicationViewModel>();

  String _currentOtp = "";
  bool _isLoading = false;
  bool _isResending = false;
  String? _errorMessage;

  int _resendSeconds = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startResendTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _errorController.close();
    super.dispose();
  }

  void _startResendTimer() {
    setState(() {
      _resendSeconds = 60;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_resendSeconds > 0) {
        setState(() {
          _resendSeconds--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _resendOtp() async {
    if (_resendSeconds > 0 || _isResending) return;

    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    final result = await _viewModel.sendPhoneOtp(widget.phone);

    if (!mounted) return;

    setState(() {
      _isResending = false;
    });

    if (result != null && result['success'] == true) {
      _startResendTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Directionality.of(context) == TextDirection.rtl
                ? "تم إعادة إرسال رمز التحقق عبر واتساب"
                : "Verification code resent via WhatsApp",
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      setState(() {
        _errorMessage = _viewModel.sendPhoneOtpLoadingState.error ??
            (Directionality.of(context) == TextDirection.rtl
                ? "تعذر إعادة إرسال الرمز"
                : "Failed to resend verification code");
      });
    }
  }

  void _verifyOtp() async {
    if (_currentOtp.length != 6) {
      _errorController.add(ErrorAnimationType.shake);
      setState(() {
        _errorMessage = Directionality.of(context) == TextDirection.rtl
            ? "يرجى إدخال رمز التحقق المكون من 6 أرقام"
            : "Please enter the 6-digit verification code";
      });
      return;
    }

    KeyboardUtil.hideKeyboard(context);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _viewModel.verifyPhoneOtp(widget.phone, _currentOtp);

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (result != null && result['verified'] == true && result['phone_verification_token'] != null) {
      final token = result['phone_verification_token'].toString();
      final canonicalPhone = result['phone']?.toString() ?? widget.phone;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => SignUpScreen(
            widget.nextScreen,
            verifiedPhone: canonicalPhone,
            phoneVerificationToken: token,
          ),
        ),
      );
    } else {
      _errorController.add(ErrorAnimationType.shake);
      setState(() {
        _errorMessage = _viewModel.verifyPhoneOtpLoadingState.error ??
            (Directionality.of(context) == TextDirection.rtl
                ? "رمز التحقق غير صحيح أو منتهي الصلاحية"
                : "Invalid or expired verification code");
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: buildAppBar(context, isRtl ? "تأكيد الرمز" : "Confirm Code"),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 20.h),
              Center(
                child: Container(
                  width: 70.w,
                  height: 70.w,
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Colors.green.shade700,
                    size: 36.sp,
                  ),
                ),
              ),
              SizedBox(height: 24.h),

              Text(
                isRtl ? "أدخل رمز التحقق" : "Enter Verification Code",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 10.h),

              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 13.sp,
                    height: 1.5,
                  ),
                  children: [
                    TextSpan(
                      text: isRtl
                          ? "تم إرسال رمز التحقق المكون من 6 أرقام عبر واتساب إلى:\n"
                          : "A 6-digit verification code was sent via WhatsApp to:\n",
                    ),
                    TextSpan(
                      text: widget.phone,
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15.sp,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 32.h),

              // PIN Code Fields
              Directionality(
                textDirection: TextDirection.ltr,
                child: PinCodeTextField(
                  appContext: context,
                  length: 6,
                  controller: _otpController,
                  errorAnimationController: _errorController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  animationType: AnimationType.fade,
                  autoFocus: true,
                  pinTheme: PinTheme(
                    shape: PinCodeFieldShape.box,
                    borderRadius: BorderRadius.circular(10.r),
                    fieldHeight: 48.h,
                    fieldWidth: 42.w,
                    activeFillColor: Colors.white,
                    inactiveFillColor: Colors.white,
                    selectedFillColor: Colors.white,
                    activeColor: AppTheme.primary,
                    inactiveColor: const Color(0xFFDCDFE6),
                    selectedColor: AppTheme.primary,
                  ),
                  enableActiveFill: true,
                  cursorColor: AppTheme.primary,
                  textStyle: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                  onChanged: (value) {
                    setState(() {
                      _currentOtp = value;
                    });
                    if (value.length == 6) {
                      _verifyOtp();
                    }
                  },
                ),
              ),

              if (_errorMessage != null) ...[
                SizedBox(height: 16.h),
                Container(
                  padding: EdgeInsets.all(12.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: const Color(0xFFF87171)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: Colors.red, size: 20.sp),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              SizedBox(height: 24.h),

              // Verify Button
              SizedBox(
                height: 52.h,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? SizedBox(
                          height: 24.h,
                          width: 24.h,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          isRtl ? "تأكيد الرمز والمتابعة" : "Verify & Continue",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              SizedBox(height: 24.h),

              // Resend Section
              Center(
                child: _resendSeconds > 0
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.timer_outlined, size: 16.sp, color: AppTheme.normalGrey),
                          SizedBox(width: 6.w),
                          Text(
                            isRtl
                                ? "إعادة الإرسال متاحة بعد ${_resendSeconds} ثانية"
                                : "Resend code in ${_resendSeconds}s",
                            style: TextStyle(
                              color: AppTheme.normalGrey,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      )
                    : TextButton.icon(
                        onPressed: _isResending ? null : _resendOtp,
                        icon: _isResending
                            ? SizedBox(
                                width: 14.w,
                                height: 14.w,
                                child: const CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(Icons.refresh_rounded, size: 18.sp, color: AppTheme.primary),
                        label: Text(
                          isRtl ? "إعادة إرسال رمز التحقق" : "Resend Verification Code",
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
