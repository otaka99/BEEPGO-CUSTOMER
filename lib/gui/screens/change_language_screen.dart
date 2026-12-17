import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../main.dart';
import '../../utils/app_theme.dart';
import '../languages/language.dart';
import '../languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';

class ChangeLanguageScreen extends StatefulWidget {
  const ChangeLanguageScreen({super.key});

  @override
  ChangeLanguageScreenState createState() => ChangeLanguageScreenState();
}

class ChangeLanguageScreenState extends State<ChangeLanguageScreen> {
  int chosenLanguage = 0;

  @override
  void initState() {
    getLocale().then((value) {
      for (int i = 0; i < Language.languageList().length; i++) {
        if (Language.languageList()[i].languageCode == value.languageCode) {
          chosenLanguage = i;
          MainApp.setLocale(context, value);
          break;
        }
      }
      setState(() {});
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final languages = Language.languageList();

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: translation(context)?.changeLanguage ?? "Change Language",
        showBackButton: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.all(20.r),
                itemCount: languages.length,
                itemBuilder: (context, index) {
                  final isSelected = chosenLanguage == index;
                  final lang = languages[index];

                  return GestureDetector(
                    onTap: () async {
                      setState(() {
                        chosenLanguage = index;
                      });
                      Locale locale = await setLocale(lang.languageCode);
                      if (mounted) {
                        MainApp.setLocale(context, locale);
                      }
                    },
                    child: Container(
                      margin: EdgeInsets.only(bottom: 16.h),
                      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: isSelected ? AppTheme.gold : const Color(0xFFEFF2F6),
                          width: isSelected ? 2.w : 1.w,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isSelected
                                ? AppTheme.gold.withOpacity(0.04)
                                : Colors.black.withOpacity(0.02),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          // Flag Circle
                          Container(
                            width: 44.r,
                            height: 44.r,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppTheme.backgroundColor,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              lang.flag,
                              style: TextStyle(fontSize: 22.sp),
                            ),
                          ),
                          SizedBox(width: 16.w),

                          // Language Info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lang.name,
                                  style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primary,
                                  ),
                                ),
                                SizedBox(height: 2.h),
                                Text(
                                  (Directionality.of(context) == TextDirection.rtl
                                          ? const {'ar': 'العربية', 'en': 'الإنجليزية'}
                                          : const {'ar': 'Arabic', 'en': 'English'})[lang.languageCode] ?? lang.name,
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: AppTheme.normalGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Selected Indicator Check Circle
                          Container(
                            width: 24.r,
                            height: 24.r,
                            decoration: BoxDecoration(
                              color: isSelected ? AppTheme.primary : Colors.transparent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected ? AppTheme.primary : const Color(0xFFD0D7DE),
                                width: 2.w,
                              ),
                            ),
                            child: isSelected
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 14.sp,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Decorative Banner at bottom
            Container(
              margin: EdgeInsets.all(20.r),
              padding: EdgeInsets.all(20.r),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primary, AppTheme.primary.withOpacity(0.9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20.r),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withOpacity(0.15),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.public_rounded,
                      color: AppTheme.gold,
                      size: 28.sp,
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Directionality.of(context) == TextDirection.rtl
                              ? "خدمة BeepGo العالمية"
                              : "BeepGo Global Service",
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          Directionality.of(context) == TextDirection.rtl
                              ? "اختر لغتك المفضلة. سيتم تطبيق التغييرات فوراً على التطبيق بالكامل."
                              : "Select your preferred language. Changes will apply immediately across the entire app.",
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.white.withOpacity(0.7),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}