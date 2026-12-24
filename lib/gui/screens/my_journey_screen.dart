import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_my_subscriptions_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../connection/round_trip_api.dart';
import '../../model/reservation.dart';
import '../../services/service_locator.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/language_constants.dart';
import 'notifications_screen.dart';
import '../widgets/journey_trip_card.dart';
import 'round_trip_bookings_screen.dart';
import 'shuttle_discovery_screen.dart';

const _navy = AppTheme.primary;
const _gold = AppTheme.colorSecondary;
const _bg = AppTheme.backgroundColor;
const _neutral = AppTheme.normalGrey;
const _txtPrimary = AppTheme.darkGrey;

class MyJourneyScreen extends StatefulWidget {
  const MyJourneyScreen({Key? key}) : super(key: key);

  /// Bumped by the bottom nav each time My Trips is opened, so the screen
  /// re-picks its default tab (Upcoming when nothing is in progress).
  static final ValueNotifier<int> opened = ValueNotifier<int>(0);

  @override
  State<MyJourneyScreen> createState() => _MyJourneyScreenState();
}

class _MyJourneyScreenState extends State<MyJourneyScreen> {
  ThisApplicationViewModel thisApplicationModel = serviceLocator<ThisApplicationViewModel>();
  int _tripsTabIdx = 0; // 0 = النشطة, 1 = القادمة, 2 = السابقة
  // true until the customer taps a tab: the tab follows the trips (Active if one is
  // in progress, otherwise Upcoming)
  bool _autoTab = true;

  // search (route or stop name) and trip type filter: 0 all, 1 single trip, 2 subscription, 3 round trip
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int _typeFilter = 0;

  void _onOpened() => setState(() => _autoTab = true);

  @override
  void initState() {
    super.initState();
    MyJourneyScreen.opened.addListener(_onOpened);
  }

  @override
  void dispose() {
    MyJourneyScreen.opened.removeListener(_onOpened);
    _searchController.dispose();
    super.dispose();
  }

  void _syncAutoTab(ThisApplicationViewModel m) {
    if (!_autoTab) return;
    _tripsTabIdx = m.activeReservations.any(_isTripStarted) ? 0 : 1;
  }

  // Active: trip has started and not ended yet
  bool _isTripStarted(Reservation r) {
    final trip = r.trip;
    return trip?.endedAt == null && (trip?.startedAt != null || trip?.movementStartedAt != null);
  }

  List<Reservation> _reservationsForTab(ThisApplicationViewModel m) {
    switch (_tripsTabIdx) {
      case 0:
        return m.activeReservations.where(_isTripStarted).toList();
      case 1:
        return m.activeReservations.where((r) => !_isTripStarted(r)).toList();
      default:
        return m.pastReservations;
    }
  }

  bool get _isFiltering => _query.trim().isNotEmpty || _typeFilter != 0;

  List<Reservation> _applySearchAndFilter(List<Reservation> list) {
    final q = _query.trim().toLowerCase();
    return list.where((r) {
      switch (_typeFilter) {
        case 1:
          if (r.isSubscription || r.roundTripBookingId != null) return false;
          break;
        case 2:
          if (!r.isSubscription) return false;
          break;
        case 3:
          if (r.roundTripBookingId == null) return false;
          break;
      }
      if (q.isEmpty) return true;
      final names = [
        r.firstStop?.name,
        r.lastStop?.name,
        r.trip?.route?.name,
        r.startAddress,
        r.destinationAddress,
      ];
      return names.any((n) => n != null && n.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: _bg,
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, m, _) {
          final isRtl = Directionality.of(context) == TextDirection.rtl;
          _syncAutoTab(m);
          final reservations = _applySearchAndFilter(_reservationsForTab(m));
          final token = m.apiToken;

          return Column(
            children: [
              // Navy Header with Trips Tabs: Active / Upcoming / Past
              _buildHeader(m, isRtl),

              Expanded(
                child: RefreshIndicator(
                  color: _navy,
                  onRefresh: () async {
                    m.getReservationsEndpoint();
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 20.h),
                    children: [
                      _buildSubscriptionsLink(m, isRtl),
                      SizedBox(height: 12.h),
                      _buildSearchAndFilter(isRtl),
                      SizedBox(height: 12.h),
                      if (m.reservationsLoadingState.inLoading() && reservations.isEmpty)
                        Padding(
                          padding: EdgeInsets.only(top: 80.h),
                          child: const Center(child: CircularProgressIndicator(color: _navy)),
                        )
                      else if (reservations.isEmpty && _isFiltering)
                        _buildNoMatches(isRtl)
                      else if (reservations.isEmpty)
                        _buildEmptyState(isRtl)
                      else
                        ...List.generate(reservations.length, (i) {
                          return Padding(
                            key: ValueKey('journey_res_${reservations[i].id}'),
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: JourneyTripCard(
                              key: ValueKey('journey_ticket_${reservations[i].id}'),
                              index: i,
                              reservation: reservations[i],
                            ),
                          );
                        }),

                      // Round-trip bookings link
                      if (_tripsTabIdx != 0 && token != null && token.isNotEmpty)
                        Center(
                          child: TextButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => RoundTripBookingsScreen(api: RoundTripApi(token)),
                            )),
                            icon: Icon(Icons.swap_horiz_rounded, color: AppTheme.gold, size: 18.sp),
                            label: Text(
                              isRtl ? 'حجوزات الذهاب والعودة' : 'Round-trip bookings',
                              style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: _navy),
                            ),
                          ),
                        ),

                      SizedBox(height: 4.h),
                      _buildSafetyNote(isRtl),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }

  Widget _buildHeader(ThisApplicationViewModel m, bool isRtl) {
    final activeCount = m.activeReservations.where(_isTripStarted).length;
    final upcomingCount = m.activeReservations.length - activeCount;
    final pastCount = m.pastReservations.length;
    final tabs = [
      {'icon': Icons.directions_bus_rounded, 'title': isRtl ? 'النشطة' : 'Active', 'count': activeCount},
      {'icon': Icons.calendar_month_rounded, 'title': isRtl ? 'القادمة' : 'Upcoming', 'count': upcomingCount},
      {'icon': Icons.history_rounded, 'title': isRtl ? 'السابقة' : 'Past', 'count': pastCount},
    ];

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
      padding: EdgeInsets.fromLTRB(16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 18.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Logo & Notifications
          Row(
            children: [
              Image.asset(
                'assets/images/beepgo_logo.png',
                height: 46.h,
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
                child: Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.notifications_none_rounded, color: Colors.white, size: 20.sp),
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          // Row 2: Title & Subtitle
          Text(
            translation(context)?.myJourney ?? 'رحلتي',
            style: TextStyle(color: Colors.white, fontSize: 24.sp, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 2.h),
          Text(
            isRtl ? 'كل رحلاتك في مكان واحد' : 'All your trips in one place',
            style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12.5.sp),
          ),
          SizedBox(height: 16.h),
          // Row 3: Segmented Tabs
          Container(
            padding: EdgeInsets.all(4.r),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14.r),
            ),
            child: Row(
              children: List.generate(tabs.length, (index) {
                final isSelected = _tripsTabIdx == index;
                final count = tabs[index]['count'] as int;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _autoTab = false;
                        _tripsTabIdx = index;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: EdgeInsets.symmetric(vertical: 9.h),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(11.r),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            tabs[index]['icon'] as IconData,
                            size: 15.sp,
                            color: isSelected ? _navy : Colors.white.withOpacity(0.8),
                          ),
                          SizedBox(width: 5.w),
                          Text(
                            tabs[index]['title'] as String,
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              color: isSelected ? _navy : Colors.white.withOpacity(0.85),
                            ),
                          ),
                          if (count > 0) ...[
                            SizedBox(width: 5.w),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.h),
                              decoration: BoxDecoration(
                                // selected tab is white, so its count sits on navy
                                color: isSelected ? _navy : Colors.white.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              child: Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  /// Shortcut to My Subscriptions from My Trips.
  Widget _buildSubscriptionsLink(ThisApplicationViewModel m, bool isRtl) {
    final count = m.mySubscriptionPasses.length;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RegularSubscriptionMySubscriptionsScreen()),
        ),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: _navy.withOpacity(0.10)),
          ),
          child: Row(
            children: [
              Container(
                width: 40.r,
                height: 40.r,
                decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(12.r)),
                child: Icon(Icons.card_membership_rounded, color: _gold, size: 20.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRtl ? 'اشتراكاتي' : 'My subscriptions',
                      style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w800, color: _navy),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      isRtl ? 'رصيد الرحلات وتفاصيل كل اشتراك' : 'Ride balance and details of each pass',
                      style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey),
                    ),
                  ],
                ),
              ),
              if (count > 0)
                Container(
                  margin: EdgeInsetsDirectional.only(end: 6.w),
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                  decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(10.r)),
                  child: Text('$count', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              Icon(isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: _navy.withOpacity(0.5)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchAndFilter(bool isRtl) {
    final filters = isRtl
        ? const ['الكل', 'رحلة فردية', 'اشتراك', 'ذهاب وعودة']
        : const ['All', 'Single', 'Subscription', 'Round trip'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 46.h,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            style: TextStyle(fontSize: 13.5.sp, color: _txtPrimary),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 12.h),
              hintText: isRtl ? 'ابحث باسم الخط أو المحطة' : 'Search by line or stop',
              hintStyle: TextStyle(fontSize: 13.sp, color: _neutral),
              prefixIcon: Icon(Icons.search_rounded, color: _neutral, size: 20.sp),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(Icons.close_rounded, color: _neutral, size: 18.sp),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
        ),
        SizedBox(height: 10.h),
        // segmented filter: selected = white pill with navy text on the grey track
        Container(
          padding: EdgeInsets.all(4.r),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF1F6),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            children: List.generate(filters.length, (i) {
              final selected = _typeFilter == i;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _typeFilter = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    decoration: BoxDecoration(
                      color: selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(9.r),
                      boxShadow: selected
                          ? [BoxShadow(color: _navy.withOpacity(0.08), blurRadius: 6, offset: const Offset(0, 2))]
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        filters[i],
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected ? _navy : _neutral,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildNoMatches(bool isRtl) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 40.h, horizontal: 16.w),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 40.sp, color: _neutral),
          SizedBox(height: 10.h),
          Text(
            isRtl ? 'لا توجد رحلات تطابق البحث' : 'No trips match your search',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
          ),
          SizedBox(height: 4.h),
          TextButton(
            onPressed: () {
              _searchController.clear();
              setState(() {
                _query = '';
                _typeFilter = 0;
              });
            },
            child: Text(
              isRtl ? 'مسح البحث والفلتر' : 'Clear search and filter',
              style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: _navy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isRtl) {
    final String title;
    final String subtitle;
    final IconData icon;
    switch (_tripsTabIdx) {
      case 0:
        icon = Icons.directions_bus_outlined;
        title = isRtl ? 'لا توجد رحلة نشطة الآن' : 'No active trip right now';
        subtitle = isRtl ? 'ستظهر رحلتك هنا فور انطلاقها لتتمكن من تتبعها' : 'Your trip appears here once it starts so you can track it';
        break;
      case 1:
        icon = Icons.event_available_outlined;
        title = isRtl ? 'لا توجد رحلات قادمة' : 'No upcoming trips';
        subtitle = isRtl ? 'احجز رحلتك القادمة في خطوات بسيطة' : 'Book your next trip in a few simple steps';
        break;
      default:
        icon = Icons.history_rounded;
        title = isRtl ? 'لا توجد رحلات سابقة' : 'No past trips';
        subtitle = isRtl ? 'ستظهر هنا رحلاتك المكتملة والملغاة' : 'Your completed and cancelled trips appear here';
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 48.h, horizontal: 16.w),
      child: Column(
        children: [
          Container(
            width: 84.r,
            height: 84.r,
            decoration: BoxDecoration(
              color: _navy.withOpacity(0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40.sp, color: _navy),
          ),
          SizedBox(height: 16.h),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
          ),
          SizedBox(height: 6.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5.sp, color: _neutral),
          ),
          if (_tripsTabIdx != 2) ...[
            SizedBox(height: 20.h),
            SizedBox(
              height: 46.h,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ShuttleDiscoveryScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: 22.w),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                icon: Icon(Icons.directions_bus_rounded, color: Colors.white, size: 18.sp),
                label: Text(
                  isRtl ? 'احجز رحلة شاتل' : 'Book a Shuttle',
                  style: TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSafetyNote(bool isRtl) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: _navy, size: 22.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRtl ? 'رحلتك آمنة ومضمونة مع BeepGo' : 'Your trip is safe with BeepGo',
                  style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
                ),
                SizedBox(height: 2.h),
                Text(
                  isRtl ? 'في حالة وجود أي مشكلة، تواصل معنا على مدار الساعة' : 'If anything goes wrong, contact us around the clock',
                  style: TextStyle(fontSize: 10.5.sp, color: _neutral),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
