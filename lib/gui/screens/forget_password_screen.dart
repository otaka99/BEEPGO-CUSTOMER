
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_auth_header.dart';
import 'package:beepgo_customer/gui/widgets/forget_password_widget.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class ForgetPasswordScreen extends StatefulWidget {
  final Widget? nextScreen;
  const ForgetPasswordScreen(this.nextScreen, {super.key});

  @override
  ForgetPasswordScreenState createState() => ForgetPasswordScreenState();
}

class ForgetPasswordScreenState extends State<ForgetPasswordScreen> {

  ThisApplicationViewModel thisAppModel =
      serviceLocator<ThisApplicationViewModel>();

  List<bool> isLoading = [false, false, false, false];

  final List<String> errors = [];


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
      body: bodyContent(widget.nextScreen),
    );
  }

  bodyContent(Widget? nextScreen) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BeepGoAuthHeader(
            showBack: true,
            icon: Icons.vpn_key_rounded,
            title: translation(context)?.forgetPassword ?? 'Forgot Password',
            subtitle: isRtl
                ? "أدخل بريدك الإلكتروني وسنرسل لك رمز التحقق."
                : "Enter your email address and we'll send you a verification code.",
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ForgetPasswordWidget(nextScreen),
                FormError(errors: errors),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
