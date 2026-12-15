import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_departure_screen_widgets.dart';
import 'subscription_selection.dart';
import 'pay_for_trip_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    final route = widget.state.selectedRoute;
    final isAr = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Column(
        children: [
          BeepGoDepartureHeader(
            title: isAr ? "اختر باقة الاشتراك" : "Choose Your Plan",
            subtitle: isAr ? "اختر مدة الاشتراك المناسبة لك" : "Pick the subscription period that suits you",
            currentStep: 4,
            totalSteps: 4,
            roundTrip: false,
            roundTripSupported: false,
            onModeChanged: (_) {},
            showModeSelector: false,
          ),
          Expanded(
            child: SingleChildScrollView(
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
                        SizedBox(height: 6.h),
                        RoundTripBadge(compact: true, oneWay: !route.supportsRoundTrip),
                      ],
                    ),
                  ),
                ],
              ),
            ),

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

                    final isCardLoading = _quotesLoadingByPlanId[plan.id] ?? false;
                    final cardQuote = _quotesByPlanId[plan.id];
                    final cardError = _quotesErrorByPlanId[plan.id];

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
                        padding: EdgeInsets.all(18.r),
                        decoration: BoxDecoration(
                          color: isPlanSelected ? AppTheme.primary : Colors.white,
                          borderRadius: BorderRadius.circular(18.r),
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
                        // name on top; the price sits on its own line below it (not next to the name).
                        // The route's trip type and the plan type are not repeated here.
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 22.r,
                                  height: 22.r,
                                  decoration: BoxDecoration(
                                    color: isPlanSelected ? Colors.white : Colors.transparent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isPlanSelected ? Colors.white : AppTheme.normalGrey,
                                      width: 2.w,
                                    ),
                                  ),
                                  child: isPlanSelected
                                      ? Icon(Icons.check_rounded, color: AppTheme.primary, size: 14.sp)
                                      : null,
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Text(
                                    displayName,
                                    style: TextStyle(
                                      color: isPlanSelected ? Colors.white : AppTheme.darkGrey,
                                      fontSize: 17.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (isMonthly)
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                    decoration: BoxDecoration(
                                      color: AppTheme.gold,
                                      borderRadius: BorderRadius.circular(20.r),
                                    ),
                                    child: Text(
                                      translation(context)?.bestOffer ?? (isAr ? "توفير أكبر" : "Best Offer"),
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: 14.h),
                            Container(
                              height: 1,
                              color: isPlanSelected ? Colors.white.withOpacity(0.14) : const Color(0xFFEEF2F6),
                            ),
                            SizedBox(height: 12.h),
                            if (isCardLoading)
                              Row(
                                children: [
                                  SizedBox(
                                    width: 16.r,
                                    height: 16.r,
                                    child: CircularProgressIndicator(
                                      color: isPlanSelected ? Colors.white : AppTheme.primary,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  SizedBox(width: 10.w),
                                  Text(
                                    isAr ? "جاري احتساب السعر" : "Calculating price",
                                    style: TextStyle(
                                      fontSize: 12.5.sp,
                                      color: isPlanSelected ? Colors.white70 : AppTheme.normalGrey,
                                    ),
                                  ),
                                ],
                              )
                            else if (cardQuote != null && finalVal != null && subtotalVal != null)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isAr ? "السعر" : "Price",
                                          style: TextStyle(
                                            fontSize: 12.sp,
                                            color: isPlanSelected ? Colors.white70 : AppTheme.normalGrey,
                                          ),
                                        ),
                                        SizedBox(height: 2.h),
                                        Text(
                                          _formatCurrency(finalVal, isAr),
                                          style: TextStyle(
                                            fontSize: 20.sp,
                                            fontWeight: FontWeight.w800,
                                            color: isPlanSelected ? AppTheme.gold : AppTheme.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (discountPct > 0)
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          _formatCurrency(subtotalVal, isAr),
                                          style: TextStyle(
                                            fontSize: 12.5.sp,
                                            color: isPlanSelected ? Colors.white60 : AppTheme.normalGrey,
                                            decoration: TextDecoration.lineThrough,
                                            decorationColor: isPlanSelected ? Colors.white60 : AppTheme.normalGrey,
                                          ),
                                        ),
                                        SizedBox(height: 4.h),
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                                          decoration: BoxDecoration(
                                            color: isPlanSelected
                                                ? Colors.white.withOpacity(0.14)
                                                : const Color(0xFFE8F5EE),
                                            borderRadius: BorderRadius.circular(20.r),
                                          ),
                                          child: Text(
                                            isAr
                                                ? "خصم ${_formatAmount(discountPct)}%"
                                                : "${_formatAmount(discountPct)}% off",
                                            style: TextStyle(
                                              fontSize: 11.5.sp,
                                              fontWeight: FontWeight.w700,
                                              color: isPlanSelected ? Colors.white : const Color(0xFF15803D),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              )
                            else if (cardError != null)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isAr
                                          ? "تعذر احتساب السعر الآن. حاول مرة أخرى."
                                          : "Price is unavailable right now. Try again.",
                                      style: TextStyle(
                                        color: isPlanSelected ? Colors.white : AppTheme.error,
                                        fontSize: 12.sp,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _calculateAllQuotes,
                                    child: Padding(
                                      padding: EdgeInsets.all(4.r),
                                      child: Icon(
                                        Icons.refresh_rounded,
                                        color: isPlanSelected ? Colors.white : AppTheme.error,
                                        size: 20.sp,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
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
                                  builder: (context) => PayForTripScreen(
                                    subscriptionState: widget.state,
                                    subscriptionQuote: selectedQuote,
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
          ),
        ],
      ),
    );
  }
}
