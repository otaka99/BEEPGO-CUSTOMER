import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/gui/screens/customer_phone_otp_screen.dart';
import 'package:beepgo_customer/gui/widgets/app_bar.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/keyboard.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

class CustomerPhoneVerificationScreen extends StatefulWidget {
  final Widget? nextScreen;

  const CustomerPhoneVerificationScreen(this.nextScreen, {super.key});

  @override
  State<CustomerPhoneVerificationScreen> createState() => _CustomerPhoneVerificationScreenState();
}

class _CustomerPhoneVerificationScreenState extends State<CustomerPhoneVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _phoneController = TextEditingController();
  final ThisApplicationViewModel _viewModel = serviceLocator<ThisApplicationViewModel>();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _sendOtp() async {
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    KeyboardUtil.hideKeyboard(context);

    String inputPhone = _phoneController.text.trim();

    setState(() {
      _isLoading = true;
    });

    final result = await _viewModel.sendPhoneOtp(inputPhone);

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (result != null && result['success'] == true) {
      final canonicalPhone = result['phone'] ?? inputPhone;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CustomerPhoneOtpScreen(
            phone: canonicalPhone,
            nextScreen: widget.nextScreen,
          ),
        ),
      );
    } else {
      setState(() {
        _errorMessage = _viewModel.sendPhoneOtpLoadingState.error ??
            (Directionality.of(context) == TextDirection.rtl
                ? "تعذر إرسال رمز التحقق. يرجى المحاولة لاحقاً."
                : "Failed to send verification code. Please try again.");
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: buildAppBar(context, isRtl ? "التحقق من الهاتف" : "Phone Verification"),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 20.h),
                // Logo & Header Icon
                Center(
                  child: Container(
                    width: 70.w,
                    height: 70.w,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.phone_android_rounded,
                      color: AppTheme.primary,
                      size: 36.sp,
                    ),
                  ),
                ),
                SizedBox(height: 24.h),

                Text(
                  isRtl ? "تحقق من رقم الموبايل" : "Verify Mobile Number",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 24.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8.h),

                Text(
                  isRtl
                      ? "أدخل رقم الموبايل لتلقي رمز التحقق عبر واتساب لإكمال إنشاء الحساب."
                      : "Enter your mobile number to receive a verification code via WhatsApp to complete sign up.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 13.sp,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 32.h),

                // Phone Input Card
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRtl ? "رقم الموبايل (مصر)" : "Mobile Number (Egypt)",
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: InputDecoration(
                        hintText: "01XXXXXXXXX",
                        hintStyle: TextStyle(
                          color: AppTheme.normalGrey.withValues(alpha: 0.6),
                          fontSize: 15.sp,
                        ),
                        prefixIcon: Container(
                          padding: EdgeInsets.symmetric(horizontal: 12.w),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "🇪🇬 +20",
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primary,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Container(
                                width: 1.w,
                                height: 20.h,
                                color: const Color(0xFFDCDFE6),
                              ),
                            ],
                          ),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(color: AppTheme.primary, width: 1.5),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return isRtl ? "يرجى إدخال رقم الموبايل" : "Please enter mobile number";
                        }
                        final clean = val.trim();
                        if (!RegExp(r'^01[0-9]{9}$').hasMatch(clean)) {
                          return isRtl
                              ? "يجب أن يتكون الرقم من 11 رقماً ويبدأ بـ 01"
                              : "Must be 11 digits starting with 01 (e.g. 01271665182)";
                        }
                        return null;
                      },
                    ),
                  ],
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

                SizedBox(height: 32.h),

                // Submit Button
                SizedBox(
                  height: 52.h,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _sendOtp,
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
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                isRtl ? "إرسال رمز التحقق" : "Send Verification Code",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Icon(
                                isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 18.sp,
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
