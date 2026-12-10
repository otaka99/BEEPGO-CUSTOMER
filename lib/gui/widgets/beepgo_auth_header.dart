import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Logo recolour used on navy: navy strokes turn white, the gold `Go` stays gold.
const ColorFilter _kOnNavyLogoFilter = ColorFilter.matrix(<double>[
  1.0, 0.0, 2.4, 0.0, 0.0,
  0.0, 1.0, 2.1, 0.0, 0.0,
  0.0, 0.0, 2.5, 0.0, 0.0,
  0.0, 0.0, 0.0, 1.0, 0.0,
]);

/// Navy header for the signed-out screens (sign in, sign up, phone check, password),
/// matching the navy headers of the booking flow.
class BeepGoAuthHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool showBack;
  final IconData? icon;

  const BeepGoAuthHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20.w, top + 12.h, 20.w, 28.h),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, AppTheme.darkPrimary],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28.r)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 40.r,
            child: Row(
              children: [
                if (showBack)
                  Semantics(
                    button: true,
                    label: 'رجوع',
                    child: GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: Container(
                        width: 40.r,
                        height: 40.r,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20.sp),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ColorFiltered(
            colorFilter: _kOnNavyLogoFilter,
            child: Image.asset('assets/images/beepgo_logo.png', height: 56.h, fit: BoxFit.contain),
          ),
          SizedBox(height: 14.h),
          if (icon != null) ...[
            Container(
              width: 52.r,
              height: 52.r,
              decoration: BoxDecoration(
                color: AppTheme.gold,
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Icon(icon, color: AppTheme.primary, size: 26.sp),
            ),
            SizedBox(height: 12.h),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 24.sp, fontWeight: FontWeight.w800),
          ),
          if (subtitle != null) ...[
            SizedBox(height: 6.h),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 13.sp, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }
}
