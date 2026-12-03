import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'subscription_selection.dart';
import 'regular_subscription_confirm_screen.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/connection/all_apis.dart';

class RegularSubscriptionDetailsScreen extends StatefulWidget {
  final SubscriptionSelectionState state;

  const RegularSubscriptionDetailsScreen({
    Key? key,
    required this.state,
  }) : super(key: key);

  @override
  State<RegularSubscriptionDetailsScreen> createState() => _RegularSubscriptionDetailsScreenState();
}

class _RegularSubscriptionDetailsScreenState extends State<RegularSubscriptionDetailsScreen> {
  late String _selectedTime;
  late SubscriptionPlan _selectedPlan;

  final Map<String, SubscriptionQuote> _quotesByPlanId = {};
  final Map<String, bool> _quotesLoadingByPlanId = {};
  final Map<String, String?> _quotesErrorByPlanId = {};

  String _formatAmount(double val) {
    if ((val - val.roundToDouble()).abs() < 0.005) {
      return val.round().toString();
    }
    return val.toStringAsFixed(2);
  }

  String _formatCurrency(double val, bool isAr) {
    final formatted = _formatAmount(val);
    return isAr ? '$formatted ج.م' : 'EGP $formatted';
  }

  List<SubscriptionPlan> _resolveRoutePlans(ThisApplicationViewModel vm) {
    final routePlans = widget.state.selectedRoute.plans
        .where((p) => p.isSupportedPeriod)
        .toList();
    if (routePlans.isNotEmpty) {
      routePlans.sort((a, b) => (a.isWeekly ? 0 : 1).compareTo(b.isWeekly ? 0 : 1));
      return routePlans;
    }
    final vmPlans = vm.subscriptionPlans
        .where((p) => p.isSupportedPeriod)
        .toList();
    vmPlans.sort((a, b) => (a.isWeekly ? 0 : 1).compareTo(b.isWeekly ? 0 : 1));
    return vmPlans;
  }

  @override
  void initState() {
    super.initState();
    _selectedTime = widget.state.selectedTime;
    final initialPlans = widget.state.selectedRoute.plans
        .where((p) => p.isSupportedPeriod)
        .toList();
    if (initialPlans.isNotEmpty) {
      _selectedPlan = initialPlans.firstWhere(
        (p) => p.id == widget.state.selectedPlan.id || p.periodType == widget.state.selectedPlan.periodType,
        orElse: () => initialPlans.first,
      );
      widget.state.selectedPlan = _selectedPlan;
    } else {
      _selectedPlan = widget.state.selectedPlan;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      vm.subscriptionQuote = null;
      final plannedTripId = widget.state.selectedOccurrence?.plannedTripId.toString() ??
          widget.state.selectedRoute.plannedTripId ??
          widget.state.selectedRoute.id;
      if (widget.state.selectedRoute.plans.isEmpty) {
        vm.getSubscriptionPlansEndpoint(
          routeId: widget.state.selectedRoute.routeId,
          plannedTripId: plannedTripId,
        );
      }
      _calculateAllQuotes();
    });
  }

  void _calculateQuote() {
    _calculateAllQuotes();
  }

  void _calculateAllQuotes() {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final token = vm.apiToken;
    if (token == null) return;

    final plannedTripId = widget.state.selectedOccurrence?.plannedTripId.toString() ??
        widget.state.selectedRoute.plannedTripId ??
        widget.state.selectedRoute.id;
    final startStopId = widget.state.startStopId ??
        (widget.state.selectedRoute.stops.isNotEmpty ? widget.state.selectedRoute.stops.first.id : null);
    final endStopId = widget.state.endStopId ??
        (widget.state.selectedRoute.stops.isNotEmpty ? widget.state.selectedRoute.stops.last.id : null);

    if (startStopId == null || endStopId == null) {
      return;
    }

    final formattedDate =
        "${widget.state.startDate.year}-${widget.state.startDate.month.toString().padLeft(2, '0')}-${widget.state.startDate.day.toString().padLeft(2, '0')}";

    final plansList = _resolveRoutePlans(vm);

    for (final plan in plansList) {
      final pid = plan.id;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _quotesLoadingByPlanId[pid] = true;
          _quotesErrorByPlanId[pid] = null;
        });
      });

      AllApis()
          .getSubscriptionQuote(
        token: token,
        planId: pid,
        plannedTripId: plannedTripId,
        startStopId: startStopId,
        endStopId: endStopId,
        startDate: formattedDate,
      )
          .then((quote) {
        if (!mounted) return;
        setState(() {
          _quotesByPlanId[pid] = quote;
          _quotesLoadingByPlanId[pid] = false;

          if (_selectedPlan.id == pid || _selectedPlan.periodType == plan.periodType) {
            vm.subscriptionQuote = quote;
            vm.notifyListeners();
          }
        });
      }).catchError((err) {
        if (!mounted) return;
        setState(() {
          _quotesLoadingByPlanId[pid] = false;
          _quotesErrorByPlanId[pid] = err.toString().replaceAll('Exception: ', '');
        });
      });
    }
  }

  Widget _buildPlanBadge(String text, bool isPlanSelected, {bool isDiscount = false}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: isDiscount
            ? (isPlanSelected ? AppTheme.gold : AppTheme.gold.withOpacity(0.15))
            : (isPlanSelected ? Colors.white24 : AppTheme.primary.withOpacity(0.08)),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isPlanSelected ? Colors.white : (isDiscount ? AppTheme.gold : AppTheme.primary),
          fontSize: 10.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildBreakdownMetric({
    required String label,
    required String value,
    required bool isSelected,
    bool isHighlight = false,
    bool isStrikethrough = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white70 : AppTheme.normalGrey,
            fontSize: 10.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          value,
          style: TextStyle(
            color: isHighlight
                ? AppTheme.gold
                : (isSelected ? Colors.white : AppTheme.darkGrey),
            fontSize: isHighlight ? 14.sp : 12.sp,
            fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w700,
            decoration: isStrikethrough ? TextDecoration.lineThrough : null,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.state.selectedRoute;
    final isAr = Directionality.of(context) == TextDirection.rtl;
    final remainingSeats = widget.state.selectedOccurrence?.availableSeats ??
        route.remainingSeatsPerSchedule[_selectedTime] ??
        (route.totalSeats > 0 ? route.totalSeats : 12);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            isAr ? Icons.arrow_forward : Icons.arrow_back,
            color: AppTheme.primary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          translation(context)?.customizeSubscription ?? (isAr ? "تفاصيل الاشتراك" : "Customize Subscription"),
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Route Header summary ──────────────────────────────────────────
            Container(
              margin: EdgeInsets.all(16.r),
              padding: EdgeInsets.all(16.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.015),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(Icons.directions_bus_rounded, color: AppTheme.primary, size: 24.sp),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          translation(context)?.selectedLinePath ?? (isAr ? "المسار المحدد" : "Selected Line Path"),
                          style: TextStyle(
                            color: AppTheme.normalGrey,
                            fontSize: 11.sp,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          route.primaryRouteTitle().isNotEmpty
                              ? getLocalizedValue(context, route.primaryRouteTitle())
                              : "${getLocalizedValue(context, route.from)} ${isAr ? '←' : '→'} ${getLocalizedValue(context, route.to)}",
                          style: TextStyle(
                            color: AppTheme.darkGrey,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (route.primaryRouteTitle().isNotEmpty &&
                            route.from.isNotEmpty &&
                            route.to.isNotEmpty) ...[
                          SizedBox(height: 3.h),
                          Text(
                            "${getLocalizedValue(context, route.from)} ${isAr ? '←' : '→'} ${getLocalizedValue(context, route.to)}",
                            style: TextStyle(
                              color: AppTheme.normalGrey,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        if (route.supportsRoundTrip) ...[
                          SizedBox(height: 6.h),
                          const RoundTripBadge(compact: true),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Stops Timeline Section ────────────────────────────────────────
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              child: Row(
                children: [
                  Icon(Icons.timeline_rounded, color: AppTheme.primary, size: 20.sp),
                  SizedBox(width: 8.w),
                  Text(
                    translation(context)?.stopsTimeline ?? (isAr ? "محطات المسار" : "Stops Timeline"),
                    style: TextStyle(
                      color: AppTheme.darkGrey,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),

            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              padding: EdgeInsets.all(16.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.015),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: route.stops.length,
                itemBuilder: (context, index) {
                  final stop = route.stops[index];
                  final isFirst = index == 0;
                  final isLast = index == route.stops.length - 1;
                  final isStart = widget.state.startStopId != null ? stop.id == widget.state.startStopId : isFirst;
                  final isEnd = widget.state.endStopId != null ? stop.id == widget.state.endStopId : isLast;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 14.w,
                            height: 14.h,
                            decoration: BoxDecoration(
                              color: isStart
                                  ? AppTheme.primary
                                  : (isEnd ? AppTheme.gold : Colors.white),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isEnd ? AppTheme.gold : AppTheme.primary,
                                width: 2.w,
                              ),
                            ),
                          ),
                          if (!isLast)
                            Container(
                              width: 2.w,
                              height: 35.h,
                              color: AppTheme.lightGrey,
                            ),
                        ],
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    stop.name,
                                    style: TextStyle(
                                      color: AppTheme.darkGrey,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (stop.timeOffset.isNotEmpty)
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primary.withOpacity(0.06),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    child: Text(
                                      Tools.formatEstimatedTime(getLocalizedValue(context, stop.timeOffset)),
                                      style: TextStyle(
                                        color: AppTheme.primary,
                                        fontSize: 10.sp,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (stop.description.isNotEmpty) ...[
                              SizedBox(height: 2.h),
                              Text(
                                getLocalizedValue(context, stop.description),
                                style: TextStyle(
                                  color: AppTheme.normalGrey,
                                  fontSize: 11.sp,
                                ),
                              ),
                            ],
                            SizedBox(height: 12.h),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // ── Schedule Selector Section ─────────────────────────────────────
            if (route.schedules.isNotEmpty) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      translation(context)?.chooseDepartureTime ?? (isAr ? "موعد التحرك" : "Choose Departure Time"),
                      style: TextStyle(
                        color: AppTheme.darkGrey,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: remainingSeats <= 3 ? AppTheme.error.withOpacity(0.12) : AppTheme.success.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        isAr ? "● متبقي $remainingSeats مقاعد" : "● $remainingSeats seats remaining",
                        style: TextStyle(
                          color: remainingSeats <= 3 ? AppTheme.error : AppTheme.success,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: route.schedules.map((time) {
                    final isTimeSelected = _selectedTime == time;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedTime = time;
                            widget.state.selectedTime = time;
                          });
                          _calculateQuote();
                        },
                        child: Container(
                          margin: EdgeInsets.symmetric(horizontal: 4.w),
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12.r),
                            border: isTimeSelected
                                ? Border.all(color: AppTheme.gold, width: 2.w)
                                : Border.all(color: AppTheme.lightGrey, width: 1.w),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                color: isTimeSelected ? AppTheme.gold : AppTheme.normalGrey,
                                size: 18.sp,
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                time,
                                style: TextStyle(
                                  color: isTimeSelected ? AppTheme.gold : AppTheme.darkGrey,
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],

            // ── Plans Selector Section ────────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 12.h),
              child: Text(
                translation(context)?.selectPlan ?? (isAr ? "اختر نوع الاشتراك (أسبوعي / شهري)" : "Select Subscription Type"),
                style: TextStyle(
                  color: AppTheme.darkGrey,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            Consumer<ThisApplicationViewModel>(
              builder: (context, vm, child) {
                if (vm.subscriptionPlansLoadingState.inLoading() && route.plans.isEmpty) {
                  return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
                }

                final plansList = _resolveRoutePlans(vm);

                if (route.availableForSubscription == false || plansList.isEmpty) {
                  return Container(
                    margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    padding: EdgeInsets.all(20.r),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: AppTheme.lightGrey),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.info_outline_rounded, color: AppTheme.normalGrey, size: 36.sp),
                        SizedBox(height: 10.h),
                        Text(
                          isAr
                              ? "الاشتراكات غير متاحة لهذا المسار حالياً"
                              : "Subscriptions are not available for this route currently",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.darkGrey,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final containsSelected = plansList.any(
                  (p) => p.id == _selectedPlan.id || p.periodType == _selectedPlan.periodType,
                );
                if (!containsSelected) {
                  final firstPlan = plansList.first;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() {
                        _selectedPlan = firstPlan;
                        widget.state.selectedPlan = firstPlan;
                      });
                      _calculateAllQuotes();
                    }
                  });
                } else {
                  final hasKickedOff = plansList.every(
                    (p) => _quotesLoadingByPlanId.containsKey(p.id) || _quotesByPlanId.containsKey(p.id),
                  );
                  if (!hasKickedOff) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _calculateAllQuotes();
                      }
                    });
                  }
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  itemCount: plansList.length,
                  itemBuilder: (context, index) {
                    final plan = plansList[index];
                    final isPlanSelected = _selectedPlan.id == plan.id ||
                        (plan.periodType != null && _selectedPlan.periodType == plan.periodType);
                    final isMonthly = plan.isMonthly;
                    final displayName = plan.localizedName(isAr);
                    final typeLabel = plan.localizedTypeLabel(isAr);

                    final isCardLoading = _quotesLoadingByPlanId[plan.id] ?? false;
                    final cardQuote = _quotesByPlanId[plan.id];
                    final cardError = _quotesErrorByPlanId[plan.id];

                    final int ridesCount = cardQuote?.ridesLimit ?? plan.effectiveRidesLimit;
                    final int durationDays = plan.effectiveDurationDays;
                    final double discountPct = cardQuote?.discountPercent ?? plan.discountPercent ?? 0.0;
                    final double? subtotalVal = cardQuote != null
                        ? (cardQuote.subtotalPrice ?? cardQuote.subtotal)
                        : null;
                    final double? finalVal = cardQuote != null
                        ? (cardQuote.totalPrice ?? cardQuote.price)
                        : null;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedPlan = plan;
                          widget.state.selectedPlan = plan;
                        });
                        final quote = _quotesByPlanId[plan.id];
                        if (quote != null) {
                          vm.subscriptionQuote = quote;
                        } else {
                          vm.subscriptionQuote = null;
                          _calculateAllQuotes();
                        }
                        vm.notifyListeners();
                      },
                      child: Container(
                        margin: EdgeInsets.only(bottom: 14.h),
                        padding: EdgeInsets.all(16.r),
                        decoration: BoxDecoration(
                          color: isPlanSelected ? AppTheme.primary : Colors.white,
                          borderRadius: BorderRadius.circular(16.r),
                          border: isPlanSelected
                              ? Border.all(color: AppTheme.gold, width: 2.w)
                              : Border.all(color: AppTheme.lightGrey, width: 1.w),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 22.w,
                                  height: 22.h,
                                  margin: EdgeInsets.only(top: 2.h),
                                  decoration: BoxDecoration(
                                    color: isPlanSelected ? AppTheme.gold : Colors.transparent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isPlanSelected ? AppTheme.gold : AppTheme.normalGrey,
                                      width: 2.w,
                                    ),
                                  ),
                                  child: isPlanSelected
                                      ? Icon(Icons.check, color: Colors.white, size: 13.sp)
                                      : null,
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              displayName,
                                              style: TextStyle(
                                                color: isPlanSelected ? Colors.white : AppTheme.darkGrey,
                                                fontSize: 15.sp,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          if (isMonthly) ...[
                                            SizedBox(width: 8.w),
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                              decoration: BoxDecoration(
                                                color: AppTheme.gold,
                                                borderRadius: BorderRadius.circular(8.r),
                                              ),
                                              child: Text(
                                                translation(context)?.bestOffer ?? (isAr ? "توفير أكبر" : "Best Offer"),
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9.sp,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        plan.localizedDescription(isAr),
                                        style: TextStyle(
                                          color: isPlanSelected ? Colors.white70 : AppTheme.normalGrey,
                                          fontSize: 11.5.sp,
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.only(top: 8.h),
                                        child: Wrap(
                                          spacing: 6.w,
                                          runSpacing: 4.h,
                                          children: [
                                            if (route.supportsRoundTrip)
                                              RoundTripBadge(
                                                compact: true,
                                                inverted: isPlanSelected,
                                              ),
                                            _buildPlanBadge(
                                              isAr ? "نوع الاشتراك: $typeLabel" : "Type: $typeLabel",
                                              isPlanSelected,
                                            ),
                                            _buildPlanBadge(
                                              isAr ? "عدد الرحلات: $ridesCount" : "$ridesCount Rides",
                                              isPlanSelected,
                                            ),
                                            _buildPlanBadge(
                                              isAr ? "الصلاحية: $durationDays يوم" : "Valid $durationDays days",
                                              isPlanSelected,
                                            ),
                                            _buildPlanBadge(
                                              isAr
                                                  ? "خصم ${_formatAmount(discountPct)}%"
                                                  : "${_formatAmount(discountPct)}% Discount",
                                              isPlanSelected,
                                              isDiscount: discountPct > 0,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                if (isCardLoading)
                                  SizedBox(
                                    width: 20.w,
                                    height: 20.h,
                                    child: CircularProgressIndicator(
                                      color: isPlanSelected ? Colors.white : AppTheme.primary,
                                      strokeWidth: 2,
                                    ),
                                  )
                                else if (cardError != null)
                                  IconButton(
                                    onPressed: _calculateAllQuotes,
                                    icon: Icon(
                                      Icons.refresh_rounded,
                                      color: isPlanSelected ? Colors.white : AppTheme.error,
                                      size: 20.sp,
                                    ),
                                    tooltip: isAr ? "إعادة احتساب السعر" : "Retry Quote",
                                  )
                                else if (finalVal != null)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (subtotalVal != null && discountPct > 0 && subtotalVal > finalVal)
                                        Text(
                                          _formatCurrency(subtotalVal, isAr),
                                          style: TextStyle(
                                            color: isPlanSelected ? Colors.white60 : AppTheme.normalGrey,
                                            fontSize: 11.sp,
                                            decoration: TextDecoration.lineThrough,
                                          ),
                                        ),
                                      Text(
                                        _formatCurrency(finalVal, isAr),
                                        style: TextStyle(
                                          color: isPlanSelected ? AppTheme.gold : AppTheme.primary,
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),

                            // Authoritative Price Breakdown Box
                            if (cardQuote != null && finalVal != null && subtotalVal != null) ...[
                              SizedBox(height: 12.h),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                                decoration: BoxDecoration(
                                  color: isPlanSelected
                                      ? Colors.white.withOpacity(0.1)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(
                                    color: isPlanSelected
                                        ? Colors.white.withOpacity(0.15)
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildBreakdownMetric(
                                      label: isAr ? "السعر قبل الخصم" : "Original Price",
                                      value: _formatCurrency(subtotalVal, isAr),
                                      isSelected: isPlanSelected,
                                      isStrikethrough: discountPct > 0,
                                    ),
                                    _buildBreakdownMetric(
                                      label: isAr ? "نسبة الخصم" : "Discount %",
                                      value: "${_formatAmount(discountPct)}%",
                                      isSelected: isPlanSelected,
                                    ),
                                    _buildBreakdownMetric(
                                      label: isAr ? "السعر النهائي" : "Final Price",
                                      value: _formatCurrency(finalVal, isAr),
                                      isSelected: isPlanSelected,
                                      isHighlight: true,
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (cardError != null) ...[
                              SizedBox(height: 8.h),
                              Text(
                                isAr
                                    ? "تعذر احتساب السعر لهذا المقطع: $cardError"
                                    : "Could not calculate price: $cardError",
                                style: TextStyle(
                                  color: isPlanSelected ? Colors.amberAccent : AppTheme.error,
                                  fontSize: 11.sp,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),

            Consumer<ThisApplicationViewModel>(
              builder: (context, vm, child) {
                final selectedQuote = _quotesByPlanId[_selectedPlan.id] ?? vm.subscriptionQuote;
                final isQuoteLoading = (_quotesLoadingByPlanId[_selectedPlan.id] ?? false) ||
                    vm.subscriptionQuoteLoadingState.inLoading();
                final quoteError = _quotesErrorByPlanId[_selectedPlan.id];

                final isContinueEnabled = !isQuoteLoading &&
                    selectedQuote != null &&
                    selectedQuote.success == true &&
                    selectedQuote.price > 0 &&
                    quoteError == null;

                return Padding(
                  padding: EdgeInsets.all(16.r),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52.h,
                    child: ElevatedButton(
                      onPressed: isContinueEnabled
                          ? () {
                              vm.subscriptionQuote = selectedQuote;
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => RegularSubscriptionConfirmScreen(
                                    state: widget.state,
                                  ),
                                ),
                              );
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isContinueEnabled ? AppTheme.gold : AppTheme.lightGrey,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isQuoteLoading) ...[
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            ),
                            SizedBox(width: 10.w),
                          ],
                          Text(
                            isQuoteLoading
                                ? (isAr ? "جاري احتساب السعر..." : "Calculating Quote...")
                                : (quoteError != null
                                    ? (isAr ? "خطأ في احتساب السعر" : "Quote Error")
                                    : (translation(context)?.continueText ?? (isAr ? "متابعة" : "Continue"))),
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (!isQuoteLoading) ...[
                            SizedBox(width: 8.w),
                            Icon(
                              isAr ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                              size: 18.sp,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            SizedBox(height: 30.h),
          ],
        ),
      ),
    );
  }
}
