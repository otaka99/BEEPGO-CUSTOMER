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
    backgroundColor: AppTheme.backgroundColor,
    iconTheme: const IconThemeData(
      color: AppTheme.colorSecondary,
    ),
    actions: [
      right ?? Container(),
    ],
    leading: const AnimatedBackButton(),
    elevation: 0,
    title: AutoScrollingHeaderTitle(
      text: title,
      style: titleStyle ?? AppTheme.title,
      textDirection: textDirection ?? (MainApp.isRtl(context) ? TextDirection.rtl : TextDirection.ltr),
    ),
  );
}