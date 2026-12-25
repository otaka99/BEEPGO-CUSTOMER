import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/keyboard.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../model/constant.dart';
import '../../model/loading_state.dart';
import '../../main.dart';
import '../languages/language_constants.dart';
import '../screens/pin_code_verification_screen.dart';
import '../screens/sign_in_screen.dart';
import '../screens/terms_conditions_screen.dart';

class SignUpForm extends StatefulWidget {
  final Widget? nextScreen;
  final String? verifiedPhone;
  final String? phoneVerificationToken;

  const SignUpForm(
    this.nextScreen, {
    super.key,
    this.verifiedPhone,
    this.phoneVerificationToken,
  });

  @override
  SignUpFormState createState() => SignUpFormState();
}

class SignUpFormState extends State<SignUpForm> {
  final _formKey = GlobalKey<FormState>();
  String? email, userName;
  String? password;
  String? confirmPassword;
  String? phoneNumber;
  bool acceptTerms = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  bool isLoading = false;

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
  void initState() {
    thisAppModel.signUpLoadingState = LoadingState();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 10.h),
            // Header Image/Logo
            Center(
              child: Image.asset(
                'assets/images/beepgo_logo.png',
                height: 50.h,
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              translation(context)?.newAccount ?? 'Create Account',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 26.sp,
                
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              translation(context)?.signUpText ?? 'Please fill in the form below to create a new account.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.normalGrey,
                fontSize: 13.sp,
                
                fontWeight: FontWeight.w400,
              ),
            ),
            SizedBox(height: 32.h),

            // Form inputs
            _buildInputField(
              label: translation(context)?.userName ?? "Full Name",
              hint: "Enter your full name",
              icon: Icons.person_outline_rounded,
              onSaved: (val) => userName = val,
              validator: (val) {
                if (val == null || val.isEmpty) {
                  return translation(context)?.pleaseEnterYourName ?? "Please enter your name";
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),

            _buildInputField(
              label: translation(context)?.emailAddress ?? "Email Address",
              hint: "example@mail.com",
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              onSaved: (val) => email = AppTheme.cleanEmail(val),
              validator: (val) {
                if (val == null || val.isEmpty) {
                  return translation(context)?.pleaseEnterYourEmail ?? "Please enter email";
                }
                if (!AppTheme.isValidEmail(val)) {
                  return translation(context)?.pleaseEnterValidEmail ?? "Please enter a valid email";
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),

            _buildInputField(
              label: translation(context)?.phoneNumber ?? "Phone Number",
              hint: "01XXXXXXXXX",
              icon: Icons.phone_iphone_rounded,
              keyboardType: TextInputType.phone,
              initialValue: widget.verifiedPhone,
              readOnly: widget.verifiedPhone != null,
              suffix: widget.verifiedPhone != null
                  ? Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, color: Colors.green, size: 16.sp),
                          SizedBox(width: 4.w),
                          Text(
                            Directionality.of(context) == TextDirection.rtl ? "تم التحقق" : "Verified",
                            style: TextStyle(
                              color: Colors.green.shade700,
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    )
                  : null,
              onSaved: (val) => phoneNumber = widget.verifiedPhone ?? val,
              validator: (val) {
                if (widget.verifiedPhone != null) return null;
                if (val == null || val.isEmpty) {
                  return translation(context)?.pleaseEnterPhoneNumber ?? "Please enter phone number";
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),

            _buildInputField(
              label: translation(context)?.password ?? "Password",
              hint: "••••••••",
              icon: Icons.lock_outline_rounded,
              obscure: obscurePassword,
              onSaved: (val) => password = val,
              onChanged: (val) => setState(() => password = val),
              suffix: IconButton(
                icon: Icon(
                  obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: AppTheme.normalGrey,
                ),
                onPressed: () => setState(() => obscurePassword = !obscurePassword),
              ),
              validator: (val) {
                if (val == null || val.isEmpty) {
                  return translation(context)?.pleaseEnterPassword ?? "Please enter password";
                }
                if (val.length < 8) {
                  return translation(context)?.passwordMinLength ?? "Password must be at least 8 characters";
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),

            _buildInputField(
              label: translation(context)?.confirmPassword ?? "Confirm Password",
              hint: "••••••••",
              icon: Icons.lock_outline_rounded,
              obscure: obscureConfirmPassword,
              onSaved: (val) => confirmPassword = val,
              suffix: IconButton(
                icon: Icon(
                  obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: AppTheme.normalGrey,
                ),
                onPressed: () => setState(() => obscureConfirmPassword = !obscureConfirmPassword),
              ),
              validator: (val) {
                if (val == null || val.isEmpty) {
                  return translation(context)?.pleaseConfirmPassword ?? "Please confirm password";
                }
                if (val != password) {
                  return translation(context)?.passwordsDoNotMatch ?? "Passwords do not match";
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),

            // Terms acceptance
            Row(
              children: [
                Checkbox(
                  value: acceptTerms,
                  activeColor: AppTheme.primary,
                  checkColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4.r)),
                  onChanged: (val) => setState(() => acceptTerms = val ?? false),
                ),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => acceptTerms = !acceptTerms),
                        child: Text(
                          isRtl ? "قرأت وأوافق على " : "I have read and agree to the ",
                          style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                        ),
                      ),
                      _termsLink(translation(context)?.termsAndConditions ?? "Terms & Conditions", 0),
                      Text(
                        isRtl ? " و" : " and ",
                        style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                      ),
                      _termsLink(translation(context)?.privacyPolicy ?? "Privacy Policy", 1),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 24.h),

            FormError(errors: errors),
            SizedBox(height: 16.h),

            // Register Button
            SizedBox(
              height: 52.h,
              child: ElevatedButton(
                onPressed: (!acceptTerms || thisAppModel.signUpLoadingState!.inLoading() == true) ? null : () {
                  errors.clear();
                  if (_formKey.currentState!.validate()) {
                    _formKey.currentState!.save();
                    KeyboardUtil.hideKeyboard(context);
                    setState(() {
                      isLoading = true;
                    });

                    thisAppModel
                        .signUp(
                      userName,
                      email,
                      password,
                      phone: widget.verifiedPhone ?? phoneNumber,
                      phoneVerificationToken: widget.phoneVerificationToken,
                    )
                        .then((token) {
                      setState(() {
                        isLoading = false;
                      });
                      if (token != null) {
                        thisAppModel.signUpLoadingState!.setError(0);
                        thisAppModel.signUpLoadingState!.loadState = ScreenState.FINISH;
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
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => MyHomePage(),
                            ),
                            (route) => false,
                          );
                        }
                      } else {
                        if (thisAppModel.signUpLoadingState!.loadError == 1) {
                          errors.clear();
                          addError(error: thisAppModel.signUpLoadingState!.error);
                        }
                      }
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
                  disabledBackgroundColor: AppTheme.gold.withOpacity(0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  elevation: 0,
                ),
                child: thisAppModel.signUpLoadingState!.inLoading() == true
                    ? SizedBox(
                        height: 24.h,
                        width: 24.h,
                        child: const CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Text(
                        translation(context)?.signUp ?? 'Sign Up',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.sp,
                          
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            SizedBox(height: 24.h),

            // Already have account
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Already have an account? ",
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 13.sp,
                    
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => SignInScreen(widget.nextScreen)),
                    );
                  },
                  child: Text(
                    translation(context)?.login ?? "Sign In",
                    style: TextStyle(
                      color: AppTheme.primary,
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
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required IconData icon,
    bool obscure = false,
    bool readOnly = false,
    bool enabled = true,
    String? initialValue,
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
          initialValue: initialValue,
          readOnly: readOnly,
          enabled: enabled,
          obscureText: obscure,
          keyboardType: keyboardType,
          onSaved: onSaved,
          onChanged: onChanged,
          validator: validator,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: readOnly ? FontWeight.bold : FontWeight.normal,
            color: AppTheme.primary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: AppTheme.normalGrey.withOpacity(0.6), fontSize: 13.sp),
            prefixIcon: Icon(icon, color: AppTheme.primary.withOpacity(0.7), size: 20.sp),
            suffixIcon: suffix,
            filled: true,
            fillColor: readOnly ? const Color(0xFFF8FAFC) : Colors.white,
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

  // opens the terms screen on the given tab (0 terms, 1 privacy)
  Widget _termsLink(String text, int tab) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TermsConditionsScreen(initialTab: tab),
          ),
        );
      },
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.sp,
          color: AppTheme.primary,
          fontWeight: FontWeight.bold,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}
