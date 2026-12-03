import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'regular_subscription_details_screen.dart';
import 'subscription_selection.dart';
import 'subscription_start_occurrence_screen.dart';
import 'subscription_stop_selection_screen.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:intl/intl.dart' as intl;

class RegularSubscriptionRoutesScreen extends StatefulWidget {
  final SubscriptionSelectionState state;

  const RegularSubscriptionRoutesScreen({
    Key? key,
    required this.state,
  }) : super(key: key);

  @override
  State<RegularSubscriptionRoutesScreen> createState() => _RegularSubscriptionRoutesScreenState();
}

class _RegularSubscriptionRoutesScreenState extends State<RegularSubscriptionRoutesScreen> {
  String _selectedFilter = "all";
  List<SubscriptionRoute> _fullRoutes = [];
  List<SubscriptionRoute> _visibleRoutes = [];
  bool _hasLoaded = false;

  @override
  void initState() {
    super.initState();
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    if (vm.subscriptionRoutes.isNotEmpty) {
      _fullRoutes = vm.subscriptionRoutes;
      _visibleRoutes = vm.subscriptionRoutes;
      _hasLoaded = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Validate date (must not be stale/past date)
      DateTime apiDate = widget.state.startDate;
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      final selectedStart = DateTime(apiDate.year, apiDate.month, apiDate.day);
      
      String dateValidity = "valid";
      if (selectedStart.isBefore(todayStart)) {
        apiDate = today;
        dateValidity = "fixed_from_past";
      }

      String? dateStr;
      try {
        dateStr = "${apiDate.year}-${apiDate.month.toString().padLeft(2, '0')}-${apiDate.day.toString().padLeft(2, '0')}";
      } catch (_) {}

      final String origDateStr = "${widget.state.startDate.year}-${widget.state.startDate.month.toString().padLeft(2, '0')}-${widget.state.startDate.day.toString().padLeft(2, '0')}";

      // Retrieve/compute range and mode parameters
      final searchMode = widget.state.searchMode ?? "future_range";
      String? dateFrom = widget.state.dateFrom;
      String? dateTo = widget.state.dateTo;
      String? exactDate = widget.state.exactDate;

      // If these parameters are missing, compute them from widget.state
      if (widget.state.searchMode == null) {
        dateFrom = dateStr;
        final DateTime futureLimit = apiDate.add(const Duration(days: 30));
        dateTo = "${futureLimit.year}-${futureLimit.month.toString().padLeft(2, '0')}-${futureLimit.day.toString().padLeft(2, '0')}";
      }

      String? targetDate;
      String compatibilityDateSent = "no";
      String compatibilityDate = "None";

      if (searchMode == "future_range") {
        targetDate = null;
        compatibilityDateSent = "no";
        compatibilityDate = "None";
      } else {
        targetDate = exactDate;
        dateFrom = null;
        dateTo = null;
      }

      // Pre-populate query params immediately on open
      final Map<String, String> initialParams = {};
      if (widget.state.selectedRoute.from.isNotEmpty) initialParams['start_address'] = widget.state.selectedRoute.from;
      if (widget.state.selectedRoute.to.isNotEmpty) initialParams['destination_address'] = widget.state.selectedRoute.to;
      if (widget.state.fromPlace?.latitude != null) initialParams['start_lat'] = widget.state.fromPlace!.latitude.toString();
      if (widget.state.fromPlace?.longitude != null) initialParams['start_lng'] = widget.state.fromPlace!.longitude.toString();
      if (widget.state.toPlace?.latitude != null) initialParams['end_lat'] = widget.state.toPlace!.latitude.toString();
      if (widget.state.toPlace?.longitude != null) initialParams['end_lng'] = widget.state.toPlace!.longitude.toString();
      if (targetDate != null) initialParams['date'] = targetDate;
      if (dateFrom != null) initialParams['date_from'] = dateFrom;
      if (dateTo != null) initialParams['date_to'] = dateTo;
      if (widget.state.startStopId != null) initialParams['start_stop_id'] = widget.state.startStopId!;
      if (widget.state.endStopId != null) initialParams['end_stop_id'] = widget.state.endStopId!;

      if (kDebugMode) {
        print('[RoutePassFlutter] subscription routes screen opened');
        print('[RoutePassFlutter] subscription search params=from: ${widget.state.selectedRoute.from}, to: ${widget.state.selectedRoute.to}, startLat: ${widget.state.fromPlace?.latitude}, startLng: ${widget.state.fromPlace?.longitude}, endLat: ${widget.state.toPlace?.latitude}, endLng: ${widget.state.toPlace?.longitude}, date: $targetDate, dateFrom: $dateFrom, dateTo: $dateTo, startStopId: ${widget.state.startStopId}, endStopId: ${widget.state.endStopId}');
        print('[RoutePassFlutter] screen calling getAvailableSubscriptionTripsEndpoint');
        print('[RoutePassFlutter] dateValidity: $dateValidity, origDateStr: $origDateStr, searchMode: $searchMode, compatibilityDateSent: $compatibilityDateSent, compatibilityDate: $compatibilityDate');
      }

      vm.getAvailableSubscriptionTripsEndpoint(
        startAddress: widget.state.selectedRoute.from,
        destinationAddress: widget.state.selectedRoute.to,
        startLat: widget.state.fromPlace?.latitude,
        startLng: widget.state.fromPlace?.longitude,
        endLat: widget.state.toPlace?.latitude,
        endLng: widget.state.toPlace?.longitude,
        date: targetDate,
        dateFrom: dateFrom,
        dateTo: dateTo,
        startStopId: widget.state.startStopId,
        endStopId: widget.state.endStopId,
        onFinished: (routes) {
          if (mounted) {
            setState(() {
              _fullRoutes = routes;
              _hasLoaded = true;
              if (_selectedFilter == "all") {
                _visibleRoutes = routes;
              } else {
                _visibleRoutes = routes.where((route) {
                  return route.schedules.any((time) => isTripInPeriod(time, _selectedFilter));
                }).toList();
              }
            });
          }
          if (kDebugMode) {
            print('[RoutePassFlutter] screen subscription result count=${routes.length}');
            if (routes.isEmpty) {
              print('[RoutePassFlutter] no subscription trips returned from available-trips');
            }
          }
        },
        onDebugInfo: (info) {
          if (kDebugMode) {
            print('[RoutePassDebug] endpoint: ${info['endpoint']}');
            print('[RoutePassDebug] queryParams: ${info['queryParams']}');
            print('[RoutePassDebug] status: ${info['status']}');
            print('[RoutePassDebug] statusCode: ${info['statusCode']}');
            print('[RoutePassDebug] rawKeys: ${info['rawKeys']}');
            print('[RoutePassDebug] dataType: ${info['dataType']}');
            print('[RoutePassDebug] nestedDataKeys: ${info['nestedDataKeys']}');
            print('[RoutePassDebug] parsedListSource: ${info['parsedListSource']}');
            print('[RoutePassDebug] parsedCount: ${info['parsedCount']}');
            if (info.containsKey('error')) {
              print('[RoutePassDebug] error: ${info['error']}');
            }
          }
        },
      );
    });
  }

  int? _parseTimeToMinutes(String timeStr) {
    final clean = timeStr.trim().toLowerCase();
    if (clean.isEmpty) return null;
    
    try {
      final is12Hour = clean.contains('am') || clean.contains('pm');
      if (is12Hour) {
        final isPm = clean.contains('pm');
        final timePart = clean.replaceAll(RegExp(r'[ap]m'), '').trim();
        final parts = timePart.split(':');
        if (parts.length >= 2) {
          int hour = int.parse(parts[0]);
          final minute = int.parse(parts[1]);
          if (isPm && hour < 12) {
            hour += 12;
          } else if (!isPm && hour == 12) {
            hour = 0;
          }
          return hour * 60 + minute;
        }
      } else {
        final parts = clean.split(':');
        if (parts.length >= 2) {
          final hour = int.parse(parts[0]);
          final minute = int.parse(parts[1]);
          return hour * 60 + minute;
        }
      }
    } catch (_) {}
    return null;
  }

  bool isTripInPeriod(String? startTimeStr, String period) {
    if (startTimeStr == null || startTimeStr.isEmpty) return false;
    if (period == 'all') return true;
    
    final totalMinutes = _parseTimeToMinutes(startTimeStr);
    if (totalMinutes == null) return false;

    if (period == 'earlyDay') {
      return totalMinutes >= 360 && totalMinutes <= 690;
    } else if (period == 'midday') {
      return totalMinutes > 690 && totalMinutes <= 1080;
    } else if (period == 'lateDay') {
      return totalMinutes > 1080 && totalMinutes < 1440;
    }
    return false;
  }

  void _applyFilter(String filterKey) {
    setState(() {
      _selectedFilter = filterKey;
      if (filterKey == "all") {
        _visibleRoutes = _fullRoutes;
      } else {
        _visibleRoutes = _fullRoutes.where((route) {
          return route.schedules.any((time) => isTripInPeriod(time, filterKey));
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            isRtl ? Icons.arrow_forward : Icons.arrow_back,
            color: AppTheme.primary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          translation(context)?.availableSubscriptionRoutes ?? "Available Routes",
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          // ── Horizontal Filter Pills ────────────────────────────────────────
          Container(
            color: Colors.white,
            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildFilterPill(translation(context)?.filterAll ?? "All", "all"),
                  SizedBox(width: 8.w),
                  _buildFilterPill(translation(context)?.earlyDay ?? "Early Day", "earlyDay"),
                  SizedBox(width: 8.w),
                  _buildFilterPill(translation(context)?.midday ?? "Midday", "midday"),
                  SizedBox(width: 8.w),
                  _buildFilterPill(translation(context)?.lateDay ?? "Late Day", "lateDay"),
                ],
              ),
            ),
          ),

          // ── Routes List ───────────────────────────────────────────────────
          Expanded(
            child: Consumer<ThisApplicationViewModel>(
              builder: (context, vm, child) {
                if (vm.subscriptionRoutesLoadingState.inLoading() && !_hasLoaded) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.primary,
                    ),
                  );
                }

                if (vm.subscriptionRoutesLoadingState.loadError != null && !_hasLoaded) {
                  return Center(
                    child: Text(
                      vm.subscriptionRoutesLoadingState.error ?? "Failed to fetch routes",
                      style: TextStyle(color: AppTheme.error, fontSize: 14.sp, fontWeight: FontWeight.bold),
                    ),
                  );
                }

                if (kDebugMode) {
                  print('[RoutePassUI] fullCount=${_fullRoutes.length}, visibleCount=${_visibleRoutes.length}, selectedPeriod=$_selectedFilter');
                  if (_fullRoutes.isNotEmpty) {
                    final first = _fullRoutes.first;
                    print('[RoutePassUI] First item: plannedTripId=${first.plannedTripId}, tripId=${first.tripId}, routeId=${first.routeId}, plannedDate=${first.plannedDate}, departureTime=${first.departureTime}');
                  }
                }

                return ListView(
                  padding: EdgeInsets.all(16.r),
                  children: [
                    // Highlight Banner / Title
                    Text(
                      isRtl ? "اختر خط رحلتك اليومي:" : "Choose your daily route line:",
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 12.h),

                    if (_fullRoutes.isEmpty) ...[
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 40.h),
                          child: Text(
                            isRtl ? "لا توجد رحلات اشتراك متاحة لهذا المسار." : "No subscription routes available for this path.",
                            style: TextStyle(color: AppTheme.normalGrey, fontSize: 13.sp),
                          ),
                        ),
                      ),
                    ] else if (_visibleRoutes.isEmpty) ...[
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 30.h, horizontal: 16.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isRtl 
                                    ? "لا توجد رحلات في هذه الفترة الزمنية." 
                                    : "No trips found in this time period.",
                                style: TextStyle(color: AppTheme.normalGrey, fontSize: 13.sp),
                              ),
                              SizedBox(height: 12.h),
                              ElevatedButton(
                                onPressed: () => _applyFilter("all"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                ),
                                child: Text(isRtl ? "عرض جميع الرحلات" : "Show all trips"),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      ...Iterable<int>.generate(_visibleRoutes.length).map((index) {
                        final route = _visibleRoutes[index];
                        return Padding(
                          padding: EdgeInsets.only(bottom: 16.h),
                          child: SubscriptionRouteCard(
                            index: index,
                            route: route,
                            selectionState: widget.state,
                            isHighlighted: route.id == widget.state.selectedRoute.id,
                            onTap: () {
                              setState(() {
                                widget.state.selectedRoute = route;
                                widget.state.selectedTime = route.schedules.isNotEmpty ? route.schedules[0] : '';
                                if (route.plans.isNotEmpty) {
                                  widget.state.selectedPlan = route.plans[0];
                                }
                              });

                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => SubscriptionStartOccurrenceScreen(
                                    state: widget.state,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      }).toList(),
                    ],

                    // Help/Support card
                    Container(
                      padding: EdgeInsets.all(16.r),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: AppTheme.primary.withOpacity(0.12), width: 1.w),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(8.r),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.support_agent_rounded, color: AppTheme.primary, size: 24.sp),
                          ),
                          SizedBox(width: 14.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isRtl ? "هل تحتاج لمساعدة في العثور على خط؟" : "Need help finding a route?",
                                  style: TextStyle(
                                    color: AppTheme.primary,
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 2.h),
                                Text(
                                  isRtl ? "فريق الدعم لدينا متاح 24/7 لمساعدتك." : "Our support team is available 24/7 to assist you.",
                                  style: TextStyle(
                                    color: AppTheme.normalGrey,
                                    fontSize: 11.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String displayName, String filterKey) {
    final isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () {
        _applyFilter(filterKey);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : AppTheme.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(30.r),
        ),
        child: Text(
          displayName,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.primary,
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class SubscriptionRouteCard extends StatefulWidget {
  final int index;
  final SubscriptionRoute route;
  final SubscriptionSelectionState selectionState;
  final bool isHighlighted;
  final VoidCallback onTap;

  const SubscriptionRouteCard({
    Key? key,
    required this.index,
    required this.route,
    required this.selectionState,
    required this.isHighlighted,
    required this.onTap,
  }) : super(key: key);

  @override
  State<SubscriptionRouteCard> createState() => _SubscriptionRouteCardState();
}

class _SubscriptionRouteCardState extends State<SubscriptionRouteCard> {
  static final Map<String, SubscriptionQuote> _quoteCache = {};
  SubscriptionQuote? _quote;
  SubscriptionPlan? _quotedPlan;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Stagger quote calls to avoid hammered endpoints
    Future.delayed(Duration(milliseconds: widget.index * 150), () {
      if (mounted) {
        _fetchQuote();
      }
    });
  }

  @override
  void didUpdateWidget(covariant SubscriptionRouteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route.id != widget.route.id ||
        oldWidget.selectionState.startDate != widget.selectionState.startDate ||
        oldWidget.selectionState.startStopId != widget.selectionState.startStopId ||
        oldWidget.selectionState.endStopId != widget.selectionState.endStopId) {
      _fetchQuote();
    }
  }

  Future<void> _fetchQuote() async {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    if (vm.apiToken == null || widget.route.plans.isEmpty) return;

    final plannedTripId = widget.route.plannedTripId ?? widget.route.id;
    final startStopId = widget.selectionState.startStopId ?? (widget.route.stops.isNotEmpty ? widget.route.stops.first.id : null);
    final endStopId = widget.selectionState.endStopId ?? (widget.route.stops.isNotEmpty ? widget.route.stops.last.id : null);

    if (startStopId == null || endStopId == null) return;

    final today = DateTime.now();
    DateTime apiDate = widget.selectionState.startDate;
    final todayStart = DateTime(today.year, today.month, today.day);
    final selectedStart = DateTime(apiDate.year, apiDate.month, apiDate.day);
    if (selectedStart.isBefore(todayStart)) {
      apiDate = today;
    }
    final formattedDate = "${apiDate.year}-${apiDate.month.toString().padLeft(2, '0')}-${apiDate.day.toString().padLeft(2, '0')}";

    // Prefer active plan with period_type == weekly
    SubscriptionPlan? weeklyPlan = widget.route.plans.firstWhere(
      (p) => p.periodType?.toLowerCase() == 'weekly' || p.id == 'weekly',
      orElse: () => const SubscriptionPlan(id: '', name: '', price: -1, description: ''),
    );

    List<SubscriptionPlan> plansToTry = [];
    if (weeklyPlan.price != -1) {
      plansToTry.add(weeklyPlan);
    } else {
      final sorted = List<SubscriptionPlan>.from(widget.route.plans);
      sorted.sort((a, b) => a.price.compareTo(b.price));
      plansToTry.addAll(sorted);
    }

    // Check cache first
    for (var plan in plansToTry) {
      final cacheKey = "${plannedTripId}_${plan.id}_${startStopId}_${endStopId}_$formattedDate";
      if (_quoteCache.containsKey(cacheKey)) {
        final cachedQuote = _quoteCache[cacheKey];
        if (cachedQuote != null) {
          if (mounted) {
            setState(() {
              _quote = cachedQuote;
              _quotedPlan = plan;
              _isLoading = false;
              _error = null;
            });
          }
          return;
        }
      }
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    for (var plan in plansToTry) {
      final cacheKey = "${plannedTripId}_${plan.id}_${startStopId}_${endStopId}_$formattedDate";
      try {
        final quote = await serviceLocator<AllApis>().getSubscriptionQuote(
          token: vm.apiToken!,
          planId: plan.id,
          plannedTripId: plannedTripId,
          startStopId: startStopId,
          endStopId: endStopId,
          startDate: formattedDate,
        );

        _quoteCache[cacheKey] = quote;
        if (mounted) {
          setState(() {
            _quote = quote;
            _quotedPlan = plan;
            _isLoading = false;
          });
        }
        return; // Found a successful quote, stop trying other plans
      } catch (e) {
        if (kDebugMode) {
          print('[RoutePassQuote] Quote failed for plan ${plan.id}: $e');
        }
        // If a weekly plan existed and failed, we show "السعر غير متاح" without retrying other plans
        if (weeklyPlan.price != -1) {
          if (mounted) {
            setState(() {
              _error = e.toString();
              _isLoading = false;
            });
          }
          return;
        }
        // Otherwise, continue to try the next cheapest plan
      }
    }

    // If all plans failed to quote
    if (mounted) {
      setState(() {
        _error = "All plans failed to quote";
        _isLoading = false;
      });
    }
  }

  String _getPeriodText(SubscriptionPlan plan, bool isRtl) {
    final period = (plan.periodType ?? plan.id).toLowerCase();
    if (period.contains('week')) {
      return isRtl ? "جنيه / أسبوع" : "EGP / week";
    } else if (period.contains('month')) {
      return isRtl ? "جنيه / شهر" : "EGP / month";
    } else if (period.contains('year') || period.contains('annual')) {
      return isRtl ? "جنيه / سنة" : "EGP / year";
    } else {
      return isRtl ? "جنيه / فترة" : "EGP / period";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Localizations.localeOf(context).languageCode == 'ar';
    
    // Resolve stops
    final pickupStop = widget.route.stops.firstWhere(
      (s) => s.id == widget.selectionState.startStopId,
      orElse: () => widget.route.stops.isNotEmpty ? widget.route.stops.first : const SubscriptionStop(name: '', timeOffset: '', description: ''),
    );
    final dropoffStop = widget.route.stops.firstWhere(
      (s) => s.id == widget.selectionState.endStopId,
      orElse: () => widget.route.stops.isNotEmpty ? widget.route.stops.last : const SubscriptionStop(name: '', timeOffset: '', description: ''),
    );

    // Date Header if available
    Widget? dateHeaderWidget;
    if (widget.route.plannedDate != null && widget.route.plannedDate!.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(widget.route.plannedDate!);
        final formattedDate = intl.DateFormat('EEEE, dd MMMM', Localizations.localeOf(context).languageCode)
            .format(parsedDate);
        dateHeaderWidget = Padding(
          padding: EdgeInsets.only(top: 12.h, bottom: 8.h, left: 4.w, right: 4.w),
          child: Text(
            formattedDate,
            style: AppTheme.textGreyLarge,
          ),
        );
      } catch (_) {}
    }

    // Departure Time
    final selectedTimeForRoute = (widget.route.id == widget.selectionState.selectedRoute.id && widget.route.schedules.contains(widget.selectionState.selectedTime))
        ? widget.selectionState.selectedTime 
        : (widget.route.schedules.isNotEmpty ? widget.route.schedules[0] : '');
    
    final formattedStartTime = selectedTimeForRoute.isNotEmpty
        ? Tools.formatTimeLocalized(selectedTimeForRoute, Localizations.localeOf(context).languageCode)
        : '';

    // Seats left
    final seatsRemaining = widget.route.remainingSeatsPerSchedule[selectedTimeForRoute] ?? 0;
    final seatsText = isRtl
        ? "$seatsRemaining مقاعد متبقية"
        : "$seatsRemaining seats left";

    // Quoted Price label
    String priceText = "";
    if (_isLoading) {
      priceText = "...";
    } else if (_error != null || _quote == null || _quotedPlan == null) {
      priceText = isRtl ? "السعر غير متاح" : "Price unavailable";
    } else {
      final periodText = _getPeriodText(_quotedPlan!, isRtl);
      final finalPrice = _quote!.price;
      priceText = isRtl
          ? "${finalPrice.toInt()} $periodText"
          : "$finalPrice $periodText";
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (dateHeaderWidget != null) dateHeaderWidget,
        Container(
          margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Row: Primary Route Name, Time & Round Trip Badge
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            getLocalizedValue(
                              context,
                              widget.route.primaryRouteTitle(
                                fallback: formattedStartTime,
                              ),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 15.5.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (widget.route.supportsRoundTrip) ...[
                          SizedBox(width: 8.w),
                          const RoundTripBadge(compact: true),
                        ],
                      ],
                    ),
                    if (widget.route.primaryRouteTitle().isNotEmpty &&
                        formattedStartTime.isNotEmpty) ...[
                      SizedBox(height: 6.h),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 14.sp,
                            color: AppTheme.normalGrey,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            formattedStartTime,
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: const Divider(height: 1, color: AppTheme.lightGrey),
              ),

              // Timeline Row: Pickup & Drop-off Stops
              Padding(
                padding: EdgeInsets.all(16.r),
                child: Row(
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 10.w,
                          height: 10.h,
                          decoration: const BoxDecoration(
                            color: AppTheme.colorSecondary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 2.w,
                          height: 36.h,
                          color: AppTheme.lightGrey,
                        ),
                        Container(
                          width: 10.w,
                          height: 10.h,
                          decoration: const BoxDecoration(
                            color: AppTheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(width: 14.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Tools.formatDisplayAddress(pickupStop.name, context),
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          Text(
                            Tools.formatDisplayAddress(dropoffStop.name, context),
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: const Divider(height: 1, color: AppTheme.lightGrey),
              ),

              // Footer Row: Seats, Price Badge & CTA Button
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.airline_seat_recline_normal_rounded, color: AppTheme.colorSecondary, size: 20.sp),
                        SizedBox(width: 4.w),
                        Text(
                          seatsText,
                          style: TextStyle(
                            color: AppTheme.colorSecondary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: AppTheme.primary,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(color: AppTheme.gold, width: 1.5.w),
                          ),
                          child: Text(
                            priceText,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(width: 6.w),
                        ElevatedButton(
                          onPressed: widget.onTap,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            isRtl ? "عرض الباقات" : "View Packages",
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
