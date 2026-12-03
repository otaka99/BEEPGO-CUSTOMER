import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/sign_up_widget.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

import '../../utils/app_theme.dart';

class SignUpWithEmailPasswordForm extends StatefulWidget {
  final Widget? nextScreen;
  final String? verifiedPhone;
  final String? phoneVerificationToken;

  const SignUpWithEmailPasswordForm(
    this.nextScreen, {
    super.key,
    this.verifiedPhone,
    this.phoneVerificationToken,
  });

  @override
  SignUpWithEmailPasswordFormState createState() => SignUpWithEmailPasswordFormState();
}

class SignUpWithEmailPasswordFormState extends State<SignUpWithEmailPasswordForm> {
  String? email;
  String? password;
  bool remember = false;
  bool isLoading = false;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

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
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: SignUpForm(
            widget.nextScreen,
            verifiedPhone: widget.verifiedPhone,
            phoneVerificationToken: widget.phoneVerificationToken,
          ),
        ),
      )
    );
  }
}
