
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/my_notification.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';

import '../../widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../languages/language_constants.dart';
import '../../model/reservation.dart';
import 'reservation_dialog.dart';
import 'reservations_screen.dart';
import 'support/ticket_detail_screen.dart';
import 'support/support_home_screen.dart';
import 'refund_request_details_screen.dart';
import 'refund_requests_list_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  NotificationsScreenState createState() => NotificationsScreenState();
}

class NotificationsScreenState extends State<NotificationsScreen> {
  bool isLoading = false;
  bool markAllAsRead = false;
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  Future<void> _refreshData() {
    return Future(
            () {
              thisAppModel.markNotificationSeenLoadingState.loadError = null;
              thisAppModel.markAllAsSeenNotificationsLoadingState.loadError = null;
          thisAppModel.getNotificationsEndpoint();
        }
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      thisAppModel.markNotificationSeenLoadingState.loadError = null;
      thisAppModel.markAllAsSeenNotificationsLoadingState.loadError = null;
      thisAppModel.getNotificationsEndpoint();
    });
  }


  Widget displayAllNotifications() {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final unseenCount = thisAppModel.unseenNotificationsCount;

    return Scaffold(
      backgroundColor: const Color(0xFF061B40),
      body: Column(
        children: [
          // ─── Top Premium Header ───
          Container(
            padding: EdgeInsets.fromLTRB(
              16.w,
              MediaQuery.of(context).padding.top + 8.h,
              16.w,
              16.h,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF082C69), Color(0xFF061B40)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                // Back Button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      width: 40.r,
                      height: 40.r,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          isArabic
                              ? Icons.arrow_forward_ios_rounded
                              : Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 16.sp,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                // Large Page Title
                Expanded(
                  child: Text(
                    isArabic ? 'الإشعارات' : 'Notifications',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                // Mark All Read Action
                if (unseenCount > 0)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => showAlertDialog(context, thisAppModel),
                      borderRadius: BorderRadius.circular(20.r),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 6.h,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5A114).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: const Color(0xFFF5A114).withValues(alpha: 0.4),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.done_all_rounded,
                              color: const Color(0xFFF5A114),
                              size: 14.sp,
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              isArabic ? 'تحديد الكل' : 'Mark all',
                              style: TextStyle(
                                color: const Color(0xFFF5A114),
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // ─── Content Area with Rounded Top Transition ───
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24.r),
                  topRight: Radius.circular(24.r),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24.r),
                  topRight: Radius.circular(24.r),
                ),
                child: RefreshIndicator(
                  onRefresh: _refreshData,
                  color: const Color(0xFF082C69),
                  backgroundColor: Colors.white,
                  child: displayNotifications(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget displayNotifications(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (thisAppModel.notificationsLoadingState.inLoading()) {
      return loadingNotifications();
    } else if (thisAppModel.notificationsLoadingState.loadingFinished()) {
      if (thisAppModel.notificationsLoadingState.loadError != null) {
        return failedScreen(context, thisAppModel.notificationsLoadingState.failState!);
      } else {
        List<MyNotification> allNotifications = thisAppModel.notificationsList;
        if (allNotifications.isEmpty) {
          return _buildEmptyState(isArabic);
        } else {
          return Column(
            children: [
              errorSection(),
              Expanded(
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                  itemCount: allNotifications.length,
                  separatorBuilder: (context, index) => SizedBox(height: 10.h),
                  itemBuilder: (context, index) {
                    final notification = allNotifications[index];
                    return buildNotificationItem(notification, index, isArabic);
                  },
                ),
              ),
            ],
          );
        }
      }
    }
    return const SizedBox.shrink();
  }

  Widget buildNotificationItem(MyNotification notification, int index, bool isArabic) {
    final bool isUnseen = notification.seen == 0;
    final bool isEmergency = notification.isEmergency;

    final String title = notification.getTitle(isArabic);
    final String body = notification.getBody(isArabic);
    final String time = notification.createdAt ?? '';

    // Color & icon palette
    IconData iconData;
    Color iconColor;
    Color iconBg;
    Color cardBg;
    Color borderColor;

    if (isEmergency) {
      iconData = Icons.warning_amber_rounded;
      iconColor = const Color(0xFFE11D48); // Rose 600
      iconBg = const Color(0xFFFFE4E6); // Rose 100
      cardBg = const Color(0xFFFFF1F2); // Rose 50
      borderColor = const Color(0xFFFECDD3); // Rose 200
    } else if (notification.isTicket) {
      cardBg = isUnseen ? const Color(0xFFF0F7FF) : Colors.white;
      borderColor = isUnseen ? const Color(0xFF93C5FD) : const Color(0xFFE2E8F0);
      iconData = Icons.support_agent_rounded;
      iconColor = const Color(0xFF2563EB);
      iconBg = const Color(0xFFEFF6FF);
    } else if (notification.isRefund) {
      cardBg = isUnseen ? const Color(0xFFF0FDF4) : Colors.white;
      borderColor = isUnseen ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0);
      iconData = Icons.currency_exchange_rounded;
      iconColor = const Color(0xFF16A34A);
      iconBg = const Color(0xFFDCFCE7);
    } else {
      cardBg = Colors.white;
      borderColor = isUnseen ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0);

      final msg = notification.message?.toLowerCase() ?? '';
      if (msg.contains('approaching') ||
          msg.contains('approach') ||
          msg.contains('arrive') ||
          msg.contains('arriving') ||
          msg.contains('bus') ||
          msg.contains('الحافلة') ||
          msg.contains('تقترب')) {
        iconData = Icons.directions_bus_rounded;
        iconColor = const Color(0xFFEA580C);
        iconBg = const Color(0xFFFFF7ED);
      } else if (msg.contains('success') ||
          msg.contains('paid') ||
          msg.contains('payment') ||
          msg.contains('charged') ||
          msg.contains('refund') ||
          msg.contains('خصم') ||
          msg.contains('دفع') ||
          msg.contains('محفظة')) {
        iconData = Icons.account_balance_wallet_rounded;
        iconColor = const Color(0xFF16A34A);
        iconBg = const Color(0xFFF0FDF4);
      } else if (msg.contains('confirm') ||
          msg.contains('booking') ||
          msg.contains('reserved') ||
          msg.contains('reservation') ||
          msg.contains('حجز') ||
          msg.contains('تأكيد')) {
        iconData = Icons.confirmation_number_rounded;
        iconColor = const Color(0xFF2563EB);
        iconBg = const Color(0xFFEFF6FF);
      } else if (msg.contains('route') ||
          msg.contains('path') ||
          msg.contains('track') ||
          msg.contains('stop') ||
          msg.contains('station') ||
          msg.contains('مسار') ||
          msg.contains('محطة')) {
        iconData = Icons.alt_route_rounded;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
      } else {
        iconData = Icons.notifications_rounded;
        iconColor = const Color(0xFF082C69);
        iconBg = const Color(0xFFEFF6FF);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: isEmergency
                ? const Color(0xFFE11D48).withValues(alpha: 0.06)
                : const Color(0xFF082C69).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16.r),
          onTap: () {
            if (isUnseen && notification.id != null) {
              thisAppModel.markNotificationEndpoint(index, notification.id!);
            }
            _handleNotificationTap(notification, isArabic);
          },
          child: Padding(
            padding: EdgeInsets.all(14.r),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon Box
                Container(
                  width: 42.r,
                  height: 42.r,
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    iconData,
                    color: iconColor,
                    size: 21.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row: Title + Urgent Badge / Unread Dot
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: (isUnseen || isEmergency)
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                color: isEmergency
                                    ? const Color(0xFF9F1239)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          if (isEmergency) ...[
                            SizedBox(width: 6.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6.w,
                                vertical: 2.h,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48),
                                borderRadius: BorderRadius.circular(6.r),
                              ),
                              child: Text(
                                isArabic ? 'عاجل' : 'Urgent',
                                style: TextStyle(
                                  fontSize: 9.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                          if (isUnseen) ...[
                            SizedBox(width: 6.w),
                            Container(
                              width: 8.r,
                              height: 8.r,
                              decoration: const BoxDecoration(
                                color: Color(0xFFF5A114), // BeepGo Gold
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: 5.h),
                      // Body
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 12.sp,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: isEmergency
                              ? const Color(0xFF4C0519)
                              : const Color(0xFF475569),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      // Time Row
                      if (time.isNotEmpty)
                        Row(
                          children: [
                            Icon(
                              Icons.access_time_rounded,
                              size: 11.5.sp,
                              color: isEmergency
                                  ? const Color(0xFF9F1239).withValues(alpha: 0.6)
                                  : const Color(0xFF94A3B8),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              time,
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w600,
                                color: isEmergency
                                    ? const Color(0xFF9F1239).withValues(alpha: 0.7)
                                    : const Color(0xFF94A3B8),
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
        ),
      ),
    );
  }

  void _handleNotificationTap(MyNotification notification, bool isArabic) {
    if (notification.isTicket) {
      final tId = notification.ticketId;
      if (tId != null) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => TicketDetailScreen(ticketId: tId)),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SupportHomeScreen()),
        );
      }
      return;
    }

    if (notification.isRefund) {
      final rId = notification.refundRequestId;
      if (rId != null) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => RefundRequestDetailsScreen(requestId: rId)),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const RefundRequestsListScreen()),
        );
      }
      return;
    }

    final title = notification.getTitle(isArabic);
    final body = notification.getBody(isArabic);
    final isEmergency = notification.isEmergency;
    final resId = notification.reservationId;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
          title: Row(
            children: [
              Icon(
                isEmergency ? Icons.warning_amber_rounded : Icons.notifications_rounded,
                color: isEmergency ? const Color(0xFFE11D48) : const Color(0xFF082C69),
                size: 22.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: isEmergency ? const Color(0xFF9F1239) : const Color(0xFF082C69),
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            body,
            style: TextStyle(
              fontSize: 13.sp,
              height: 1.45,
              color: const Color(0xFF334155),
            ),
          ),
          actions: [
            if (isEmergency || resId != null)
              ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  _openTicketDetails(resId);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF082C69),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                ),
                child: Text(
                  isArabic ? 'عرض تفاصيل الحجز' : 'View Ticket Details',
                  style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                isArabic ? 'إغلاق' : 'Close',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openTicketDetails(int? resId) {
    if (resId != null) {
      Reservation? matched;
      for (final r in thisAppModel.activeReservations) {
        if (r.id == resId) {
          matched = r;
          break;
        }
      }
      if (matched == null) {
        for (final r in thisAppModel.pastReservations) {
          if (r.id == resId) {
            matched = r;
            break;
          }
        }
      }

      if (matched != null) {
        showReservationDetailsModal(context, matched);
        return;
      }
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ReservationsScreen(showBar: true),
      ),
    );
  }

  Widget _buildEmptyState(bool isArabic) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: 80.h, horizontal: 24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90.r,
              height: 90.r,
              decoration: BoxDecoration(
                color: const Color(0xFF082C69).withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Icons.notifications_none_rounded,
                  size: 44.sp,
                  color: const Color(0xFF082C69),
                ),
              ),
            ),
            SizedBox(height: 20.h),
            Text(
              isArabic ? 'لا توجد إشعارات حالياً' : 'No notifications yet',
              style: TextStyle(
                color: const Color(0xFF082C69),
                fontSize: 17.sp,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8.h),
            Text(
              isArabic
                  ? 'سنقوم بإشعارك بأي تحديثات جديدة تخص رحلاتك.'
                  : "We'll notify you when there are updates about your trips.",
              style: TextStyle(
                color: const Color(0xFF64748B),
                fontSize: 12.5.sp,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget failedScreen(BuildContext context, FailState failState) {
    return Center(
      child: onFailRequest(context, failState),
    );
  }

  Widget emptyScreen() {
    return _buildEmptyState(Localizations.localeOf(context).languageCode == 'ar');
  }
  
  Widget errorSection() {
    if (thisAppModel.markNotificationSeenLoadingState.loadError == 1) {
      return FormError(errors: [
        thisAppModel
            .markNotificationSeenLoadingState.error ?? ""
      ]);
    } else {
      return Container();
    }
  }


  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        if (thisApplicationViewModel.isLoggedIn!) {
          return displayAllNotifications();
        }
        else {
          return signInOut(context, null);
        }
      },
    );
  }

  Widget loadingNotifications() {
    return Center(
      child: SizedBox(
        width: 30.w,
        height: 30.h,
        child: const CircularProgressIndicator(
          backgroundColor: Colors.transparent,
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
        ),
      ),
    );
  }

  Widget markAllReadButton(String text) {
    bool loading = false;
    if ((thisAppModel.notificationsList.isNotEmpty))
    {
      if (thisAppModel.markAllAsSeenNotificationsLoadingState.inLoading()) {
        loading = true;
      }
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: loading ?
            SizedBox(
              height: 25, width: 25.w,
              child: const CircularProgressIndicator(
                strokeWidth: 1,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.darkGrey),
              ),
            ) :
            const Icon(Icons.playlist_add_check_rounded, size: 25,),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.black,
            ),
          ),
        ],
      );
    }
    else {
      return Container();
    }
  }

  showAlertDialog(BuildContext context,
      ThisApplicationViewModel thisApplicationViewModel) {
    // set up the buttons
    Widget cancelButton = TextButton(
      child: Text(translation(context)?.cancel ?? "Cancel"),
      onPressed: () {
        Navigator.of(context, rootNavigator: true)
            .pop();
      },
    );
    Widget continueButton = TextButton(
      child: Text(translation(context)?.continueText ?? "Continue"),
      onPressed: () {
        Navigator.of(context, rootNavigator: true)
            .pop();
        //removeAllErrors();

        thisApplicationViewModel.markAllNotificationsAsReadEndpoint();

      },
    );
    // set up the AlertDialog
    AlertDialog alert = AlertDialog(
      title: Text(translation(context)?.markAllNotificationsAsSeen ?? "Mark all notifications as seen"),
      content: Text(translation(context)?.markAllNotificationsAsSeen ?? "Mark all notifications as seen"),
      actions: [
        cancelButton,
        continueButton,
      ],
    );

    // show the dialog
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return alert;
      },
    );
  }


}