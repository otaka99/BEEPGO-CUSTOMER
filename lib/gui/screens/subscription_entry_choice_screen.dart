import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/notifications_screen.dart';
import 'package:beepgo_customer/gui/screens/subscription_discovery_screen.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

class SubscriptionEntryChoiceScreen extends StatelessWidget {
  final bool isTab;

  const SubscriptionEntryChoiceScreen({
    super.key,
    this.isTab = true,
  });

  void _openFixedRouteSubscription(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SubscriptionDiscoveryScreen(isTab: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    final unseenCount = serviceLocator<ThisApplicationViewModel>().unseenNotificationsCount;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  // Navy Hero Header
                  Container(
                    height: MediaQuery.of(context).padding.top + 200.h,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF082C69), // Navy primary
                          Color(0xFF061B40), // Dark navy
                        ],
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row 1: Logo & Back / Notifications
                        Row(
                          children: [
                            Image.asset(
                              'assets/images/beepgo_logo.png',
                              height: 32.h,
                              fit: BoxFit.contain,
                              color: Colors.white,
                              colorBlendMode: BlendMode.srcIn,
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () {
                                if (isTab) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                                  );
                                } else {
                                  Navigator.pop(context);
                                }
                              },
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(8.r),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(10.r),
                                    ),
                                    child: Icon(
                                      isTab
                                          ? Icons.notifications_none_rounded
                                          : (isRtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded),
                                      color: Colors.white,
                                      size: 20.sp,
                                    ),
                                  ),
                                  if (isTab && unseenCount > 0)
                                    PositionedDirectional(
                                      top: -2.h,
                                      end: -2.w,
                                      child: Container(
                                        width: 9.r,
                                        height: 9.r,
                                        decoration: const BoxDecoration(
                                          color: _gold,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 16.h),
                        // Row 2: Title & Subtitle
                        Text(
                          isRtl ? 'الاشتراكات' : 'Subscriptions',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          isRtl
                              ? 'اختر نوع الاشتراك المناسب لأسلوب تنقلك'
                              : 'Choose the subscription that fits how you travel',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 12.5.sp,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // White Panel with Subscription Type Cards
                  Container(
                    margin: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 160.h, 16.w, 0),
                    padding: EdgeInsets.all(14.r),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20.r),
                      boxShadow: [
                        BoxShadow(
                          color: _navy.withOpacity(0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Card 1: Fixed Route Subscription (Active & Selected)
                              Expanded(
                                child: _buildOptionCard(
                                  title: isRtl ? 'اشتراك على مسار ثابت' : 'Fixed Route Subscription',
                                  subtitle: isRtl
                                      ? 'مثالي لروتينك اليومي على نفس المسار بسعر أفضل.'
                                      : 'Ideal for your daily routine on the same route at a better price.',
                                  icon: Icons.route_rounded,
                                  isActive: true,
                                  isSelected: true,
                                  onTap: () => _openFixedRouteSubscription(context),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              // Card 2: Flexible Subscription (Coming Soon)
                              Expanded(
                                child: _buildOptionCard(
                                  title: isRtl ? 'اشتراك مرن للرحلات' : 'Flexible Trips Subscription',
                                  subtitle: isRtl
                                      ? 'مرونة كاملة للتنقل يومياً بين مسارات مختلفة حسب احتياجك.'
                                      : 'Full flexibility to travel daily across different routes.',
                                  icon: Icons.alt_route_rounded,
                                  isActive: false,
                                  isSelected: false,
                                  badgeText: translation(context)?.comingSoon ?? (isRtl ? 'قريباً' : 'Coming soon'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 12.h),
                        // Info Note
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 26.r,
                                height: 26.r,
                                decoration: const BoxDecoration(
                                  color: _navy,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.info_outline_rounded, color: Colors.white, size: 16.sp),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    style: TextStyle(fontSize: 11.5.sp, color: _neutral, height: 1.5),
                                    children: isRtl
                                        ? [
                                            const TextSpan(text: 'الاشتراكات لدينا مبنية على '),
                                            TextSpan(
                                              text: 'المسارات والرحلات،',
                                              style: TextStyle(fontWeight: FontWeight.w800, color: _txtPrimary),
                                            ),
                                            const TextSpan(text: ' وليس على نقاط الصعود أو النزول.'),
                                          ]
                                        : [
                                            const TextSpan(text: 'Our subscriptions are built on '),
                                            TextSpan(
                                              text: 'routes and trips,',
                                              style: TextStyle(fontWeight: FontWeight.w800, color: _txtPrimary),
                                            ),
                                            const TextSpan(text: ' not on boarding or drop-off points.'),
                                          ],
                                  ),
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

              // Continue Button
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 24.h),
                child: SizedBox(
                  height: 52.h,
                  child: ElevatedButton(
                    onPressed: () => _openFixedRouteSubscription(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: AppTheme.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isRtl ? 'عرض المسارات المتاحة' : 'Browse Available Routes',
                          style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: AppTheme.primary),
                        ),
                        SizedBox(width: 8.w),
                        Icon(
                          isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                          color: AppTheme.primary,
                          size: 18.sp,
                        ),
                      ],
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

  Widget _buildOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isActive,
    required bool isSelected,
    String? badgeText,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16.r),
        child: Container(
          padding: EdgeInsets.fromLTRB(10.w, 14.h, 10.w, 12.h),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFFFBF2) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isSelected ? _gold : const Color(0xFFE2E8F0),
              width: isSelected ? 1.6 : 1.1,
            ),
          ),
          child: Column(
            children: [
              // Icon Circle
              Container(
                width: 58.r,
                height: 58.r,
                decoration: BoxDecoration(
                  color: isActive ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 28.sp,
                  color: isActive ? _gold : _neutral.withOpacity(0.6),
                ),
              ),
              SizedBox(height: 10.h),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                  color: isActive ? _txtPrimary : _neutral,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.sp,
                  color: _neutral,
                  height: 1.45,
                ),
              ),
              const Spacer(),
              SizedBox(height: 10.h),
              if (badgeText != null)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: _gold.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                  ),
                )
              else
                Container(
                  width: 22.r,
                  height: 22.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? _gold : Colors.transparent,
                    border: Border.all(color: isSelected ? _gold : const Color(0xFFCBD5E1), width: 1.6),
                  ),
                  child: isSelected ? Icon(Icons.check_rounded, color: Colors.white, size: 14.sp) : null,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
