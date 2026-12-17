import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_extend/share_extend.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/config.dart';
import '../languages/language_constants.dart';
import 'terms_conditions_screen.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  AboutScreenState createState() => AboutScreenState();
}

class AboutScreenState extends State<AboutScreen> {
  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: translation(context)?.aboutBeepGo ?? 'About BeepGo',
        showBackButton: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 20.h),
            // Logo Container
            Container(
              height: 100.h,
              alignment: Alignment.center,
              child: Image.asset(
                "assets/images/beepgo_logo.png",
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: 20.h),

            // Description Card
            Container(
              padding: EdgeInsets.all(16.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                children: [
                  Text(
                    isRtl ? "رفيقك الذكي للتنقل" : "Your Smart Transit Companion",
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    isRtl
                        ? "BeepGo هو تطبيق ذكي مصمم لمساعدتك على حجز رحلاتك، وتتبع الحافلات في الوقت الفعلي، واختيار مقاعدك المفضلة بسهولة وأمان. نحن نهدف إلى جعل وسائل النقل العامة والخاصة أكثر سلاسة وأماناً وكفاءة."
                        : "BeepGo is a smart application designed to help you book your trips, track buses in real-time, and choose your favorite seats easily and securely. We aim to make public and private transportation smoother, safer, and more efficient.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppTheme.normalGrey,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 16.h),

            // Features Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12.w,
              mainAxisSpacing: 12.h,
              childAspectRatio: 1.4,
              children: [
                _buildFeatureCard(
                  Icons.bolt_rounded,
                  isRtl ? "حجز سريع" : "Fast Booking",
                  isRtl ? "احجز في ثوانٍ" : "Book in seconds",
                ),
                _buildFeatureCard(
                  Icons.shield_outlined,
                  isRtl ? "رحلات آمنة" : "Safe Rides",
                  isRtl ? "تنقل آمن" : "Secure transit",
                ),
                _buildFeatureCard(
                  Icons.my_location_rounded,
                  isRtl ? "تتبع مباشر" : "Live Tracking",
                  isRtl ? "تحديثات لحظية" : "Real-time updates",
                ),
                _buildFeatureCard(
                  Icons.support_agent_rounded,
                  isRtl ? "دعم 24 ساعة" : "24 Hours Support",
                  isRtl ? "جاهزون للمساعدة دائماً" : "Always here to help",
                ),
              ],
            ),
            SizedBox(height: 16.h),

            // Details List
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: const Color(0xFFEFF2F6)),
              ),
              child: Column(
                children: [
                  _buildDetailRow(translation(context)?.version ?? "Version", Config.systemVersion),
                  _buildDivider(),
                  _buildDetailRow(translation(context)?.developer ?? "Developer", translation(context)?.developerCompanyName ?? Config.systemCompany),
                  _buildDivider(),
                  _buildDetailRow(translation(context)?.company ?? "Company", "BeepGo"),
                  _buildDivider(),
                  _buildLinkRow(translation(context)?.privacyPolicy ?? "Privacy Policy", () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const TermsConditionsScreen(initialTab: 1)),
                    );
                  }, isRtl),
                  _buildDivider(),
                  _buildLinkRow(translation(context)?.termsAndConditions ?? "Terms & Conditions", () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const TermsConditionsScreen(initialTab: 0)),
                    );
                  }, isRtl),
                ],
              ),
            ),
            SizedBox(height: 24.h),

            // Copyright Text
            Text(
              isRtl ? "© ٢٠٢٦ BeepGo. جميع الحقوق محفوظة." : "© 2026 BeepGo. All rights reserved.",
              style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
            ),
            SizedBox(height: 16.h),

            // Social Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildSocialButton(Icons.email_outlined, () async {
                  final Uri emailUri = Uri(
                    scheme: 'mailto',
                    path: 'customerservice@beepgo.org',
                    query: 'subject=Support Inquiry&body=Hello BeepGo Team,',
                  );
                  if (await canLaunchUrl(emailUri)) {
                    await launchUrl(emailUri);
                  }
                }),
                SizedBox(width: 16.w),
                _buildSocialButton(Icons.language_rounded, () async {
                  final Uri webUri = Uri.parse("https://beepgo.net");
                  if (await canLaunchUrl(webUri)) {
                    await launchUrl(webUri, mode: LaunchMode.externalApplication);
                  }
                }),
                SizedBox(width: 16.w),
                _buildSocialButton(Icons.share_rounded, () {
                  ShareExtend.share(Config.shareText, "text");
                }),
              ],
            ),
            SizedBox(height: 20.h),
          ],
        ),
      )),
    );
  }

  Widget _buildFeatureCard(IconData icon, String title, String subtitle) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(6.r),
            decoration: BoxDecoration(
              color: AppTheme.gold.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppTheme.gold, size: 20.sp),
          ),
          SizedBox(height: 8.h),
          Text(
            title,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.sp,
              color: AppTheme.normalGrey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String title, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: AppTheme.primary,
            ),
          ),
          Flexible(child: Text(
            value,
            style: TextStyle(
              fontSize: 14.sp,
              color: AppTheme.normalGrey,
              fontWeight: FontWeight.w500,
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildLinkRow(String title, VoidCallback onTap, bool isRtl) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
            Icon(isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: AppTheme.normalGrey, size: 20.sp),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialButton(IconData icon, VoidCallback onTap) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.05),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: AppTheme.primary),
        onPressed: onTap,
        iconSize: 22.sp,
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(height: 1, thickness: 0.5, color: AppTheme.lightGrey);
  }
}