import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/main.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// First onboarding step: the customer picks Arabic or English before anything else.
/// Shown once; the choice is saved and can be changed later from More → Change language.
class LanguageSelectScreen extends StatefulWidget {
  /// Where to go after the choice (the onboarding pages or sign-in).
  final Widget next;

  const LanguageSelectScreen({super.key, required this.next});

  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}

class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  String _code = ARABIC;
  bool _saving = false;

  Future<void> _continue() async {
    setState(() => _saving = true);
    final locale = await setLocale(_code);
    if (!mounted) return;
    MainApp.setLocale(context, locale);
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => widget.next));
  }

  @override
  Widget build(BuildContext context) {
    final ar = _code == ARABIC;
    return Directionality(
      // preview the chosen direction right away
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppTheme.primary, Color(0xFF061B40)],
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28.r)),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24.w, 36.h, 24.w, 32.h),
                  child: Column(
                    children: [
                      Container(
                        width: 64.r,
                        height: 64.r,
                        decoration: BoxDecoration(
                          color: AppTheme.gold,
                          borderRadius: BorderRadius.circular(18.r),
                        ),
                        child: Icon(Icons.translate_rounded, color: AppTheme.primary, size: 32.sp),
                      ),
                      SizedBox(height: 18.h),
                      // both languages, so the screen reads for everyone
                      Text(
                        'اختر لغتك',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'Choose your language',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: 28.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: Column(
                children: [
                  _option(ARABIC, 'العربية', 'Arabic'),
                  SizedBox(height: 12.h),
                  _option(ENGLISH, 'English', 'الإنجليزية'),
                ],
              ),
            ),
            const Spacer(),
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
                child: Column(
                  children: [
                    Text(
                      ar ? 'يمكنك تغيير اللغة لاحقاً من الإعدادات' : 'You can change it later in Settings',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey),
                    ),
                    SizedBox(height: 12.h),
                    SizedBox(
                      height: 54.h,
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _continue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.gold,
                          foregroundColor: AppTheme.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                        ),
                        child: _saving
                            ? SizedBox(
                                width: 22.r,
                                height: 22.r,
                                child: const CircularProgressIndicator(strokeWidth: 2.4, color: AppTheme.primary),
                              )
                            : Text(
                                ar ? 'متابعة' : 'Continue',
                                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(String code, String title, String subtitle) {
    final selected = _code == code;
    return Semantics(
      selected: selected,
      button: true,
      label: title,
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: () => setState(() => _code = code),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF6E5) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: selected ? AppTheme.gold : AppTheme.primary.withValues(alpha: 0.12),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42.r,
                height: 42.r,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  code == ARABIC ? 'ع' : 'En',
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800, color: AppTheme.gold),
                ),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey)),
                    SizedBox(height: 2.h),
                    Text(subtitle, style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey)),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: selected ? AppTheme.gold : AppTheme.primary.withValues(alpha: 0.3),
                size: 24.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
