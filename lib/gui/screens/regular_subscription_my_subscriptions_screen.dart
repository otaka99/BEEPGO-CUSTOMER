import 'package:flutter/material.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/gui/widgets/round_trip_badge.dart';
import 'package:beepgo_customer/gui/widgets/subscription_allowance_breakdown.dart';
import 'regular_subscription_pass_screen.dart';
import 'subscription_selection.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'pay_for_trip_screen.dart';
import 'subscription_discovery_screen.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/utils/tools.dart';

class RegularSubscriptionMySubscriptionsScreen extends StatefulWidget {
  const RegularSubscriptionMySubscriptionsScreen({
    Key? key,
  }) : super(key: key);

  @override
  State<RegularSubscriptionMySubscriptionsScreen> createState() => _RegularSubscriptionMySubscriptionsScreenState();
}

class _RegularSubscriptionMySubscriptionsScreenState extends State<RegularSubscriptionMySubscriptionsScreen> {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      vm.getMySubscriptionPassesEndpoint();
    });
  }

  void showErrorDialog(BuildContext context, String s) {
    InAppBanner.show(
      title: translation(context)?.error ?? "Error",
      message: s,
      type: InAppBannerType.error,
    );
  }

  Future<void> _handleRenewPass(BuildContext context, SubscriptionPass pass) async {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    // round trips are bought through their own checkout: pick the same route and times there
    if (pass.isRoundTrip) {
      InAppBanner.show(
        title: isAr
            ? 'لتجديد اشتراك الذهاب والعودة اختر نفس الخط والمواعيد من صفحة المسارات.'
            : 'To renew a round-trip pass, pick the same route and times from the routes page.',
        type: InAppBannerType.info,
      );
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscriptionDiscoveryScreen()));
      return;
    }
    if (pass.routeId == null || pass.planId == null) {
      showErrorDialog(context, translation(context)?.error ?? "Invalid pass details.");
      return;
    }

    bool loadingOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      ),
    );

    try {
      // the renewal starts after the current pass and is quoted on an upcoming day of the
      // same departure (the pass's own first trip has usually already run)
      final renewal = await WaitlistApi(vm.apiToken!).renewalOptions(pass.id);
      final targetPlannedTripId = renewal['planned_trip_id'].toString();
      final renewalStart = DateTime.parse(renewal['starts_at'].toString());
      final details = await serviceLocator<AllApis>().getAvailableSubscriptionTripDetails(
        vm.apiToken!,
        targetPlannedTripId,
      );
      final plans = details.plans.isNotEmpty
          ? details.plans
          : await serviceLocator<AllApis>().getSubscriptionPlans(
              vm.apiToken!,
              routeId: pass.routeId,
              plannedTripId: targetPlannedTripId,
            );
      final matchingPlan = plans.firstWhere(
        (p) => p.id == pass.planId || (pass.periodType != null && p.periodType == pass.periodType),
        orElse: () => throw Exception("Selected plan is no longer available."),
      );

      if (context.mounted) {
        Navigator.pop(context);
        loadingOpen = false;
      }

      final selectionState = SubscriptionSelectionState(
        selectedRoute: details,
        selectedTime: pass.selectedTime,
        selectedPlan: matchingPlan,
        startDate: renewalStart,
        startStopId: pass.fromStopId,
        endStopId: pass.toStopId,
      );

      final formattedDate = "${selectionState.startDate.year}-${selectionState.startDate.month.toString().padLeft(2, '0')}-${selectionState.startDate.day.toString().padLeft(2, '0')}";
      final quote = await serviceLocator<AllApis>().getSubscriptionQuote(
        token: vm.apiToken!,
        planId: matchingPlan.id,
        plannedTripId: details.plannedTripId ?? details.id,
        startStopId: pass.fromStopId!,
        endStopId: pass.toStopId!,
        startDate: formattedDate,
      );

      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PayForTripScreen(
              subscriptionState: selectionState,
              subscriptionQuote: quote,
            ),
          ),
        );
      }

    } catch (e) {
      if (context.mounted && loadingOpen) {
        Navigator.pop(context);
      }

      if (context.mounted) {
        // the server's own reason when it gave one (e.g. no upcoming trips on this time)
        final serverReason = e is WaitlistApiError ? e.message : null;
        InAppBanner.show(
          title: translation(context)?.error ?? "Error",
          message: serverReason ??
              (isAr
                  ? "عذرًا، خط الاشتراك أو الباقة لم تعد متاحة حاليًا. يرجى البحث عن اشتراك جديد."
                  : "Sorry, this subscription route or plan is no longer available. Please search for a new subscription."),
          type: InAppBannerType.error,
          duration: const Duration(seconds: 5),
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => const SubscriptionDiscoveryScreen(),
          ),
          (route) => route.isFirst,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.arrow_forward
                : Icons.arrow_back,
            color: AppTheme.primary,
          ),
          onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
        ),
        title: Text(
          translation(context)?.mySubscriptions ?? "My Subscriptions",
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, vm, child) {
          final isRtl = Localizations.localeOf(context).languageCode == 'ar';
          
          if (vm.myPassesLoadingState.inLoading()) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            );
          }

          final error = vm.myPassesLoadingState.error;
          if (error != null) {
            return RefreshIndicator(
              onRefresh: () async {
                vm.getMySubscriptionPassesEndpoint();
              },
              color: AppTheme.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  height: MediaQuery.of(context).size.height - 150.h,
                  alignment: Alignment.center,
                  padding: EdgeInsets.all(24.r),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline_rounded, size: 60.sp, color: AppTheme.error),
                      SizedBox(height: 16.h),
                      Text(
                        error,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.error, fontSize: 14.sp, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        isRtl ? "اسحب للأسفل لإعادة المحاولة" : "Pull down to retry",
                        style: TextStyle(color: AppTheme.normalGrey, fontSize: 11.sp),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final activePasses = vm.mySubscriptionPasses
              .where((pass) => pass.isPaidAndActive)
              .toList();

          final otherPasses = vm.mySubscriptionPasses
              .where((pass) => !pass.isPaidAndActive)
              .toList();

          final bool hasNoData = vm.mySubscriptionPasses.isEmpty;

          if (hasNoData) {
            return RefreshIndicator(
              onRefresh: () async {
                vm.getMySubscriptionPassesEndpoint();
              },
              color: AppTheme.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  height: MediaQuery.of(context).size.height - 150.h,
                  alignment: Alignment.center,
                  child: Padding(
                    padding: EdgeInsets.all(24.r),
                    child: Text(
                      "لا توجد اشتراكات حالية",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          // Build active cards
          final List<Widget> activeWidgets = [];
          if (activePasses.isNotEmpty) {
            for (var pass in activePasses) {
              activeWidgets.add(_buildActivePassCard(context, vm, pass, isRtl));
              activeWidgets.add(SizedBox(height: 16.h));
            }
          }

          return RefreshIndicator(
            onRefresh: () async {
              vm.getMySubscriptionPassesEndpoint();
            },
            color: AppTheme.primary,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(16.r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...activeWidgets,
                  
                  if (otherPasses.isNotEmpty) ...[
                    SizedBox(height: 12.h),
                    Text(
                      isRtl ? "اشتراكات أخرى" : "Other Subscriptions",
                      style: TextStyle(
                        color: AppTheme.darkGrey,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    ...otherPasses.map((pass) {
                      final isExpired = pass.status.toLowerCase() == 'expired';
                      final isPendingPayment = pass.isPendingPayment;
                      
                      Color statusColor = Colors.blue;
                      String statusBadgeText = pass.status.toUpperCase();
                      if (isExpired) {
                        statusColor = AppTheme.error;
                      } else if (isPendingPayment) {
                        statusColor = Colors.orange;
                        statusBadgeText =
                            translation(context)?.pendingPayment ??
                                'Pending payment';
                      }
                      
                      String footerText = "";
                      if (isExpired) {
                        footerText = isRtl ? "انتهى في ${pass.expiryDate ?? pass.startDate}" : "Expired on ${pass.expiryDate ?? pass.startDate}";
                      } else {
                        footerText = isRtl ? "يبدأ في ${pass.startDate}" : "Starts on ${pass.startDate}";
                      }
                      
                      // type and time only (price and payment state are not shown to the customer)
                      String detailsText = pass.getLocalizedPlanName(isRtl ? 'ar' : 'en');
                      if (pass.selectedTime.isNotEmpty) {
                        detailsText += " • ${Tools.formatEstimatedTime(Tools.formatTimeLocalized(pass.selectedTime, Localizations.localeOf(context).languageCode))}";
                      }

                      return Padding(
                        padding: EdgeInsets.only(bottom: 12.h),
                        child: _buildPastSubscriptionCard(
                          route: getLocalizedValue(
                            context,
                            pass.primaryRouteTitle(
                              fallback: "${pass.fromStop} ${isRtl ? '←' : '→'} ${pass.toStop}",
                            ),
                          ),
                          details: detailsText,
                          isRoundTrip: pass.isRoundTrip,
                          // cash subscriptions waiting for payment read "pending payment"
                          statusText: isPendingPayment ? statusBadgeText : _statusLabel(pass.status, isRtl),
                          statusColor: statusColor,
                          footerText: footerText,
                          actionText: (isExpired && _renewEnabled) ? (isRtl ? "إعادة تفعيل" : "Reactivate") : (isRtl ? "عرض التفاصيل" : "View Details"),
                          onAction: () {
                            if (isExpired && _renewEnabled) {
                              _handleRenewPass(context, pass);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => RegularSubscriptionPassScreen(pass: pass),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ],

                  SizedBox(height: 30.h),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Renewal is not working end to end yet: its button is hidden, the flow (_handleRenewPass) is kept.
  static const bool _renewEnabled = false;

  void _openDetails(BuildContext context, SubscriptionPass pass) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => RegularSubscriptionPassScreen(pass: pass)),
    );
  }

  /// Active pass: route, type, time, stops and ride balance only; everything else is in the details.
  Widget _buildActivePassCard(BuildContext context, ThisApplicationViewModel vm, SubscriptionPass pass, bool isRtl) {
    final String formattedStartTime = pass.selectedTime.isNotEmpty
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(pass.selectedTime, Localizations.localeOf(context).languageCode))
        : '';
    final String typeLabel = pass.getLocalizedPlanName(isRtl ? 'ar' : 'en');

    Widget stopRow(String name, String caption, {required bool filled}) => Row(
          children: [
            Container(
              width: 12.r,
              height: 12.r,
              decoration: BoxDecoration(
                color: filled ? AppTheme.primary : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primary, width: 2),
              ),
            ),
            SizedBox(width: 10.w),
            Text(caption, style: TextStyle(color: AppTheme.normalGrey, fontSize: 12.sp, fontWeight: FontWeight.w600)),
            SizedBox(width: 6.w),
            Expanded(
              child: Text(
                Tools.formatDisplayAddress(name, context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppTheme.primary, fontSize: 15.sp, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );

    return GestureDetector(
      onTap: () => _openDetails(context, pass),
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 4.h),
        padding: EdgeInsets.all(18.r),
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
            // Route title + subscription type (weekly / monthly) instead of the price
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    getLocalizedValue(
                      context,
                      pass.primaryRouteTitle(
                        fallback: "${pass.fromStop} ${isRtl ? '←' : '→'} ${pass.toStop}",
                      ),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppTheme.primary, fontSize: 18.sp, fontWeight: FontWeight.w800),
                  ),
                ),
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    typeLabel,
                    style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (formattedStartTime.isNotEmpty || pass.isRoundTrip) ...[
              SizedBox(height: 10.h),
              Wrap(
                spacing: 10.w,
                runSpacing: 6.h,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (formattedStartTime.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 16.sp, color: AppTheme.primary),
                        SizedBox(width: 4.w),
                        Text(
                          formattedStartTime,
                          style: TextStyle(color: AppTheme.primary, fontSize: 14.sp, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  RoundTripBadge(compact: true, oneWay: !pass.isRoundTrip),
                ],
              ),
            ],

            // Pickup and drop-off only (no route line underneath)
            if (pass.fromStop.isNotEmpty || pass.toStop.isNotEmpty) ...[
              SizedBox(height: 16.h),
              if (pass.fromStop.isNotEmpty) stopRow(pass.fromStop, isRtl ? 'من' : 'From', filled: true),
              if (pass.fromStop.isNotEmpty && pass.toStop.isNotEmpty)
                Padding(
                  padding: EdgeInsetsDirectional.only(start: 5.r),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(width: 2, height: 18.h, color: AppTheme.lightGrey),
                  ),
                ),
              if (pass.toStop.isNotEmpty) stopRow(pass.toStop, isRtl ? 'إلى' : 'To', filled: false),
            ],

            SizedBox(height: 16.h),
            SubscriptionAllowanceSummaryPanel(pass: pass),
            SizedBox(height: 16.h),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _openDetails(context, pass),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      foregroundColor: Colors.white,
                      minimumSize: Size(double.infinity, 46.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      elevation: 0,
                    ),
                    child: Text(
                      isRtl ? "عرض التفاصيل" : "View Details",
                      style: TextStyle(color: Colors.white, fontSize: 14.sp, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                if (_renewEnabled) ...[
                  SizedBox(width: 12.w),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _handleRenewPass(context, pass),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppTheme.gold),
                        minimumSize: Size(double.infinity, 46.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                      child: Text(
                        translation(context)?.renew ?? "Renew",
                        style: TextStyle(color: AppTheme.primary, fontSize: 14.sp, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status, bool isRtl) {
    switch (status.toLowerCase()) {
      case 'expired':
        return isRtl ? 'منتهي' : 'Expired';
      case 'cancelled':
        return isRtl ? 'ملغي' : 'Cancelled';
      case 'pending':
      case 'unpaid':
        return isRtl ? 'بانتظار الدفع' : 'Awaiting payment';
      default:
        return status;
    }
  }


  Widget _buildPastSubscriptionCard({
    required String route,
    required String details,
    bool isRoundTrip = false,
    required String statusText,
    required Color statusColor,
    required String footerText,
    required String actionText,
    required VoidCallback onAction,
  }) {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  route,
                  style: TextStyle(color: AppTheme.darkGrey, fontSize: 14.sp, fontWeight: FontWeight.bold),
                ),
              ),
              RoundTripBadge(compact: true, oneWay: !isRoundTrip),
              SizedBox(width: 6.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(color: statusColor, fontSize: 9.sp, fontWeight: FontWeight.bold),
                ),
              )
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            details,
            style: TextStyle(color: AppTheme.normalGrey, fontSize: 11.sp),
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(
                footerText,
                style: TextStyle(color: AppTheme.normalGrey, fontSize: 10.sp),
              )),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 30)),
                child: Text(
                  actionText,
                  style: TextStyle(color: AppTheme.gold, fontSize: 12.sp, fontWeight: FontWeight.bold),
                ),
              )
            ],
          )
        ],
      ),
    );
  }
}
