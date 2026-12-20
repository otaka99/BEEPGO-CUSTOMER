import 'dart:async';
import 'package:beepgo_customer/utils/saved_location.dart';
import 'package:beepgo_customer/gui/widgets/trip_type_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/subscription_start_occurrence_screen.dart';
import 'package:beepgo_customer/gui/screens/subscription_selection.dart';
import 'package:beepgo_customer/gui/widgets/discovery_route_preview_card.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/area_suggestion.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/service_locator.dart';

const _navy = AppTheme.primary;          // #082C69
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

class SubscriptionDiscoveryScreen extends StatefulWidget {
  final bool isTab;

  const SubscriptionDiscoveryScreen({
    super.key,
    this.isTab = false,
  });

  @override
  State<SubscriptionDiscoveryScreen> createState() => _SubscriptionDiscoveryScreenState();
}

class _SubscriptionDiscoveryScreenState extends State<SubscriptionDiscoveryScreen> {
  final TextEditingController _searchController = TextEditingController();
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  Timer? _debounce;
  bool _isLoading = true;
  String _errorMessage = '';
  List<SubscriptionRoute> _allSubscriptionRoutes = [];
  List<SubscriptionRoute> _filteredSubscriptionRoutes = [];
  // last search that already showed the questionnaire prompt (once per query)
  String? _suggestionPromptedFor;
  TripTypeFilterValue _tripType = TripTypeFilterValue.all;
  LatLng? _userLocation;

  @override
  void initState() {
    super.initState();
    _initUserLocation().whenComplete(() {
      if (mounted) _fetchSubscriptionDiscoveryTrips();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _initUserLocation() async {
    // the location picked on the booking route list wins over GPS
    final saved = await SavedLocation.load();
    if (saved != null) {
      if (mounted) setState(() => _userLocation = LatLng(saved.latitude, saved.longitude));
      return;
    }
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 4),
          );
          if (mounted) {
            setState(() {
              _userLocation = LatLng(position.latitude, position.longitude);
            });
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchSubscriptionDiscoveryTrips([String? searchQuery]) async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);

    // Compute date_from (today) and date_to (30 days in future)
    final today = DateTime.now();
    final dateFrom = "${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}";
    final futureLimit = today.add(const Duration(days: 30));
    final dateTo = "${futureLimit.year}-${futureLimit.month.toString().padLeft(2, '0')}-${futureLimit.day.toString().padLeft(2, '0')}";

    vm.getAvailableSubscriptionTripsEndpoint(
      dateFrom: dateFrom,
      dateTo: dateTo,
      startLat: _userLocation?.latitude,
      startLng: _userLocation?.longitude,
      onFailure: () {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage = Directionality.of(context) == TextDirection.rtl
              ? 'تعذر تحميل الاشتراكات' : 'Unable to load subscriptions';
        });
      },
      onFinished: (routes) {
        if (!mounted) return;
        final grouped = _groupSubscriptionRoutesByRouteId(routes);
        setState(() {
          _allSubscriptionRoutes = grouped;
          _applySearchFilter(searchQuery ?? _searchController.text);
          _isLoading = false;
        });
      },
    );
  }

  List<SubscriptionRoute> _groupSubscriptionRoutesByRouteId(List<SubscriptionRoute> rawRoutes) {
    final Map<int, SubscriptionRoute> groupedByRoute = {};

    for (var route in rawRoutes) {
      final rId = int.tryParse(route.routeId ?? '');
      if (rId == null) {
        // If route_id is missing or invalid, fallback to unique negative key to prevent dropping items
        final fallbackKey = -(int.tryParse(route.parentTripId ?? route.id) ?? (groupedByRoute.length + 1));
        groupedByRoute[fallbackKey] = route;
        continue;
      }

      if (!groupedByRoute.containsKey(rId)) {
        groupedByRoute[rId] = route;
        continue;
      }

      final existingRoute = groupedByRoute[rId]!;

      // Merge occurrences without duplicate planned_trip_id
      final mergedOccurrences = List<SubscriptionOccurrence>.from(existingRoute.occurrences);
      for (var occ in route.occurrences) {
        final alreadyExists = mergedOccurrences.any((e) => e.plannedTripId == occ.plannedTripId);
        if (!alreadyExists) {
          mergedOccurrences.add(occ);
        }
      }

      // Sort merged occurrences chronologically by planned_date, start_time
      mergedOccurrences.sort((a, b) {
        final dComp = a.plannedDate.compareTo(b.plannedDate);
        if (dComp != 0) return dComp;
        return a.startTime.compareTo(b.startTime);
      });

      // Merge schedules (unique)
      final mergedSchedules = List<String>.from(existingRoute.schedules);
      for (var sch in route.schedules) {
        if (!mergedSchedules.contains(sch)) {
          mergedSchedules.add(sch);
        }
      }
      mergedSchedules.sort();

      // Merge plans (deduplicate by periodType / id, keep only weekly & monthly)
      final mergedPlans = List<SubscriptionPlan>.from(
        existingRoute.plans.where((p) => p.isSupportedPeriod),
      );
      for (var p in route.plans.where((p) => p.isSupportedPeriod)) {
        final alreadyHas = mergedPlans.any(
          (e) => (e.periodType != null && e.periodType == p.periodType) || e.id == p.id,
        );
        if (!alreadyHas) {
          mergedPlans.add(p);
        }
      }
      mergedPlans.sort((a, b) => (a.isWeekly ? 0 : 1).compareTo(b.isWeekly ? 0 : 1));

      // Merge stops: prefer whichever has more stops
      final mergedStops = existingRoute.stops.length >= route.stops.length
          ? existingRoute.stops
          : route.stops;

      // Merge remainingSeatsPerSchedule
      final mergedSeats = Map<String, int>.from(existingRoute.remainingSeatsPerSchedule);
      route.remainingSeatsPerSchedule.forEach((k, v) {
        mergedSeats.putIfAbsent(k, () => v);
      });

      groupedByRoute[rId] = existingRoute.copyWith(
        routeName: (existingRoute.routeName?.trim().isNotEmpty == true)
            ? existingRoute.routeName
            : route.routeName,
        occurrences: mergedOccurrences,
        schedules: mergedSchedules,
        plans: mergedPlans,
        stops: mergedStops,
        remainingSeatsPerSchedule: mergedSeats,
        supportsRoundTrip:
            existingRoute.supportsRoundTrip ||
            route.supportsRoundTrip ||
            mergedOccurrences.any((o) => o.supportsRoundTrip),
        returnRouteId: existingRoute.returnRouteId ?? route.returnRouteId,
        returnRouteName: (existingRoute.returnRouteName?.trim().isNotEmpty == true)
            ? existingRoute.returnRouteName
            : route.returnRouteName,
        roundTripWeeklyDiscountPercent:
            existingRoute.roundTripWeeklyDiscountPercent ??
            route.roundTripWeeklyDiscountPercent,
        roundTripMonthlyDiscountPercent:
            existingRoute.roundTripMonthlyDiscountPercent ??
            route.roundTripMonthlyDiscountPercent,
      );
    }

    return groupedByRoute.values.where((route) => route.plans.isNotEmpty).toList();
  }

  void _applyFilters() {
    final q = _searchController.text.trim().toLowerCase();

    _filteredSubscriptionRoutes = _allSubscriptionRoutes.where((route) {
      if (!_tripType.accepts(route.supportsRoundTrip)) return false;
      // Search query match
      if (q.isNotEmpty) {
        final routeNameMatch = (route.routeName ?? '').toLowerCase().contains(q);
        final returnRouteMatch = (route.returnRouteName ?? '').toLowerCase().contains(q);
        final fromMatch = route.from.toLowerCase().contains(q);
        final toMatch = route.to.toLowerCase().contains(q);
        final stopsMatch = route.stops.any((s) => s.name.toLowerCase().contains(q));
        if (!routeNameMatch && !returnRouteMatch && !fromMatch && !toMatch && !stopsMatch) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  void _applySearchFilter(String query) {
    _applyFilters();
  }

  void _onSearchChanged(String val) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _applyFilters();
      });
      _maybeAskForSuggestion();
    });
  }

  // nothing found for a typed search: offer the "suggest an area / stop" questionnaire
  void _maybeAskForSuggestion() {
    final q = _searchController.text.trim();
    if (q.isEmpty || _isLoading || _errorMessage.isNotEmpty) return;
    if (_filteredSubscriptionRoutes.isNotEmpty || _suggestionPromptedFor == q) return;
    _suggestionPromptedFor = q;
    FocusScope.of(context).unfocus();
    showAreaSuggestionPrompt(context);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _applyFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: _bg,
      body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Hero Header + Search Bar (Matching ShuttleDiscoveryScreen)
            Container(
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
              padding: EdgeInsets.fromLTRB(
                  16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 20.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Back Button & Logo
                  Row(
                    children: [
                      // back on the leading side (right in Arabic), logo at the end
                      if (!widget.isTab)
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: EdgeInsets.all(7.r),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withOpacity(0.5)),
                            ),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 17.sp,
                            ),
                          ),
                        ),
                      const Spacer(),
                      Image.asset(
                        'assets/images/beepgo_logo.png',
                        height: 46.h,
                        fit: BoxFit.contain,
                        color: Colors.white,
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  // Row 2: Title & Subtitle
                  Text(
                    isRtl ? 'خطوط الاشتراك' : 'Subscription Routes',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    isRtl
                        ? 'اختر المسار الذي تريد تكراره خلال اشتراكك'
                        : 'Choose the route you want to repeat during your subscription',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 12.sp,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  // Search Bar Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      style: TextStyle(fontSize: 14.sp, color: _txtPrimary),
                      decoration: InputDecoration(
                        hintText: isRtl ? 'ابحث عن خط أو منطقة' : 'Search for a route or area',
                        hintStyle: TextStyle(color: _neutral.withOpacity(0.7), fontSize: 13.sp),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, color: _neutral),
                                onPressed: _clearSearch,
                              )
                            : const Icon(Icons.search_rounded, color: _txtPrimary),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 13.h),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // One way / round trip filter
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
              child: TripTypeFilter(
                value: _tripType,
                onChanged: (v) => setState(() {
                  _tripType = v;
                  _applyFilters();
                }),
              ),
            ),
            SizedBox(height: 4.h),

            // Content List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _navy))
                  : _errorMessage.isNotEmpty
                      ? _buildErrorView()
                      : _filteredSubscriptionRoutes.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              color: _navy,
                              onRefresh: () => _fetchSubscriptionDiscoveryTrips(_searchController.text),
                              child: ListView.builder(
                                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                                itemCount: _filteredSubscriptionRoutes.length,
                                itemBuilder: (context, index) {
                                  final route = _filteredSubscriptionRoutes[index];
                                  return _buildSubscriptionTripCard(route);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: 32.h),
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 32.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.directions_bus_rounded, size: 72.r, color: _neutral.withOpacity(0.4)),
              SizedBox(height: 16.h),
              Text(
                _searchController.text.isNotEmpty
                    ? 'لا توجد رحلات اشتراك تطابق البحث'
                    : 'لا توجد رحلات اشتراك متاحة حالياً',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
              ),
              SizedBox(height: 20.h),
              if (_searchController.text.isNotEmpty)
                ElevatedButton.icon(
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(translation(context)?.browseAllTrips ?? 'عرض كل رحلات الاشتراك المتاحة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: 32.h),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 48.r, color: Colors.redAccent),
            SizedBox(height: 12.h),
            Text(_errorMessage, style: TextStyle(color: Colors.redAccent, fontSize: 14.sp)),
            SizedBox(height: 16.h),
            ElevatedButton(
              onPressed: () => _fetchSubscriptionDiscoveryTrips(_searchController.text),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white),
              child: Text(translation(context)?.retry ?? 'إعادة المحاولة', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _getSubscriptionPreviewDates(SubscriptionRoute route) {
    if (route.occurrences.isEmpty) return [];

    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final validDates = <String>{};
    for (var occ in route.occurrences) {
      final rawDate = occ.plannedDate.trim();
      if (rawDate.isEmpty) continue;
      final dateStr = rawDate.split(' ').first;

      // Skip past calendar days
      if (dateStr.compareTo(todayStr) < 0) continue;

      // On today, check if at least one occurrence hasn't passed
      if (dateStr == todayStr) {
        final t = occ.startTime.trim();
        if (t.isNotEmpty) {
          final comparableTime = t.length == 5 ? '$t:00' : t;
          final comparableCurrent = currentTimeStr.length == 5 ? '$currentTimeStr:00' : currentTimeStr;
          if (comparableTime.compareTo(comparableCurrent) <= 0) {
            continue;
          }
        }
      }
      validDates.add(dateStr);
    }

    final sortedDates = validDates.toList()..sort();
    return sortedDates.take(4).toList();
  }

  // Frequency from the route's daily departure times
  Widget _buildSubscriptionTripCard(SubscriptionRoute route) {
    final firstStopName = route.from.isNotEmpty ? route.from : (route.stops.isNotEmpty ? route.stops.first.name : '');
    final lastStopName = route.to.isNotEmpty ? route.to : (route.stops.isNotEmpty ? route.stops.last.name : '');
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final configuredRouteTitle = route.primaryRouteTitle();
    final routeTitle = configuredRouteTitle.isNotEmpty
        ? getLocalizedValue(context, configuredRouteTitle)
        : (firstStopName.isNotEmpty && lastStopName.isNotEmpty
            ? '$firstStopName - $lastStopName'
            : (translation(context)?.regularSubscriptionsTitle ?? 'خط الاشتراك'));
    final routeSubtitle = (firstStopName.isNotEmpty && lastStopName.isNotEmpty)
        ? (isRtl ? '$firstStopName ← $lastStopName' : '$firstStopName → $lastStopName')
        : null;

    final previewDates = _getSubscriptionPreviewDates(route);

    return DiscoveryRoutePreviewCard(
      routeTitle: routeTitle,
      routeSubtitle: routeSubtitle,
      previewDates: previewDates,
      operatingWeekdays: weekdaysInComingWeek(route.occurrences.map((o) => o.plannedDate)),
      supportsRoundTrip: route.supportsRoundTrip,
      originName: firstStopName,
      destinationName: lastStopName,
      onTap: () {
        final selectionState = initialSubscriptionState(route: route);
        if (selectionState == null) return;
        if (route.schedules.isNotEmpty) {
          selectionState.selectedTime = route.schedules[0];
        }
        if (route.plans.isNotEmpty) {
          selectionState.selectedPlan = route.plans[0];
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubscriptionStartOccurrenceScreen(
              state: selectionState,
            ),
          ),
        );
      },
    );
  }
}
