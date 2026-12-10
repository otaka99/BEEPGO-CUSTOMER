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
              .where((pass) => pass.status.toLowerCase() == 'active')
              .toList();

          final otherPasses = vm.mySubscriptionPasses
              .where((pass) => pass.status.toLowerCase() != 'active')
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
                      final isUnpaid = pass.status.toLowerCase() == 'unpaid';
                      
                      Color statusColor = Colors.blue;
                      if (isExpired) {
                        statusColor = AppTheme.error;
                      } else if (isUnpaid) {
                        statusColor = Colors.orange;
                      }
                      
                      String footerText = "";
                      if (isExpired) {
                        footerText = isRtl ? "انتهى في ${pass.expiryDate ?? pass.startDate}" : "Expired on ${pass.expiryDate ?? pass.startDate}";
                      } else {
                        footerText = isRtl ? "يبدأ في ${pass.startDate}" : "Starts on ${pass.startDate}";
                      }
                      
                      // Show extra fields if available in detail text
                      String detailsText = "${pass.planName} • ${pass.selectedTime}";
                      if (pass.ridesLeftToTake != null) {
                        detailsText += " • ${isRtl ? "المتبقي:" : "Remaining:"} ${pass.ridesLeftToTake}";
                        if (pass.ridesLimit != null) {
                          detailsText += "/${pass.ridesLimit}";
                        }
                        detailsText += " ${isRtl ? "رحلة" : "rides"}";
                      }
                      if (pass.totalPrice != null) {
                        final priceStr = Tools.formatPrice(vm, pass.totalPrice!, Localizations.localeOf(context).languageCode);
                        if (priceStr != null) {
                          detailsText += " • $priceStr";
                        }
                      }
                      if (pass.paymentStatus != null) {
                        detailsText += " • ${pass.paymentStatus}";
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
                          statusText: pass.status.toUpperCase(),
                          statusColor: statusColor,
                          footerText: footerText,
                          actionText: isExpired ? (isRtl ? "إعادة تفعيل" : "Reactivate") : (isRtl ? "عرض التفاصيل" : "View Details"),
                          onAction: () {
                            if (isExpired) {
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

  Widget _buildActivePassCard(BuildContext context, ThisApplicationViewModel vm, SubscriptionPass pass, bool isRtl) {
    final String formattedStartTime = pass.selectedTime.isNotEmpty
        ? Tools.formatEstimatedTime(Tools.formatTimeLocalized(pass.selectedTime, Localizations.localeOf(context).languageCode))
        : '';

    String? priceText;
    if (pass.totalPrice != null) {
      priceText = Tools.formatPrice(vm, pass.totalPrice!, Localizations.localeOf(context).languageCode);
    }

    final List<Widget> metaRows = [];
    final String subTypeLabel = pass.subscriptionTypeLabel(isRtl);
    metaRows.add(_buildMetadataRow(Icons.card_membership_rounded, isRtl ? "نوع الاشتراك" : "Subscription type", subTypeLabel));
    if (priceText != null) {
      metaRows.add(_buildMetadataRow(Icons.sell_outlined, isRtl ? "سعر الشراء" : "Purchase price", priceText));
    }
    if (pass.ridesLimit != null) {
      metaRows.add(_buildMetadataRow(Icons.confirmation_number_outlined, isRtl ? "إجمالي الرحلات المسموحة" : "Total allowed rides", "${pass.ridesLimit}"));
    }
    if (pass.ridesUsed != null) {
      metaRows.add(_buildMetadataRow(Icons.check_circle_outline_rounded, isRtl ? "الرحلات المستخدمة" : "Rides used", "${pass.ridesUsed}"));
    }
    final ridesLeft = pass.ridesLeftToTake;
    if (ridesLeft != null) {
      final ridesValue = pass.ridesLimit != null ? "$ridesLeft/${pass.ridesLimit}" : "$ridesLeft";
      metaRows.add(_buildMetadataRow(Icons.event_seat_rounded, isRtl ? "الرحلات المتبقية" : "Remaining rides", ridesValue));
    }
    metaRows.add(_buildMetadataRow(Icons.event_available_rounded, isRtl ? "الرحلات المؤكدة" : "Confirmed rides", "${pass.confirmedRides}"));
    if (pass.companyCancelledTrips > 0) {
      metaRows.add(_buildMetadataRow(Icons.event_busy_rounded, isRtl ? "رحلات ألغتها الشركة" : "Trips cancelled by BeepGo", "${pass.companyCancelledTrips}"));
    }
    if (pass.startDate.isNotEmpty) {
      metaRows.add(_buildMetadataRow(Icons.play_circle_outline_rounded, isRtl ? "تاريخ البداية" : "Start date", pass.startDate));
    }
    if (pass.expiryDate != null && pass.expiryDate!.isNotEmpty) {
      metaRows.add(_buildMetadataRow(Icons.calendar_today_rounded, isRtl ? "تاريخ الانتهاء" : "Expiry date", pass.expiryDate!));
    }
    if (pass.remainingDays != null) {
      final daysValue = isRtl ? "${pass.remainingDays} أيام" : "${pass.remainingDays} days";
      metaRows.add(_buildMetadataRow(Icons.hourglass_bottom_rounded, isRtl ? "الأيام المتبقية" : "Remaining days", daysValue));
    }
    if (pass.paymentStatus != null && pass.paymentStatus!.isNotEmpty) {
      final statusLower = pass.paymentStatus!.toLowerCase();
      final statusColor = statusLower == 'paid' ? Colors.green : (statusLower == 'unpaid' ? Colors.orange : Colors.blue);
      metaRows.add(_buildMetadataRow(
        Icons.payment_rounded, 
        isRtl ? "حالة الدفع" : "Payment status", 
        pass.paymentStatus!.toUpperCase(),
        valueColor: statusColor,
      ));
    }

    return Container(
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
          // Header Row: Primary Route Title, Time, Round Trip Badge & Price Badge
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
                          pass.primaryRouteTitle(
                            fallback: "${pass.fromStop} ${isRtl ? '←' : '→'} ${pass.toStop}",
                          ),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (priceText != null) ...[
                      SizedBox(width: 8.w),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(color: AppTheme.gold, width: 1.w),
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
                    ],
                  ],
                ),
                if (formattedStartTime.isNotEmpty || pass.isRoundTrip) ...[
                  SizedBox(height: 8.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 4.h,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (formattedStartTime.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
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
                      RoundTripBadge(compact: true, oneWay: !pass.isRoundTrip),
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

          // Timeline Row: Stops & Route/Plan info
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
                      if (pass.fromStop.isNotEmpty)
                        Text(
                          Tools.formatDisplayAddress(pass.fromStop, context),
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      SizedBox(height: 6.h),
                      Text(
                        "${translation(context)?.routes ?? 'Route'}: ${pass.routeName.isNotEmpty ? pass.routeName : (isRtl ? 'خط اشتراك' : 'Subscription route')}"
                        "${pass.planName.isNotEmpty ? ' • ${pass.planName}' : ''}",
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      if (pass.toStop.isNotEmpty)
                        Text(
                          Tools.formatDisplayAddress(pass.toStop, context),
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
            padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
            child: SubscriptionAllowanceSummaryPanel(pass: pass),
          ),

          if (metaRows.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: const Divider(height: 1, color: AppTheme.lightGrey),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: metaRows,
              ),
            ),
          ],

          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: const Divider(height: 1, color: AppTheme.lightGrey),
          ),

          // Action Buttons: View Details & Renew
          Padding(
            padding: EdgeInsets.all(16.r),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => RegularSubscriptionPassScreen(
                            pass: pass,
                          ),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppTheme.gold),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    child: Text(
                      isRtl ? "عرض التفاصيل" : "View Details",
                      style: TextStyle(color: AppTheme.primary, fontSize: 13.sp, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _handleRenewPass(context, pass),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      foregroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      translation(context)?.renew ?? "Renew",
                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold),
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

  Widget _buildMetadataRow(IconData icon, String label, String value, {Color? valueColor}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.normalGrey, size: 14.sp),
          SizedBox(width: 8.w),
          Text(
            "$label: ",
            style: TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? AppTheme.darkGrey,
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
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
              Text(
                footerText,
                style: TextStyle(color: AppTheme.normalGrey, fontSize: 10.sp),
              ),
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
