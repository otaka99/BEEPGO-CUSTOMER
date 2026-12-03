import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../model/subscription_pass.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import 'subscription_ride_card.dart';

/// Segmented tab header for switching between "رحلاتي / My Trips" and "اشتراكاتي / My Subscriptions"
class TripsSubscriptionsSegmentedTabs extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabChanged;

  const TripsSubscriptionsSegmentedTabs({
    super.key,
    required this.selectedIndex,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final myTripsText = translation(context)?.myTrips ?? (isArabic ? "رحلاتي" : "My Trips");
    final mySubscriptionsText = translation(context)?.mySubscriptions ?? (isArabic ? "اشتراكاتي" : "My Subscriptions");

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 6.h),
      padding: EdgeInsets.all(4.r),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF2F7),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: [
          // Segment 0: رحلاتي
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (selectedIndex != 0) {
                  onTabChanged(0);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(vertical: 10.h),
                decoration: BoxDecoration(
                  color: selectedIndex == 0 ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(12.r),
                  boxShadow: selectedIndex == 0
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [],
                ),
                child: Center(
                  child: Text(
                    myTripsText,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: selectedIndex == 0 ? AppTheme.primary : AppTheme.normalGrey,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Segment 1: اشتراكاتي
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (selectedIndex != 1) {
                  onTabChanged(1);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(vertical: 10.h),
                decoration: BoxDecoration(
                  color: selectedIndex == 1 ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(12.r),
                  boxShadow: selectedIndex == 1
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [],
                ),
                child: Center(
                  child: Text(
                    mySubscriptionsText,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: selectedIndex == 1 ? AppTheme.primary : AppTheme.normalGrey,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared component that renders the list of active user subscriptions
/// Displays truthful pass information, empty state, and supports pull-to-refresh
class MySubscriptionsContent extends StatefulWidget {
  final Widget? parentWidget;

  const MySubscriptionsContent({
    super.key,
    this.parentWidget,
  });

  @override
  State<MySubscriptionsContent> createState() => _MySubscriptionsContentState();
}

class _MySubscriptionsContentState extends State<MySubscriptionsContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      if (vm.isLoggedIn == true &&
          vm.mySubscriptionPasses.isEmpty &&
          !vm.myPassesLoadingState.inLoading()) {
        vm.getMySubscriptionPassesEndpoint();
      }
    });
  }

  Future<void> _refreshSubscriptionPasses(ThisApplicationViewModel vm) async {
    vm.getMySubscriptionPassesEndpoint();
    int loops = 0;
    while (vm.myPassesLoadingState.inLoading() && loops < 25) {
      await Future.delayed(const Duration(milliseconds: 100));
      loops++;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisAppModel, child) {
        if (thisAppModel.isLoggedIn != true) {
          return signInOut(context, widget.parentWidget);
        }
        if (thisAppModel.myPassesLoadingState.inLoading() &&
            thisAppModel.mySubscriptionPasses.isEmpty) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
        }

        final isRtl = Directionality.of(context) == TextDirection.rtl;
        final passes = thisAppModel.mySubscriptionPasses;

        if (passes.isEmpty) {
          return RefreshIndicator(
            onRefresh: () => _refreshSubscriptionPasses(thisAppModel),
            color: AppTheme.primary,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Container(
                height: MediaQuery.of(context).size.height - 200.h,
                alignment: Alignment.center,
                padding: EdgeInsets.all(24.r),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      "assets/images/no_bus.png",
                      height: MediaQuery.of(context).orientation == Orientation.landscape ? 120 : 200,
                    ),
                    SizedBox(height: 24.h),
                    Text(
                      isRtl ? "لا توجد اشتراكات حالية" : "No active subscriptions",
                      style: TextStyle(
                        color: AppTheme.darkGrey,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Deduplicate by pass.id
        final Map<String, SubscriptionPass> uniquePassesMap = {};
        for (var p in passes) {
          final key = p.id.isNotEmpty
              ? p.id
              : (p.passCode.isNotEmpty ? p.passCode : '${p.routeId}_${p.startDate}');
          if (!uniquePassesMap.containsKey(key)) {
            uniquePassesMap[key] = p;
          }
        }
        final displayPasses = uniquePassesMap.values.toList();

        return RefreshIndicator(
          onRefresh: () => _refreshSubscriptionPasses(thisAppModel),
          color: AppTheme.primary,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            itemCount: displayPasses.length,
            separatorBuilder: (_, __) => SizedBox(height: 12.h),
            itemBuilder: (context, index) {
              return SubscriptionRideCard(pass: displayPasses[index]);
            },
          ),
        );
      },
    );
  }
}