import 'package:beepgo_customer/gui/widgets/animated_back_button.dart';
import 'package:beepgo_customer/main.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/auto_scrolling_header_title.dart';

AppBar buildAppBar(BuildContext context, String title, {Widget? left, Widget? right, TextDirection? textDirection, TextStyle? titleStyle}) {
  return AppBar(
    centerTitle: true,
    toolbarHeight: 65,
    leadingWidth: 65,
    // navy bar: white title, back button = white circle with a navy arrow (gold-on-white icons were 2.1:1)
    backgroundColor: AppTheme.primary,
    surfaceTintColor: Colors.transparent,
    iconTheme: const IconThemeData(
      color: AppTheme.primary,
    ),
    actions: [
      right ?? Container(),
    ],
    leading: const AnimatedBackButton(),
    elevation: 0,
    title: AutoScrollingHeaderTitle(
      text: title,
      style: titleStyle ?? AppTheme.title.copyWith(color: Colors.white, fontSize: 20),
      textDirection: textDirection ?? (MainApp.isRtl(context) ? TextDirection.rtl : TextDirection.ltr),
    ),
  );
}