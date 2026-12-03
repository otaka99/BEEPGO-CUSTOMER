import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:unicons/unicons.dart';

import '../../model/place.dart';
import '../../model/reservation.dart';
import '../../services/service_locator.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/language_constants.dart';
import '../widgets/beepgo_app_header.dart';
import '../widgets/my_interstitial_ad.dart';
import '../widgets/my_subscriptions_content.dart';
import '../widgets/no_animation_page_route.dart';
import '../widgets/ticket_widget.dart';
import 'favorite_places_screen.dart';
import 'reservation_dialog.dart';
import 'reservations_screen.dart';
import 'set_location_on_map_screen.dart';
import 'set_start_end_time_for_trip_screen.dart';
import 'shuttle_discovery_screen.dart';
import 'track_bus_screen.dart';
import '../../connection/utils.dart';
import '../../widgets.dart';

const _navy = AppTheme.primary;
const _gold = AppTheme.colorSecondary;
const _bg = AppTheme.backgroundColor;
const _neutral = AppTheme.normalGrey;
const _txtPrimary = AppTheme.darkGrey;

class MyJourneyScreen extends StatefulWidget {
  const MyJourneyScreen({super.key});

  @override
  State<MyJourneyScreen> createState() => _MyJourneyScreenState();
}

class _MyJourneyScreenState extends State<MyJourneyScreen> {
  ThisApplicationViewModel thisApplicationModel = serviceLocator<ThisApplicationViewModel>();
  Position? currentGPSLocation;
  bool? locationServiceStatus;
  int _mainSegmentIdx = 0; // 0 = رحلاتي, 1 = اشتراكاتي

  @override
  void initState() {
    super.initState();
    MyInterstitialAd.createInterstitialAd();
    checkLocationService(context).then((LocationServicesStatus value) {
      locationServiceStatus = value == LocationServicesStatus.enabled;
      if (locationServiceStatus != null && locationServiceStatus!) {
        getLocation().then((value) {
          currentGPSLocation = value;
        });
      }
    });
  }

  @override
  void dispose() {
    MyInterstitialAd.dispose();
    super.dispose();
  }

  Future<void> startSearch() async {
    Place? startPlace;
    Place? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SetLocationOnMapScreen(action: "SetAddress"),
      ),
    );
    if (result != null) {
      if (currentGPSLocation != null) {
        startPlace = Place(
          address: translation(context)?.currentLocation ?? "Current location",
          latitude: currentGPSLocation?.latitude,
          longitude: currentGPSLocation?.longitude,
        );
      }
      if (context.mounted) {
        _pushNoAnim(
          SetStartEndTimeForTripScreen(
            startPlace: startPlace,
            destinationPlace: result,
          ),
        );
      }
    }
  }

  void _pushNoAnim(Widget page) {
    Navigator.push(
      context,
      NoAnimationPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: BeepGoAppHeader(
        title: translation(context)?.myJourney ?? 'رحلتي',
        showBackButton: false,
      ),
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, m, _) {
          return Column(
            children: [
              TripsSubscriptionsSegmentedTabs(
                selectedIndex: _mainSegmentIdx,
                onTabChanged: (idx) {
                  setState(() {
                    _mainSegmentIdx = idx;
                  });
                  if (idx == 1 && m.mySubscriptionPasses.isEmpty) {
                    m.getMySubscriptionPassesEndpoint();
                  }
                },
              ),
              Expanded(
                child: _mainSegmentIdx == 0
                    ? RefreshIndicator(
                        color: _navy,
                        onRefresh: () async {
                          m.getReservationsEndpoint();
                          m.getFavoritesEndpoint();
                        },
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Current / Upcoming Trip Section
                              _buildUpcomingTripSection(m),

                              SizedBox(height: 20.h),

                              // 2. Live Tracking Section (if active trackable booking exists)
                              _buildLiveTrackingSection(m),

                              // 3. Quick Action Cards (Favorite Places & All My Trips)
                              _buildQuickActionCards(m),
                            ],
                          ),
                        ),
                      )
                    : MySubscriptionsContent(parentWidget: widget),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── 1. Upcoming / Active Trip Card ─────────────────────────────────────────
  Widget _buildUpcomingTripSection(ThisApplicationViewModel m) {
    if (m.reservationsLoadingState.inLoading()) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              translation(context)?.upcomingBookings ?? 'رحلتك القادمة',
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
                color: _txtPrimary,
              ),
            ),
            SizedBox(height: 10.h),
            const Center(child: CircularProgressIndicator(color: _navy)),
          ],
        ),
      );
    }

    final List<Reservation> active = m.activeReservations;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                active.isNotEmpty ? 'رحلتك الحالية' : (translation(context)?.upcomingBookings ?? 'رحلتك القادمة'),
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w700,
                  color: _txtPrimary,
                ),
              ),
              if (active.isNotEmpty)
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReservationsScreen(onlyActive: true)),
                  ),
                  child: Text(
                    translation(context)?.viewAll ?? 'عرض الكل',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 10.h),
          active.isNotEmpty
              ? Column(
                  children: active.map((res) {
                    return Padding(
                      key: ValueKey('journey_pad_${res.id}'),
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: _UpcomingTripCardWrapper(
                        key: ValueKey('journey_card_${res.id}'),
                        reservation: res,
                      ),
                    );
                  }).toList(),
                )
              : Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: 24.h, horizontal: 16.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(color: const Color(0xFFEFF2F6)),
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
                      Container(
                        padding: EdgeInsets.all(12.r),
                        decoration: const BoxDecoration(
                          color: _bg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.calendar_today_rounded,
                          color: _neutral.withOpacity(0.6),
                          size: 24.sp,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        translation(context)?.noUpcomingBookings ?? 'لا توجد رحلة قادمة حالياً',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: _txtPrimary,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'احجز رحلتك القادمة الآن بكل سهولة!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: _neutral,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      SizedBox(
                        height: 38.h,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ShuttleDiscoveryScreen(),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _gold,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            'احجز رحلة الآن',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );
  }

  // ── 2. Live Tracking Card ──────────────────────────────────────────────────
  Widget _buildLiveTrackingSection(ThisApplicationViewModel m) {
    final List<Reservation> active = m.activeReservations;
    if (active.isEmpty) return const SizedBox.shrink();

    final activeRes = active.first;
    // Check if trip status or booking lifecycle permits live tracking
    bool canTrack = activeRes.id > 0;
    if (!canTrack) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF082C69), Color(0xFF0F3C85)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF082C69).withOpacity(0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: _gold.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.location_on_rounded, color: _gold, size: 24.sp),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    translation(context)?.trackTripLive ?? 'تتبع الرحلة مباشرة',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    'شاهد موقع الباص والمحطات المتبقية في الوقت الفعلي',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 11.sp,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            ElevatedButton(
              onPressed: () {
                if (m.isLoggedIn != true) {
                  showLoginDialog(context, widget);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TrackBusScreen(
                        reservationId: activeRes.id,
                        channelId: activeRes.trip?.channel,
                        startDate: activeRes.reservationDate,
                        startTime: activeRes.plannedStartTime,
                      ),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                elevation: 0,
              ),
              child: Text(
                'تتبع الآن',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 3. Quick Action Cards ──────────────────────────────────────────────────
  Widget _buildQuickActionCards(ThisApplicationViewModel m) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        children: [
          // Card A: Favorite Places
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (m.isLoggedIn != true) {
                  showLoginDialog(context, widget);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FavoritePlacesScreen()),
                  );
                }
              },
              child: Container(
                padding: EdgeInsets.all(14.r),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFEFF2F6)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    )
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.r),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(UniconsLine.heart, color: Colors.redAccent, size: 20.sp),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            translation(context)?.favoritePlaces ?? 'أماكني المفضلة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _navy,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            'الأماكن المحفوظة',
                            style: TextStyle(
                              color: _neutral,
                              fontSize: 10.sp,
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
          SizedBox(width: 12.w),
          // Card B: All My Trips
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (m.isLoggedIn != true) {
                  showLoginDialog(context, widget);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReservationsScreen()),
                  );
                }
              },
              child: Container(
                padding: EdgeInsets.all(14.r),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFEFF2F6)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    )
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.r),
                      decoration: BoxDecoration(
                        color: _navy.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(UniconsLine.ticket, color: _navy, size: 20.sp),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            translation(context)?.allMyTrips ?? 'كل رحلاتي',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _navy,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            'سجل الحجوزات',
                            style: TextStyle(
                              color: _neutral,
                              fontSize: 10.sp,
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
    );
  }
}

class _UpcomingTripCardWrapper extends StatelessWidget {
  final Reservation reservation;
  const _UpcomingTripCardWrapper({super.key, required this.reservation});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFEFF2F6), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          showReservationDetailsModal(context, reservation, index: 0);
        },
        child: TicketContentWidget(
          key: ValueKey('upcoming_ticket_${reservation.id}'),
          isDialog: false,
          index: 0,
          reservation: reservation,
        ),
      ),
    );
  }
}
