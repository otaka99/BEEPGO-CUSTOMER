import 'dart:async';

import 'package:beepgo_customer/gui/screens/favorite_places_screen.dart';
import 'package:beepgo_customer/utils/saved_location.dart';
import '../../main.dart';
import '../../utils/tools.dart';
import 'package:beepgo_customer/gui/widgets/my_interstitial_ad.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:unicons/unicons.dart';

import '../../connection/utils.dart';
import '../../model/place.dart';
import '../../model/reservation.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import 'set_location_on_map_screen.dart';
import 'package:beepgo_customer/gui/widgets/driver_rating_bottom_sheet.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'track_bus_screen.dart';
import 'notifications_screen.dart';
import 'regular_subscription_my_subscriptions_screen.dart';
import 'support/support_home_screen.dart';
import 'wallet_screen.dart';
import 'subscription_discovery_screen.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:flutter/foundation.dart';
import 'package:beepgo_customer/gui/screens/shuttle_discovery_screen.dart';

class ClampedBoxShadow extends BoxShadow {
  const ClampedBoxShadow({
    Color color = const Color(0xFF000000),
    Offset offset = Offset.zero,
    double blurRadius = 0.0,
    double spreadRadius = 0.0,
    BlurStyle blurStyle = BlurStyle.normal,
  }) : super(
          color: color,
          offset: offset,
          blurRadius: blurRadius,
          spreadRadius: spreadRadius,
          blurStyle: blurStyle,
        );

  @override
  BoxShadow scale(double factor) {
    return ClampedBoxShadow(
      color: color,
      offset: offset * factor,
      blurRadius: (blurRadius * factor).clamp(0.0, double.infinity).toDouble(),
      spreadRadius: spreadRadius * factor,
      blurStyle: blurStyle,
    );
  }
}

// BeepGo brand constants — convenience aliases
const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _neutral = AppTheme.normalGrey;    // #64748B
const _txtPrimary = AppTheme.darkGrey;  // #081A38

class HomeTab extends StatefulWidget {
  const HomeTab({Key? key}) : super(key: key);
  @override
  HomeTabState createState() => HomeTabState();
}

class HomeTabState extends State<HomeTab> with WidgetsBindingObserver {
  final _refreshKey = GlobalKey<RefreshIndicatorState>();
  ThisApplicationViewModel thisApplicationModel =
      serviceLocator<ThisApplicationViewModel>();

  Position? currentGPSLocation;
  bool? locationServiceStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MyInterstitialAd.createInterstitialAd();
    checkLocationService(context).then((LocationServicesStatus value) {
      locationServiceStatus = value == LocationServicesStatus.enabled;
      if (locationServiceStatus != null && locationServiceStatus!) {
        getLocation().then((value) {
          currentGPSLocation = value;
        });
      }
    });
    if (thisApplicationModel.isLoggedIn != true) {
      thisApplicationModel.clearAllUserData();
    } else {
      thisApplicationModel.getReservationsEndpoint();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (thisApplicationModel.routes.isEmpty) {
        thisApplicationModel.getRoutesEndpoint();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      if (thisApplicationModel.isLoggedIn == true) {
        thisApplicationModel.getReservationsEndpoint();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
    MyInterstitialAd.dispose();
  }

  void _setData(ThisApplicationViewModel m) {
    m.getFavoritesEndpoint();
    m.getReservationsEndpoint();
    m.getPaymentsEndpoint();
    m.getNotificationsEndpoint();
    m.getRoutesEndpoint();
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        _checkAutoRatingPrompt(m);
      }
    });
  }

  void _checkAutoRatingPrompt(ThisApplicationViewModel m) async {
    if (!mounted || m.isAutoPromptActive || m.pastReservations.isEmpty) return;

    Reservation candidate = Reservation(id: -1);
    for (var r in m.pastReservations) {
      if (!m.dismissedRatingPrompts.contains(r.id)) {
        candidate = r;
        break;
      }
    }

    if (candidate.id == -1) return;

    final status = await m.fetchDriverRatingStatus(candidate.id);
    if (!mounted) return;

    if (status != null && status.canRate && !status.alreadyRated && !m.isAutoPromptActive) {
      DriverRatingBottomSheet.show(context, candidate);
    }
  }

  Future<void> _refreshData(ThisApplicationViewModel m) =>
      Future(() => _setData(m));

  // ─── helpers ────────────────────────────────────────────────────────────────

  /// "عرض الخريطة": pick a point on the map, then the route list sorted by distance to it
  /// (the point is saved as the route-list location).
  Future<void> _openMapForNearestRoutes() async {
    final Place? picked = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SetLocationOnMapScreen(action: "SetAddress")),
    );
    if (picked == null || picked.latitude == null || picked.longitude == null || !mounted) return;
    await SavedLocation.save(picked.latitude!, picked.longitude!, picked.address);
    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ShuttleDiscoveryScreen()));
  }

  // _bookRouteTrip is replaced by the shared helper bookRouteFromRouteInfo

  // ─── Sections ──────────────────────────────────────────────────────────────

  Widget _buildUpcomingSection(ThisApplicationViewModel m) {
    if (m.isLoggedIn != true) return const SizedBox.shrink();
    final nextReservation = m.getNearestUpcomingReservation();
    // trips still loading: a placeholder, not a brief "no upcoming trips"
    if (nextReservation == null && m.reservationsLoadingState.inLoading()) return _buildUpcomingPlaceholder();
    if (nextReservation == null) return _buildNoUpcomingTripCard();

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 6.h),
      child: _UpcomingTripCard(
        reservation: nextReservation,
        onReturnedFromTracking: () => _refreshData(m),
        onViewDetails: () => MyHomePage.homeKey.currentState?.setIndex(2),
      ),
    );
  }

  // ─── Quick Actions: Subscriptions / Wallet / Places / Support ──────────────

  Widget _buildQuickActions(ThisApplicationViewModel m) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final balance = m.currentUser?.wallet;
    final balanceText = balance != null ? Tools.formatPrice(m, balance, Localizations.localeOf(context).languageCode) : null;

    // Shortcuts not already on this screen (booking is the search bar above):
    // My passes · Wallet · My places (one-tap booking from saved places) · Support.
    final actions = [
      {
        'icon': Icons.card_membership_rounded,
        'title': isArabic ? 'اشتراكاتي' : 'My Passes',
        'color': _navy,
        'page': const RegularSubscriptionMySubscriptionsScreen(),
      },
      {
        'icon': Icons.account_balance_wallet_rounded,
        'title': isArabic ? 'المحفظة' : 'Wallet',
        'subtitle': balanceText,
        'color': _navy,
        'page': const WalletScreen(),
      },
      {
        'icon': Icons.bookmark_rounded,
        'title': isArabic ? 'أماكني' : 'My places',
        'color': _navy,
        'page': const FavoritePlacesScreen(),
      },
      {
        'icon': Icons.support_agent_rounded,
        'title': isArabic ? 'الدعم' : 'Support',
        'color': _navy,
        'page': const SupportHomeScreen(),
      },
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      child: IntrinsicHeight(
        child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(actions.length, (index) {
          final a = actions[index];
          return Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: index == actions.length - 1 ? 0 : 8.w),
              child: GestureDetector(
                onTap: () {
                  if (m.isLoggedIn != true) {
                    showLoginDialog(context, a['page'] as StatefulWidget);
                    return;
                  }
                  Navigator.push(context, MaterialPageRoute(builder: (_) => a['page'] as Widget));
                },
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 4.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: const Color(0xFFEEF2F6)),
                    boxShadow: [
                      BoxShadow(
                        color: _navy.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 40.r,
                        height: 40.r,
                        decoration: BoxDecoration(
                          color: _navy.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Icon(a['icon'] as IconData, color: _navy, size: 21.sp),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        a['title'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
                      ),
                      if (a['subtitle'] != null) ...[
                        SizedBox(height: 1.h),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            a['subtitle'] as String,
                            maxLines: 1,
                            style: TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w800, color: _navy),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        ),
      ),
    );
  }

  // ─── Upcoming trip loading placeholder ────────────────────────────────────

  Widget _buildUpcomingPlaceholder() {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xFFEEF1F6),
            borderRadius: BorderRadius.circular(6.r),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFEEF2F6)),
        ),
        child: Row(
          children: [
            Container(
              width: 52.r,
              height: 52.r,
              decoration: BoxDecoration(
                color: const Color(0xFFEEF1F6),
                borderRadius: BorderRadius.circular(16.r),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(140.w, 14.h),
                  SizedBox(height: 8.h),
                  bar(200.w, 10.h),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            SizedBox(
              width: 18.r,
              height: 18.r,
              child: const CircularProgressIndicator(strokeWidth: 2, color: _navy),
            ),
          ],
        ),
      ),
    );
  }

  // ─── No upcoming trip ─────────────────────────────────────────────────────

  Widget _buildNoUpcomingTripCard() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFEEF2F6)),
        ),
        child: Row(
          children: [
            Container(
              width: 52.r,
              height: 52.r,
              decoration: BoxDecoration(
                color: _navy.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Icon(Icons.event_available_rounded, color: _navy, size: 26.sp),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? 'لا توجد رحلات قادمة' : 'No upcoming trips',
                    style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    isArabic ? 'خطط لرحلتك القادمة في أقل من دقيقة' : 'Plan your next trip in under a minute',
                    style: TextStyle(fontSize: 11.5.sp, color: _neutral),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Subscriptions Promo Banner ──────────────────────────────────────────

  Widget _buildSubscriptionPromo() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      child: GestureDetector(
        onTap: () => MyHomePage.homeKey.currentState?.setIndex(1),
        child: Container(
          padding: EdgeInsets.all(16.r),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0B3884), Color(0xFF061B40)],
            ),
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: _gold.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            isArabic ? 'وفّر أكثر' : 'Save more',
                            style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.w800, color: _gold),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          isArabic ? 'اشترك على مسارك اليومي' : 'Subscribe to your daily route',
                          style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          isArabic
                              ? 'مقعدك محجوز كل يوم على نفس المسار وبسعر أفضل.'
                              : 'Your seat reserved daily on the same route, for less.',
                          style: TextStyle(fontSize: 11.5.sp, height: 1.4, color: Colors.white.withOpacity(0.75)),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Container(
                    width: 44.r,
                    height: 44.r,
                    decoration: const BoxDecoration(
                      color: _gold,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isArabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 22.sp,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, m, _) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: RefreshIndicator(
            key: _refreshKey,
            color: _navy,
            onRefresh: () => _refreshData(m),
            child: Container(
              color: _bg,
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: EdgeInsets.zero,
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    _HomeHeroHeader(
                      unseenNotificationsCount: m.unseenNotificationsCount,
                      onBookShuttle: () {
                        Navigator.push(
                          context,
                          // opened from the search bar: the search field is focused with the keyboard up
                          MaterialPageRoute(builder: (_) => const ShuttleDiscoveryScreen(focusSearch: true)),
                        );
                      },
                    ),
                    // a commuter opens the app for the next trip: show it first
                    _buildUpcomingSection(m),
                    _buildQuickActions(m),
                    DestinationSlider(onShowMap: _openMapForNearestRoutes),
                    _buildSubscriptionPromo(),
                    SizedBox(height: 20.h),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── HomeHeroHeader Widget ─────────────────────────────────────────────────

class _HomeHeroHeader extends StatelessWidget {
  final VoidCallback onBookShuttle;
  final int unseenNotificationsCount;

  const _HomeHeroHeader({
    Key? key,
    required this.onBookShuttle,
    this.unseenNotificationsCount = 0,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final userName = serviceLocator<ThisApplicationViewModel>().currentUser?.name;
    final hasName = userName != null && userName.trim().isNotEmpty;
    final firstName = hasName ? userName.trim().split(' ').first : '';

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF082C69), // Navy primary
            Color(0xFF061B40), // Dark navy
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28.r),
          bottomRight: Radius.circular(28.r),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28.r),
          bottomRight: Radius.circular(28.r),
        ),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  16.w, MediaQuery.of(context).padding.top + 6.h, 16.w, 14.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Logo & Notifications
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/beepgo_logo.png',
                        height: 48.h,
                        fit: BoxFit.contain,
                        color: Colors.white,
                        colorBlendMode: BlendMode.srcIn,
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                          );
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: EdgeInsets.all(8.r),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                UniconsLine.bell,
                                size: 18.sp,
                                color: Colors.white,
                              ),
                            ),
                            if (unseenNotificationsCount > 0)
                              PositionedDirectional(
                                top: 2.h,
                                end: 2.w,
                                child: Container(
                                  width: 8.r,
                                  height: 8.r,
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
                  SizedBox(height: 6.h),
                  // Row 2: Greeting
                  Text(
                    isArabic
                        ? (hasName ? 'مرحباً $firstName' : 'مرحباً')
                        : (hasName ? 'Hello, $firstName' : 'Hello'),
                    style: TextStyle(
                      fontSize: 22.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    isArabic ? 'جاهز لرحلتك اليوم؟' : 'Ready for your trip today?',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.white.withOpacity(0.75),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  // Row 3: one search bar — the gold action inside it books a shuttle
                  Semantics(
                    button: true,
                    label: isArabic ? 'احجز رحلة شاتل' : 'Book a shuttle',
                    child: GestureDetector(
                      onTap: onBookShuttle,
                      child: Container(
                        height: 52.h,
                        padding: EdgeInsetsDirectional.fromSTEB(16.w, 6.h, 6.w, 6.h),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, color: _navy, size: 22.sp),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                isArabic ? 'إلى أين تريد الذهاب؟' : 'Where do you want to go?',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _neutral,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              height: double.infinity,
                              alignment: Alignment.center,
                              padding: EdgeInsets.symmetric(horizontal: 16.w),
                              decoration: BoxDecoration(
                                color: _gold,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.directions_bus_rounded, color: Colors.white, size: 18.sp),
                                  SizedBox(width: 6.w),
                                  Text(
                                    isArabic ? 'احجز' : 'Book',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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

// ─── ShuttleServiceCard Widget ─────────────────────────────────────────────

class ShuttleServiceCard extends StatelessWidget {
  final VoidCallback onTap;

  const ShuttleServiceCard({
    super.key,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final badgeText = isRtl ? 'مريح • آمن • في مواعيده' : 'Comfortable • Safe • On Time';
    final titleText = isRtl ? 'احجز رحلتك بالشاتل' : 'Book Your Shuttle Ride';
    final subtitleText = isRtl
        ? 'تنقل بسهولة داخل القاهرة والمناطق المجاورة'
        : 'Travel easily across Cairo and nearby areas';
    final ctaText = isRtl ? 'احجز الآن' : 'Book Now';

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24.r),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF082C69).withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24.r),
          child: Stack(
            children: [
              // 1. Large Shuttle/Bus Visual (Positioned opposite to text)
              Positioned(
                top: 4.h,
                bottom: 4.h,
                right: isRtl ? null : 0,
                left: isRtl ? 0 : null,
                width: 185.w,
                child: Image.asset(
                  isRtl
                      ? 'assets/images/shuttle_hero_bus_left.png'
                      : 'assets/images/shuttle_hero_bus.png',
                  fit: BoxFit.contain,
                  alignment: isRtl ? Alignment.centerLeft : Alignment.centerRight,
                ),
              ),

              // 2. Text Content & CTA Layout
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                child: Row(
                  children: [
                    Expanded(
                      flex: 58,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Top Badge (Pill shape with soft light blue and shield icon)
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBF2FA),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  color: const Color(0xFFF5A114),
                                  size: 13.sp,
                                ),
                                SizedBox(width: 5.w),
                                Flexible(
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      color: const Color(0xFF082C69),
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 10.h),

                          // Main Title
                          Text(
                            titleText,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 18.5.sp,
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                          ),
                          SizedBox(height: 6.h),

                          // Subtitle
                          Text(
                            subtitleText,
                            style: TextStyle(
                              color: const Color(0xFF64748B),
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 14.h),

                          // Large Clean CTA Button
                          GestureDetector(
                            onTap: onTap,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFF082C69),
                                borderRadius: BorderRadius.circular(30.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF082C69).withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 26.r,
                                    height: 26.r,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                                      color: const Color(0xFF082C69),
                                      size: 16.sp,
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Text(
                                    ctaText,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Expanded(
                      flex: 42,
                      child: SizedBox.shrink(),
                    ),
                  ],
                ),
              ),

              // Full-card tap target
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24.r),
                    onTap: onTap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── UpcomingTripCard Widget ────────────────────────────────────────────────

class _UpcomingTripCard extends StatefulWidget {
  final Reservation reservation;
  final VoidCallback? onReturnedFromTracking;
  final VoidCallback? onViewDetails;

  const _UpcomingTripCard({
    Key? key,
    required this.reservation,
    this.onReturnedFromTracking,
    this.onViewDetails,
  }) : super(key: key);

  @override
  State<_UpcomingTripCard> createState() => _UpcomingTripCardState();
}

class _UpcomingTripCardState extends State<_UpcomingTripCard> {
  Timer? _timer;
  Duration? _timeLeft;
  bool _isTripStarted = false;
  Reservation? _authoritativeReservation;
  bool _isFetchingAuthoritative = false;

  @override
  void initState() {
    super.initState();
    _updateState();
    if (_isTripStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchAuthoritativeDetails();
      });
    }
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant _UpcomingTripCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final idChanged = oldWidget.reservation.id != widget.reservation.id;
    final resRefChanged = oldWidget.reservation != widget.reservation;
    if (idChanged) {
      _authoritativeReservation = null;
    }

    final wasStarted = _isTripStarted;
    _updateState();

    // Fetch authoritative reservation details if:
    // 1) Reservation ID changed and trip is started
    // 2) Trip just transitioned from not-started to started
    // 3) Trip is started but authoritative details have not been fetched yet
    // 4) Reservation object updated (e.g. from pull-to-refresh) while trip is started
    if ((idChanged && _isTripStarted) ||
        (!wasStarted && _isTripStarted) ||
        (_isTripStarted && _authoritativeReservation == null) ||
        (resRefChanged && _isTripStarted)) {
      _fetchAuthoritativeDetails();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!mounted) return;

      setState(() {
        _updateState();
      });

      // Safe low-frequency polling while trip has NOT started.
      // Once trip start is detected, this ceases completely.
      if (!_isTripStarted) {
        _checkIfTripStarted();
      }
    });
  }

  Future<void> _checkIfTripStarted() async {
    if (_isFetchingAuthoritative || _isTripStarted) return;
    final resId = widget.reservation.id;

    try {
      final appModel = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final token = appModel.apiToken;
      if (token == null || token.isEmpty) return;

      _isFetchingAuthoritative = true;
      final authoritative = await AllApis().getReservationDetails(token, resId);
      if (!mounted || widget.reservation.id != resId) return;

      final trip = authoritative.trip;
      final bool nowStarted = trip?.startedAt != null || trip?.movementStartedAt != null;

      if (nowStarted) {
        // Driver pressed Start!
        // Hydrate authoritative reservation details (plannedTrip.driver, plannedTrip.bus)
        // and reveal Driver + Bus. Polling immediately stops because _isTripStarted is now true.
        setState(() {
          _authoritativeReservation = authoritative;
          _isTripStarted = true;
          _isFetchingAuthoritative = false;
        });
      } else {
        // Not started yet: keep driver/bus hidden
        _isFetchingAuthoritative = false;
      }
    } catch (e) {
      if (kDebugMode) {
        print('[UpcomingTripCard] Check trip start error: $e');
      }
      if (mounted) {
        setState(() {
          _isFetchingAuthoritative = false;
        });
      }
    }
  }

  Future<void> _fetchAuthoritativeDetails() async {
    if (_isFetchingAuthoritative) return;
    final resId = widget.reservation.id;

    try {
      final appModel = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final token = appModel.apiToken;
      if (token == null || token.isEmpty) return;

      _isFetchingAuthoritative = true;
      final authoritative = await AllApis().getReservationDetails(token, resId);
      if (mounted && widget.reservation.id == resId) {
        setState(() {
          _authoritativeReservation = authoritative;
          _isFetchingAuthoritative = false;
        });
      }
    } catch (e) {
      if (kDebugMode) {
        print('[UpcomingTripCard] Error fetching authoritative reservation: $e');
      }
      if (mounted) {
        setState(() {
          _isFetchingAuthoritative = false;
        });
      }
    }
  }

  DateTime? _getOriginStartDateTime() {
    final trip = _authoritativeReservation?.trip ?? widget.reservation.trip;
    final dateStr = trip?.plannedDate ?? widget.reservation.reservationDate;
    final timeStr = widget.reservation.plannedStartTime ?? _authoritativeReservation?.plannedStartTime ?? trip?.firstStopTime;

    if (dateStr == null || timeStr == null) return null;
    try {
      final cleanDate = dateStr.trim().length >= 10 ? dateStr.trim().substring(0, 10) : dateStr.trim();
      return DateTime.tryParse('$cleanDate ${timeStr.trim()}');
    } catch (_) {
      return null;
    }
  }

  void _updateState() {
    final trip = _authoritativeReservation?.trip ?? widget.reservation.trip;
    final rideStatus = _authoritativeReservation?.rideStatus ?? widget.reservation.rideStatus ?? 0;
    final bool isEnded = trip?.endedAt != null || rideStatus >= 2;
    // Canonical PlannedTrip start fields ONLY when trip has not ended/cancelled
    _isTripStarted = !isEnded && (trip?.startedAt != null || trip?.movementStartedAt != null);

    final startDateTime = _getOriginStartDateTime();
    if (startDateTime != null) {
      final now = DateTime.now();
      _timeLeft = startDateTime.difference(now);
    } else {
      _timeLeft = null;
    }
  }

  String _getCountdownText(bool isArabic) {
    if (_isTripStarted) {
      if (widget.reservation.isBoarded) {
        return isArabic ? "تم صعودك إلى الرحلة" : "Boarded";
      }
      return isArabic ? "الرحلة بدأت" : "Trip is in progress";
    }

    if (_timeLeft == null) {
      return isArabic ? "موعد الرحلة محدد" : "Trip scheduled";
    }

    if (_timeLeft!.isNegative) {
      return isArabic ? "في انتظار بدء الرحلة من السائق" : "Waiting for driver to start trip";
    }

    final totalMinutes = _timeLeft!.inMinutes;
    if (totalMinutes <= 0) {
      return isArabic ? "تبدأ الرحلة خلال أقل من دقيقة" : "Trip starts in less than a minute";
    } else if (totalMinutes == 1) {
      return isArabic ? "باقي دقيقة واحدة على موعد ركوبك" : "1 minute until your pickup";
    } else if (totalMinutes < 60) {
      return isArabic
          ? "باقي $totalMinutes دقيقة على موعد ركوبك"
          : "$totalMinutes minutes until your pickup";
    } else {
      final hours = _timeLeft!.inHours;
      final remainingMins = totalMinutes % 60;
      if (remainingMins == 0) {
        return isArabic
            ? "باقي $hours ساعة على موعد ركوبك"
            : "$hours hours until your pickup";
      }
      return isArabic
          ? "باقي $hours س و $remainingMins د على موعد ركوبك"
          : "$hours h $remainingMins m until your pickup";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final res = widget.reservation;
    final trip = res.trip;

    // 1. Origin start time
    final originTime = trip?.firstStopTime ?? res.plannedStartTime ?? '';
    final formattedOriginTime = originTime.isNotEmpty
        ? Tools.formatTimeLocalized(originTime, Localizations.localeOf(context).languageCode)
        : '--:--';

    // 2. Customer pickup estimated time (preserve '~')
    final pickupTime = res.plannedStartTime ?? '';
    final formattedPickupTime = pickupTime.isNotEmpty
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(pickupTime, Localizations.localeOf(context).languageCode))
        : '--:--';

    // 3. Pickup and drop-off names
    final pickupStop = res.firstStop?.name ?? res.startAddress ?? (isArabic ? 'نقطة الانطلاق' : 'Pickup Stop');
    final dropoffStop = res.destinationAddress ?? (trip?.route?.name ?? '');

    // 4. Date formatting
    final dateStr = trip?.plannedDate ?? res.reservationDate ?? '';
    String formattedDate = '';
    if (dateStr.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(dateStr.length >= 10 ? dateStr.substring(0, 10) : dateStr);
        formattedDate = Tools.getFormattedDateOnly(parsedDate.millisecondsSinceEpoch, Localizations.localeOf(context));
      } catch (_) {
        formattedDate = dateStr;
      }
    }

    const brandNavy = Color(0xFF082C69);
    const brandDarkNavy = Color(0xFF061B40);
    const brandGold = Color(0xFFF5A114);
    const brandGreen = Color(0xFF16A34A);

    final countdownText = _getCountdownText(isArabic);
    final displayTime = formattedPickupTime != '--:--' ? formattedPickupTime : formattedOriginTime;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final routeText = dropoffStop.isNotEmpty
        ? '$pickupStop  ${isRtl ? "←" : "→"}  $dropoffStop'
        : (trip?.route?.name ?? pickupStop);

    // ─── Trip Started: Active Trip Tracking Card ───────────────────────────
    if (_isTripStarted) {
      return Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF0FDF4), Colors.white],
          ),
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFBBF7D0), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: brandNavy.withOpacity(0.06),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: EdgeInsets.all(14.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row 1: Refresh Button & Active Badge
            Row(
              children: [
                GestureDetector(
                  onTap: _isFetchingAuthoritative ? null : _fetchAuthoritativeDetails,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _isFetchingAuthoritative
                            ? SizedBox(
                                width: 12.r,
                                height: 12.r,
                                child: const CircularProgressIndicator(strokeWidth: 2, color: brandNavy),
                              )
                            : Icon(Icons.refresh_rounded, color: brandNavy, size: 14.sp),
                        SizedBox(width: 4.w),
                        Text(
                          isArabic ? 'تحديث' : 'Refresh',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: brandNavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.wifi_tethering_rounded, color: brandGreen, size: 12.sp),
                      SizedBox(width: 4.w),
                      Text(
                        isArabic ? 'رحلة نشطة' : 'Active Trip',
                        style: TextStyle(
                          color: brandGreen,
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),

            // Row 2: Bus Illustration & Tracking Info
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 52.r,
                  height: 52.r,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Icon(Icons.directions_bus_rounded, color: _gold, size: 26.sp),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic ? 'تتبع رحلتك' : 'Track your trip',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        countdownText,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          color: brandGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),

            // Row 3: Pickup -> Drop-off Mini Timeline
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pickupStop,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                          color: brandDarkNavy,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        displayTime,
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 8.r,
                  height: 8.r,
                  decoration: const BoxDecoration(
                    color: brandGreen,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Container(
                    height: 2.h,
                    margin: EdgeInsets.symmetric(horizontal: 4.w),
                    color: const Color(0xFFBBF7D0),
                  ),
                ),
                Icon(Icons.directions_bus_rounded, color: brandNavy, size: 16.sp),
                Expanded(
                  child: Container(
                    height: 2.h,
                    margin: EdgeInsets.symmetric(horizontal: 4.w),
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
                Container(
                  width: 8.r,
                  height: 8.r,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF94A3B8), width: 1.5),
                  ),
                ),
                Expanded(
                  child: Text(
                    dropoffStop.isNotEmpty ? dropoffStop : (trip?.route?.name ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w700,
                      color: brandDarkNavy,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),

            // Row 4: Track Now Button
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: SizedBox(
                height: 38.h,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TrackBusScreen(
                          reservationId: res.id,
                          channelId: trip?.channel,
                          startDate: res.reservationDate ?? trip?.plannedDate,
                          startTime: res.plannedStartTime,
                        ),
                      ),
                    ).then((_) {
                      widget.onReturnedFromTracking?.call();
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brandGold,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(horizontal: 22.w),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  child: Text(
                    isArabic ? 'تتبع الآن' : 'Track Now',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // ─── Trip Not Started: Compact Upcoming Trip Card ──────────────────────
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: brandNavy.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(14.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Title & View Details
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: brandNavy.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(Icons.event_note_rounded, color: brandNavy, size: 16.sp),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  isArabic ? 'رحلتك القادمة' : 'Upcoming Trip',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    color: brandDarkNavy,
                  ),
                ),
              ),
              GestureDetector(
                onTap: widget.onViewDetails,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF1F6),
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(color: _navy.withOpacity(0.15)),
                  ),
                  child: Text(
                    isArabic ? 'عرض التفاصيل' : 'View Details',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 10.5.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // Row 2: Date & Route
          Row(
            children: [
              if (formattedDate.isNotEmpty) ...[
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today_rounded, color: const Color(0xFF64748B), size: 12.sp),
                      SizedBox(width: 4.w),
                      Text(
                        formattedDate,
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          color: brandDarkNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 10.w),
              ],
              Expanded(
                child: Text(
                  routeText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                    color: brandDarkNavy,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          SizedBox(height: 10.h),

          // Row 3: Departure Time / Pickup Stop / Seats
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _buildInfoColumn(
                    caption: isArabic ? 'موعد الانطلاق' : 'Departure',
                    value: displayTime,
                    icon: Icons.access_time_rounded,
                    iconColor: const Color(0xFF64748B),
                  ),
                ),
                const VerticalDivider(width: 1, color: Color(0xFFE2E8F0)),
                Expanded(
                  child: _buildInfoColumn(
                    caption: isArabic ? 'نقطة الركوب' : 'Pickup Point',
                    value: pickupStop,
                    icon: Icons.location_on_rounded,
                    iconColor: brandGreen,
                  ),
                ),
                const VerticalDivider(width: 1, color: Color(0xFFE2E8F0)),
                Expanded(
                  child: _buildInfoColumn(
                    caption: isArabic ? 'عدد المقاعد' : 'Seats',
                    value: '${res.seatsCount}',
                    icon: Icons.person_outline_rounded,
                    iconColor: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoColumn({
    required String caption,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: Column(
        children: [
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.sp,
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 13.sp),
              SizedBox(width: 3.w),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF061B40),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── SecondaryPromoSlider Widget ────────────────────────────────────────────

class SecondaryPromoSlider extends StatefulWidget {
  const SecondaryPromoSlider({Key? key}) : super(key: key);

  @override
  State<SecondaryPromoSlider> createState() => _SecondaryPromoSliderState();
}

class _SecondaryPromoSliderState extends State<SecondaryPromoSlider> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (_pageController.hasClients) {
        int nextPage = (_currentPage + 1) % 2;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = Provider.of<ThisApplicationViewModel>(context, listen: false);

    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 24.h), // safe bottom margin
      child: Column(
        children: [
          Container(
            height: 140.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF082C69).withOpacity(0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: PageView(
              controller: _pageController,
              onPageChanged: (page) {
                setState(() {
                  _currentPage = page;
                });
              },
              children: [
                _buildSubscriptionsSlide(),
                _buildTrackBusSlide(viewModel),
              ],
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              2,
              (index) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: EdgeInsets.symmetric(horizontal: 3.w),
                width: _currentPage == index ? 14.w : 6.w,
                height: 6.h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3.r),
                  color: _currentPage == index ? const Color(0xFFF5A114) : Colors.grey[300],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionsSlide() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF082C69), Color(0xFF0D3E8D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      padding: EdgeInsets.all(16.r),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  translation(context)?.dailySubscriptions ?? "Daily Subscriptions",
                  style: TextStyle(
                    color: const Color(0xFFF5A114),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  translation(context)?.dailySubscriptionsDesc ?? "Save up to 40% on daily commutes with fixed schedules and guaranteed seats.",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 10.5.sp,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                SizedBox(
                  height: 28.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SubscriptionDiscoveryScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF5A114),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 14.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      translation(context)?.explorePlans ?? "Explore Plans",
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.stars_rounded,
              color: const Color(0xFFF5A114),
              size: 28.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackBusSlide(ThisApplicationViewModel viewModel) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF082C69), Color(0xFF061B40)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      padding: EdgeInsets.all(16.r),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  translation(context)?.trackYourBus ?? "Track Your Bus",
                  style: TextStyle(
                    color: const Color(0xFFF5A114),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  translation(context)?.trackYourBusDesc ?? "Follow your ride in real-time and plan your departure perfectly.",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 10.5.sp,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                SizedBox(
                  height: 28.h,
                  child: ElevatedButton(
                    onPressed: () {
                      if (viewModel.isLoggedIn != true) {
                        showLoginDialog(context, const TrackBusScreen());
                      } else {
                        final activeRes = viewModel.activeReservations.isNotEmpty ? viewModel.activeReservations.first : null;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TrackBusScreen(
                              reservationId: activeRes?.id,
                              channelId: activeRes?.trip?.channel,
                              startDate: activeRes?.reservationDate,
                              startTime: activeRes?.plannedStartTime,
                            ),
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF5A114),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: 14.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      translation(context)?.trackNow ?? "Track Now",
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.location_on_rounded,
              color: const Color(0xFFF5A114),
              size: 28.sp,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── DestinationSlider Widget ───────────────────────────────────────────────

class DestinationSlider extends StatefulWidget {
  final VoidCallback? onShowMap;

  const DestinationSlider({Key? key, this.onShowMap}) : super(key: key);

  @override
  State<DestinationSlider> createState() => _DestinationSliderState();
}

class _DestinationSliderState extends State<DestinationSlider> {
  final ScrollController _scrollController = ScrollController();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      double cardWidth = 112.w;
      double offset = _scrollController.offset;
      int page = (offset / cardWidth).round().clamp(0, 3);
      if (page != _currentPage) {
        setState(() {
          _currentPage = page;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final title = isArabic ? "اختر منطقتك" : "Choose Your Area";
    final subtitle = isArabic ? "ابحث عن خطوط ومواعيد الرحلات المتاحة في منطقتك" : "Find available routes and trip times in your area";

    final destinations = [
      {
        'name': isArabic ? "القاهرة" : "Cairo",
        'image': 'assets/images/destinations/cairo.jpg',
        'active': true,
        'filter': 'cairo',
        'title': isArabic ? "القاهرة" : "Cairo",
      },
      {
        'name': isArabic ? "الجيزة" : "Giza",
        'image': 'assets/images/destinations/giza.jpg',
        'active': true,
        'filter': 'giza',
        'title': isArabic ? "الجيزة" : "Giza",
      },
      {
        'name': isArabic ? "الساحل" : "North Coast",
        'image': 'assets/images/destinations/north_coast.jpg',
        'active': true,
        'filter': 'north_coast',
        'title': isArabic ? "الساحل" : "North Coast",
      },
      {
        'name': isArabic ? "شرم الشيخ" : "Sharm El Sheikh",
        'image': 'assets/images/destinations/sharm_el_sheikh.jpg',
        'active': false,
        'filter': 'sharm',
        'title': isArabic ? "شرم الشيخ" : "Sharm El Sheikh",
      },
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Location Icon
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: _navy.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  color: _navy,
                  size: 18.sp,
                ),
              ),
              SizedBox(width: 10.w),
              // Title & Subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                        color: _txtPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.sp,
                        color: _neutral,
                      ),
                    ),
                  ],
                ),
              ),
              // Show Map Chip
              if (widget.onShowMap != null)
                GestureDetector(
                  onTap: widget.onShowMap,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF1F6),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: _navy.withOpacity(0.15)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_outlined, color: _navy, size: 13.sp),
                        SizedBox(width: 4.w),
                        Text(
                          isArabic ? "عرض الخريطة" : "View Map",
                          style: TextStyle(
                            color: _navy,
                            fontSize: 10.5.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 12.h),
          // Region Cards Horizontal List
          SizedBox(
            height: 118.h,
            child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: destinations.length,
              itemBuilder: (context, index) {
                final dest = destinations[index];
                final bool active = dest['active'] as bool;
                final String name = dest['name'] as String;
                final String image = dest['image'] as String;

                // city photo; greyed out while the area isn't open yet
                Widget imageWidget = Image.asset(
                  image,
                  fit: BoxFit.cover,
                  width: 70.w,
                  height: 62.h,
                  cacheWidth: 240,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 70.w,
                    height: 62.h,
                    color: AppTheme.primary,
                    child: Icon(Icons.location_city_rounded, color: _gold, size: 24.sp),
                  ),
                );
                if (!active) {
                  imageWidget = ColorFiltered(
                    colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.saturation),
                    child: imageWidget,
                  );
                }

                return GestureDetector(
                  onTap: active
                      ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ShuttleDiscoveryScreen(
                                areaFilter: dest['filter'] as String?,
                                areaTitle: dest['title'] as String?,
                              ),
                            ),
                          );
                        }
                      : null,
                  child: Container(
                    width: 70.w,
                    margin: EdgeInsetsDirectional.only(
                      end: index == destinations.length - 1 ? 0 : 8.w,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(color: const Color(0xFFE6EBF2)),
                    ),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(14.r)),
                          child: Stack(
                            children: [
                              imageWidget,
                              if (!active)
                                Positioned.fill(
                                  child: Center(
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC061B40),
                                        borderRadius: BorderRadius.circular(6.r),
                                      ),
                                      child: Text(
                                        isArabic ? "قريبًا" : "Soon",
                                        style: TextStyle(
                                          color: _gold,
                                          fontSize: 11.sp,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 9.h, horizontal: 4.w),
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _txtPrimary,
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
