import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';

import '../languages/language_constants.dart';
import 'support/support_home_screen.dart';

class TermsConditionsScreen extends StatefulWidget {
  final int initialTab;
  const TermsConditionsScreen({super.key, this.initialTab = 0});

  @override
  TermsConditionsScreenState createState() => TermsConditionsScreenState();
}

class TermsConditionsScreenState extends State<TermsConditionsScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  late int _activeTab; // 0 for Terms, 1 for Privacy

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  // --- Localized Professional Dummy HTML Content ---
  static const String _termsHtmlEn = """
<h3>1. Use of the App</h3>
<p>By downloading or using BeepGo, you agree to these terms. You must provide accurate registration details and maintain account security.</p>
<h3>2. Booking and Payments</h3>
<p>All bookings are subject to availability. Payments must be processed through our secure payment channels. Fares and subscription plans are subject to change.</p>
<h3>3. Commitment to Trip Timings</h3>
<p>Passengers must arrive at the designated pickup station at least 5 minutes before the scheduled departure. BeepGo buses operate on strict schedules and cannot wait for late passengers.</p>
<h3>4. Behavior Inside the Bus</h3>
<p>Passengers must show respect to captains and other passengers. Smoking, consuming food/beverages, and disruptive behavior are strictly prohibited.</p>
<h3>5. Cancellation and Refunds</h3>
<p>Cancellations are subject to our refund policy. Weekly and monthly subscriptions can be cancelled before the start date for a partial refund or wallet credit, subject to administrative fees.</p>
<h3>6. User Responsibility</h3>
<p>You are responsible for any damage caused to the vehicles by your actions. BeepGo is not liable for personal belongings left behind.</p>
""";

  static const String _termsHtmlAr = """
<h3>١. استخدام التطبيق</h3>
<p>بتنزيل أو استخدام تطبيق BeepGo، فإنك توافق على هذه الشروط. يجب عليك تقديم معلومات تسجيل دقيقة والحفاظ على أمان حسابك.</p>
<h3>٢. الحجز والمدفوعات</h3>
<p>تخضع جميع الحجوزات لمدى توفر الرحلات. يجب معالجة جميع المدفوعات من خلال قنوات الدفع الآمنة الخاصة بنا.</p>
<h3>٣. الالتزام بمواعيد الرحلة</h3>
<p>يجب على الركاب الوصول إلى محطة الركوب المحددة قبل ٥ دقائق على الألات من موعد المغادرة المقرر. تعمل حافلات BeepGo وفق جداول زمنية صارمة ولا يمكنها الانتظار للركاب المتأخرين.</p>
<h3>٤. السلوك داخل الحافلة</h3>
<p>يجب على الركاب إظهار الاحترام للكابتن والركاب الآخرين. يمنع منعاً باتاً التدخين وتناول الأطعمة/المشروبات أو القيام بأي سلوك مزعج.</p>
<h3>٥. الإلغاء والاسترداد</h3>
<p>تخضع عمليات الإلغاء لسياسة الاسترداد الخاصة بنا. يمكن إلغاء الاشتراكات الأسبوعية والشهرية قبل تاريخ البدء للحصول على استرداد جزئي أو رصيد في المحفظة، مع مراعاة الرسوم الإدارية.</p>
<h3>٦. مسؤولية المستخدم</h3>
<p>أنت مسؤول عن أي أضرار تلحق بالحافلات نتيجة لأفعالك. تطبيق BeepGo غير مسؤول عن المتعلقات الشخصية المفقودة.</p>
""";

  static const String _privacyHtmlEn = """
<h3>1. Data Collected</h3>
<p>We collect information you provide directly, including name, email, phone number, and transaction history.</p>
<h3>2. Location Usage</h3>
<p>With your permission, we collect precise location data to show nearby routes, track buses in real-time, and verify pickup/drop-off points.</p>
<h3>3. Payment Data</h3>
<p>Your payment information is processed securely by certified third-party payment gateways. We do not store full credit card details on our servers.</p>
<h3>4. Notifications</h3>
<p>We send push notifications about your booking status, route updates, and promotional offers. You can manage notification settings in the app.</p>
<h3>5. Account Protection</h3>
<p>We implement technical and organizational security measures to protect your account from unauthorized access, modification, or disclosure.</p>
<h3>6. Data Sharing</h3>
<p>We share limited booking data with service providers (captains/operators) only to facilitate your trips. We never sell your personal information.</p>
<h3>7. User Rights</h3>
<p>You have the right to access, update, or request deletion of your account and personal data at any time via the profile settings.</p>
""";

  static const String _privacyHtmlAr = """
<h3>١. البيانات التي نجمعها</h3>
<p>نجمع البيانات التي تقدمها لنا مباشرة، بما في ذلك الاسم، البريد الإلكتروني، رقم الهاتف، وسجل المعاملات.</p>
<h3>٢. استخدام الموقع الجغرافي</h3>
<p>بموافقتك، نجمع بيانات الموقع الجغرافي الدقيقة لعرض المسارات القريبة وتتبع الحافلات والتحقق من نقاط الركوب والوصول.</p>
<h3>٣. بيانات الدفع</h3>
<p>تتم معالجة معلومات الدفع الخاصة بك بشكل آمن بواسطة بوابات دفع خارجية معتمدة. نحن لا نخزن تفاصيل بطاقتك الائتمانية الكاملة على خوادمنا.</p>
<h3>٤. الإشعارات</h3>
<p>نرسل إشعارات فورية حول حالة حجزك، وتحديثات المسارات، والعروض الترويجية. يمكنك إدارة إعدادات الإشعارات من التطبيق.</p>
<h3>٥. حماية الحساب</h3>
<p>نطبق تدابير أمنية تقنية وتنظيمية لحماية حسابك من الوصول غير المصرح به أو التعديل أو الإفصاح.</p>
<h3>٦. مشاركة البيانات</h3>
<p>نشارك بيانات حجز محدودة مع مزودي الخدمة (الكباتن/الجهات المشغلة) فقط لتسهيل رحلاتك. نحن لا نبيع معلوماتك الشخصية مطلقاً.</p>
<h3>٧. حقوق المستخدم</h3>
<p>لديك الحق في الوصول إلى حسابك وبياناتك الشخصية أو تحديثها أو طلب حذفها في أي وقت عبر إعدادات الملف الشخصي.</p>
""";

  Widget displayHtml(bool isRtl) {
    final String content = _activeTab == 0
        ? (isRtl ? _termsHtmlAr : _termsHtmlEn)
        : (isRtl ? _privacyHtmlAr : _privacyHtmlEn);

    return Column(
      children: [
        // Tab Selector
        Container(
          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          padding: EdgeInsets.all(4.r),
          decoration: BoxDecoration(
            color: AppTheme.lightGrey.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 0),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _activeTab == 0 ? AppTheme.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      translation(context)?.termsAndConditions ?? "Terms & Conditions",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _activeTab == 0 ? Colors.white : AppTheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 1),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _activeTab == 1 ? AppTheme.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      translation(context)?.privacyPolicy ?? "Privacy Policy",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _activeTab == 1 ? Colors.white : AppTheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Policy Content Card
        Expanded(
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: const Color(0xFFEFF2F6)),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Html(
                data: content,
                style: {
                  "body": Style(
                    fontSize: FontSize(14.sp),
                    color: AppTheme.darkNavy,
                    lineHeight: const LineHeight(1.5),
                  ),
                  "h1": Style(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  "h2": Style(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  "h3": Style(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                },
              ),
            ),
          ),
        ),

        // Support Footer Link
        Padding(
          padding: EdgeInsets.symmetric(vertical: 16.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                isRtl ? "لديك أسئلة؟ " : "Have questions? ",
                style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SupportHomeScreen(),
                    ),
                  );
                },
                child: Text(
                  isRtl ? "تواصل مع الدعم" : "Contact Support",
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.gold,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final titleText = _activeTab == 0
        ? (translation(context)?.termsAndConditions ?? 'Terms & Conditions')
        : (translation(context)?.privacyPolicy ?? 'Privacy Policy');

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: titleText,
        showBackButton: true,
      ),
      body: displayHtml(isRtl),
    );
  }
}