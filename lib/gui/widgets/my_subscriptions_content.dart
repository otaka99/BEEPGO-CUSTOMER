import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../model/subscription_pass.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import 'subscription_ride_card.dart';
import '../../connection/waitlist_api.dart';
import '../../model/waitlist.dart';
import '../screens/waitlist_request_screen.dart';
import 'beepgo_flow_scaffold.dart';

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
  // waitlist / notify-me requests live in the same tab as subscriptions (spec p.39)
  List<WaitlistRequest> _requests = const [];

  WaitlistApi? _waitlistApi(ThisApplicationViewModel vm) {
    final token = vm.apiToken;
    return (token == null || token.isEmpty) ? null : WaitlistApi(token);
  }

  Future<void> _loadRequests(ThisApplicationViewModel vm) async {
    final api = _waitlistApi(vm);
    if (api == null) return;
    try {
      final items = await api.myRequests();
      if (!mounted) return;
      setState(() => _requests = items.where((r) => r.isOpen).toList());
    } catch (_) {
      // older server without the waitlist: just show subscriptions
    }
  }

  void _openRequest(ThisApplicationViewModel vm, WaitlistRequest req) {
    final api = _waitlistApi(vm);
    if (api == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WaitlistRequestScreen(api: api, requestId: req.id, initial: req)),
    ).then((_) => _loadRequests(vm));
  }

  Widget _requestCard(ThisApplicationViewModel vm, WaitlistRequest req) {
    final needsAction = req.status == 'notified' || req.status == 'needs_new_start';
    String detail;
    if (req.status == 'notified') {
      detail = 'حجز مؤقت · أكّد قبل انتهاء المهلة';
    } else if (req.status == 'needs_new_start') {
      detail = 'تاريخ البداية فات · انقل طلبك';
    } else if (req.kind == 'waitlist') {
      detail = '${req.position != null ? 'ترتيبك ${req.position} · ' : ''}متوفر ${req.availableTrips} من ${req.requiredTrips}';
    } else {
      detail = req.statusLabel;
    }
    return GestureDetector(
      onTap: () => _openRequest(vm, req),
      child: FlowCard(
        borderColor: needsAction ? AppTheme.gold : null,
        padding: EdgeInsets.all(14.r),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(9.r),
              decoration: BoxDecoration(color: req.statusColor.withValues(alpha: 0.10), shape: BoxShape.circle),
              child: Icon(
                req.status == 'notified' ? Icons.timer_outlined : Icons.people_alt_outlined,
                color: req.statusColor,
                size: 20.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${req.code} · ${req.routeName ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey),
                  ),
                  SizedBox(height: 3.h),
                  Text(detail, style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey)),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            FlowStatusChip(req.statusLabel, req.statusColor),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      if (vm.isLoggedIn == true) _loadRequests(vm);
      if (vm.isLoggedIn == true &&
          vm.mySubscriptionPasses.isEmpty &&
          !vm.myPassesLoadingState.inLoading()) {
        vm.getMySubscriptionPassesEndpoint();
      }
    });
  }

  Future<void> _refreshSubscriptionPasses(ThisApplicationViewModel vm) async {
    vm.getMySubscriptionPassesEndpoint();
    _loadRequests(vm);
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

        if (passes.isEmpty && _requests.isEmpty) {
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
            itemCount: _requests.length + displayPasses.length,
            separatorBuilder: (_, __) => SizedBox(height: 12.h),
            itemBuilder: (context, index) {
              if (index < _requests.length) {
                return _requestCard(thisAppModel, _requests[index]);
              }
              return SubscriptionRideCard(pass: displayPasses[index - _requests.length]);
            },
          ),
        );
      },
    );
  }
}