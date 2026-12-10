
import 'package:beepgo_customer/utils/config.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/main.dart';
import 'package:beepgo_customer/utils/size_config.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/gui/screens/sign_in_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../languages/language_constants.dart';
import 'dart:ui' as ui;

class LandingPagesScreen extends StatelessWidget {
  static String routeName = "/splash";

  const LandingPagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    return const Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: _Body(),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body();

  @override
  _BodyState createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  bool donotShow = false;
  int currentPage = 0;
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    Tools.getDonotShow().then((value) {
      setState(() {
        donotShow = value;
      });
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return SafeArea(
      child: Column(
        children: <Widget>[
          // Header Row with BeepGo branding and Skip button
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Logo & Name
                Row(
                  children: [
                    Image.asset(
                      "assets/images/beepgo_logo.png",
                      height: 28.h,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.directions_bus_rounded,
                        color: AppTheme.gold,
                        size: 24.sp,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      Config.systemName,
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                // Skip Button
                if (currentPage < 2)
                  GestureDetector(
                    onTap: () {
                      _pageController.animateToPage(
                        2,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    },
                    child: Text(
                      isRtl ? "تخطي" : "Skip",
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.normalGrey,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Main PageView content
          Expanded(
            flex: 5,
            child: PageView(
              controller: _pageController,
              onPageChanged: (value) {
                setState(() {
                  currentPage = value;
                });
              },
              children: [
                _buildEasyBookingPage(),
                _buildLiveTrackingPage(),
                _buildSecurePaymentPage(),
              ],
            ),
          ),

          // Bottom Navigation, Indicators, and Actions
          Expanded(
            flex: 2,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: Column(
                children: <Widget>[
                  // Dot Indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      3,
                      (index) => _buildDot(index: index),
                    ),
                  ),
                  const Spacer(),

                  // Next / Get Started Button
                  SizedBox(
                    width: double.infinity,
                    height: 52.h,
                    child: ElevatedButton(
                      onPressed: () {
                        if (currentPage < 2) {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        } else {
                          saveDonotShow(donotShow);
                          ThisApplicationViewModel thisAppModel =
                              serviceLocator<ThisApplicationViewModel>();
                          Widget targetScreen =
                              (thisAppModel.isLoggedIn == true)
                                  ? MyHomePage()
                                  : const SignInScreen(null);
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (context) => targetScreen,
                            ),
                            (Route<dynamic> route) => false,
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.gold,
          foregroundColor: AppTheme.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        currentPage == 2 ? (isRtl ? "ابدأ الآن" : "Get Started") : (isRtl ? "التالي" : "Next"),
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),

                  // Don't show tips again checkbox
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 24.w,
                        height: 24.h,
                        child: Checkbox(
                          value: donotShow,
                          activeColor: AppTheme.primary,
                          onChanged: (value) {
                            setState(() {
                              donotShow = value!;
                            });
                          },
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        translation(context)?.doNotShowTip ?? "Don't show tips again",
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppTheme.normalGrey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEasyBookingPage() {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return _buildOnboardingPage(
      title: isRtl ? "احجز رحلتك بسهولة" : "Book your ride easily",
      description: isRtl ? "اختر وجهتك واعثر على الرحلة المناسبة خلال ثوانٍ" : "Choose your destination and find a suitable trip quickly in seconds.",
      illustration: Stack(
        alignment: Alignment.center,
        children: [
          // Background abstract route card visual representation
          Container(
            width: 240.w,
            height: 180.h,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(color: const Color(0xFFEFF2F6), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            padding: EdgeInsets.all(16.r),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(Icons.trip_origin_rounded, color: Colors.green, size: 20.sp),
                    SizedBox(width: 12.w),
                    Expanded(child: Container(height: 12.h, decoration: BoxDecoration(color: const Color(0xFFEFF2F6), borderRadius: BorderRadius.circular(6.r)))),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.only(left: 9.w, top: 4.h, bottom: 4.h),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(width: 2.w, height: 20.h, color: const Color(0xFFDCDFE6)),
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: AppTheme.gold, size: 20.sp),
                    SizedBox(width: 12.w),
                    Expanded(child: Container(height: 12.h, decoration: BoxDecoration(color: const Color(0xFFEFF2F6), borderRadius: BorderRadius.circular(6.r)))),
                  ],
                ),
              ],
            ),
          ),
          // Floating Badge: Smart Destination
          Positioned(
            top: 20.h,
            left: 10.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AppTheme.gold, width: 1.5.w),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.bolt_rounded, color: AppTheme.gold, size: 16.sp),
                  SizedBox(width: 4.w),
                  Text(isRtl ? "وجهة ذكية" : "Smart destination", style: TextStyle(color: AppTheme.primary, fontSize: 11.sp, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          // Floating Badge: Booking Confirmed
          Positioned(
            bottom: 20.h,
            right: 10.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(color: Colors.green.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 16.sp),
                  SizedBox(width: 4.w),
                  Text(isRtl ? "تم تأكيد الحجز" : "Booking confirmed", style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveTrackingPage() {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return _buildOnboardingPage(
      title: isRtl ? "تابع حافلتك مباشرة" : "Track your bus live",
      description: isRtl ? "اعرف مكان الحافلة وموعد وصولها قبل الانطلاق" : "Know the exact location of the bus and estimated arrival time before departing.",
      illustration: Stack(
        alignment: Alignment.center,
        children: [
          // Background Map & Route visualization
          Container(
            width: 240.w,
            height: 180.h,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(color: const Color(0xFFEFF2F6), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24.r),
              child: CustomPaint(
                painter: _MapRoutePainter(),
              ),
            ),
          ),
          // Floating Badge: ETA
          Positioned(
            top: 20.h,
            right: 10.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(color: AppTheme.primary.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, color: AppTheme.gold, size: 16.sp),
                  SizedBox(width: 4.w),
                  Text(isRtl ? "الوصول خلال 10 دقائق" : "ETA: 10 mins", style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          // Floating Badge: Driver Rating
          Positioned(
            bottom: 20.h,
            left: 10.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFEFF2F6), width: 1.5.w),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.star_rounded, color: AppTheme.gold, size: 16.sp),
                  SizedBox(width: 4.w),
                  Text(isRtl ? "الكابتن أحمد 4.9" : "Capt. Ahmed (4.9)", style: TextStyle(color: AppTheme.primary, fontSize: 11.sp, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurePaymentPage() {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return _buildOnboardingPage(
      title: isRtl ? "ادفع بأمان وانطلق" : "Pay securely and go",
      description: isRtl ? "اختر مقعدك، وأكمل الدفع بأمان، وابدأ رحلتك" : "Choose your favorite seat, complete your payment safely, and unlock your smart ticket.",
      illustration: Stack(
        alignment: Alignment.center,
        children: [
          // Ticket card visual representation
          Container(
            width: 240.w,
            height: 180.h,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(color: const Color(0xFFEFF2F6), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            padding: EdgeInsets.all(16.r),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.event_seat_rounded, color: AppTheme.gold, size: 36.sp),
                SizedBox(height: 8.h),
                Text(
                  isRtl ? "المقعد المختار: A3" : "Seat Selected: A3",
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                SizedBox(height: 12.h),
                Container(
                  height: 1.5.h,
                  width: double.infinity,
                  color: const Color(0xFFDCDFE6),
                ),
                SizedBox(height: 12.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.verified_user_rounded, color: Colors.green, size: 16.sp),
                    SizedBox(width: 6.w),
                    Text(
                      isRtl ? "دفع آمن بتشفير 256-bit SSL" : "Secure 256-bit SSL Checkout",
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppTheme.normalGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Floating Security Shield Badge
          Positioned(
            top: 15.h,
            left: 10.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(color: Colors.green.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_rounded, color: Colors.white, size: 16.sp),
                  SizedBox(width: 4.w),
                  Text(isRtl ? "آمن" : "Secure", style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnboardingPage({
    required String title,
    required String description,
    required Widget illustration,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Column(
        children: [
          const Spacer(),
          // Illustration Visual Area
          Container(
            height: 240.h,
            width: double.infinity,
            alignment: Alignment.center,
            child: illustration,
          ),
          const Spacer(),
          // Text Details
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
              height: 1.2,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.sp,
              color: AppTheme.normalGrey,
              height: 1.4,
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  saveDonotShow(bool d) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('donotShow', d);
  }

  AnimatedContainer _buildDot({required int index}) {
    final bool isSelected = currentPage == index;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: EdgeInsets.only(right: 6.w),
      height: 6.h,
      width: isSelected ? 24.w : 6.w,
      decoration: BoxDecoration(
        color: isSelected ? AppTheme.gold : const Color(0xFFDCDFE6),
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}

// Custom Painter to draw a map route path visually for tracking page
class _MapRoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFEFF2F6)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.fill;

    // Draw some mock grid background map lines
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 24.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = ui.Path()
      ..moveTo(20, size.height - 30)
      ..quadraticBezierTo(size.width / 3, size.height / 2, size.width / 2, size.height / 3)
      ..lineTo(size.width - 30, 30);

    canvas.drawPath(path, roadPaint);

    final routeLinePaint = Paint()
      ..color = AppTheme.primary
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, routeLinePaint);

    // Draw start node marker
    final markerPaint = Paint()..color = Colors.green;
    canvas.drawCircle(const Offset(20, 150), 8.0, markerPaint);

    // Draw bus marker in route center
    final busMarkerPaint = Paint()..color = AppTheme.gold;
    canvas.drawCircle(Offset(size.width / 2, size.height / 3), 10.0, busMarkerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}