import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/subscription_discovery_screen.dart';
import 'package:beepgo_customer/utils/app_theme.dart';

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

  @override
  Widget build(BuildContext context) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _navy,
        elevation: 0,
        automaticallyImplyLeading: !isTab,
        leading: isTab
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
        title: Text(
          translation(context)?.chooseSubscriptionType ?? 'اختر نوع الاشتراك',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Navy Hero Header
              Container(
                decoration: const BoxDecoration(
                  color: _navy,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 24.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRtl
                          ? 'استمتع بتجربة تنقل مريحة وموفرة'
                          : 'Enjoy comfortable, cost-effective daily travel',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      isRtl
                          ? 'اختر الباقة المناسبة لاحتياجاتك اليومية'
                          : 'Choose the pass that fits your routine',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12.sp,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 24.h),

              // Cards Section
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Column(
                  children: [
                    // Card 1: Fixed Trip Subscription (Active)
                    _buildOptionCard(
                      context: context,
                      title: translation(context)?.fixedTripSubscription ?? 'اشتراك رحلة ثابتة',
                      subtitle: isRtl
                          ? 'موعد ثابت، خط سير محدد، ومقعد محجوز لك يومياً طوال فترة الاشتراك.'
                          : 'Fixed schedule, defined route, and guaranteed seat daily.',
                      icon: Icons.directions_bus_rounded,
                      isActive: true,
                      badgeText: isRtl ? 'متاح الآن' : 'Available',
                      badgeColor: const Color(0xFF10B981), // Emerald green
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SubscriptionDiscoveryScreen(isTab: false),
                          ),
                        );
                      },
                    ),

                    SizedBox(height: 16.h),

                    // Card 2: Flexible Subscription (Coming Soon)
                    _buildOptionCard(
                      context: context,
                      title: translation(context)?.flexibleSubscription ?? 'اشتراك مرن',
                      subtitle: isRtl
                          ? 'رصيد رحلات مرن يناسب جدولك المتغير. استخدم رحلاتك في أي وقت تريده.'
                          : 'Flexible ride passes for changing schedules. Travel on your own terms.',
                      icon: Icons.calendar_month_rounded,
                      isActive: false,
                      badgeText: translation(context)?.comingSoon ?? 'قريباً',
                      badgeColor: _gold,
                      onTap: null,
                    ),
                  ],
                ),
              ),

              SizedBox(height: 32.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isActive,
    required String badgeText,
    required Color badgeColor,
    VoidCallback? onTap,
  }) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20.r),
        child: Container(
          padding: EdgeInsets.all(20.r),
          decoration: BoxDecoration(
            color: isActive ? Colors.white : const Color(0xFFF1F4F9),
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(
              color: isActive ? const Color(0xFFE2E8F0) : const Color(0xFFE2E8F0).withOpacity(0.6),
              width: 1.5,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: _navy.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row: Icon + Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: isActive ? _navy.withOpacity(0.08) : Colors.grey.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: Icon(
                      icon,
                      size: 26.sp,
                      color: isActive ? _navy : _neutral,
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: badgeColor.withOpacity(0.3)),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ],
              ),

              SizedBox(height: 16.h),

              // Title
              Text(
                title,
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.bold,
                  color: isActive ? _txtPrimary : _neutral,
                ),
              ),

              SizedBox(height: 8.h),

              // Subtitle
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: isActive ? _neutral : _neutral.withOpacity(0.8),
                  height: 1.4,
                ),
              ),

              SizedBox(height: 16.h),

              // Action Row
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isActive) ...[
                    Text(
                      isRtl ? 'عرض الرحلات المتاحة' : 'Browse Available Trips',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    SizedBox(width: 4.w),
                    Icon(
                      isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                      size: 16.sp,
                      color: _navy,
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Icon(
                          Icons.lock_clock_rounded,
                          size: 14.sp,
                          color: _neutral.withOpacity(0.7),
                        ),
                        SizedBox(width: 4.w),
                        Text(
                          isRtl ? 'سيتوفر هذا الخيار قريباً' : 'Coming Soon',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w500,
                            color: _neutral.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
