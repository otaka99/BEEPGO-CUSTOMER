import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/screens/waitlist_join_screen.dart';
import 'package:beepgo_customer/gui/screens/waitlist_request_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_flow_scaffold.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/model/waitlist.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// What the customer picked on the availability screen.
class AvailabilityChoice {
  final int? tripId;
  final String? departureTime;
  final String? startsAt;
  final bool proceed;

  const AvailabilityChoice({this.tripId, this.departureTime, this.startsAt, this.proceed = false});
}

/// Labels shown on the availability / waitlist screens for one subscription choice.
class SubscriptionChoiceLabels {
  final String routeTitle;
  final String planLabel;
  final String? departureTime;
  final String? returnDepartureTime;
  final String? pickupName;
  final String? dropoffName;
  final String? startsAt;

  const SubscriptionChoiceLabels({
    required this.routeTitle,
    required this.planLabel,
    this.departureTime,
    this.returnDepartureTime,
    this.pickupName,
    this.dropoffName,
    this.startsAt,
  });

  String get timeLabel {
    final out = departureTime != null ? Tools.to12h(departureTime) : '—';
    return returnDepartureTime != null ? 'ذهاب $out · عودة ${Tools.to12h(returnDepartureTime)}' : out;
  }
}

/// Result of the check before payment (spec pp.26-31): the exact trip/day that blocks the
/// subscription, verified alternatives only, then the waitlist or a notify-me request.
class SubscriptionAvailabilityScreen extends StatefulWidget {
  final WaitlistApi api;
  final SubscriptionAvailability result;
  final Map<String, Object?> requestBody;
  final SubscriptionChoiceLabels labels;
  /// false when the calling screen can't apply a different time / start date
  final bool showAlternatives;

  const SubscriptionAvailabilityScreen({
    super.key,
    required this.api,
    required this.result,
    required this.requestBody,
    required this.labels,
    this.showAlternatives = true,
  });

  @override
  State<SubscriptionAvailabilityScreen> createState() => _SubscriptionAvailabilityScreenState();
}

class _SubscriptionAvailabilityScreenState extends State<SubscriptionAvailabilityScreen> {
  bool _busy = false;
  // next start dates (valid or with a reason), and the invalid one the customer tapped
  List<Map<String, dynamic>>? _startDates;
  Map<String, dynamic>? _tappedInvalid;

  @override
  void initState() {
    super.initState();
    if (widget.showAlternatives && !r.needsNotification) {
      widget.api.startDates(widget.requestBody).then((d) {
        if (mounted) setState(() => _startDates = d);
      }).catchError((_) {
        if (mounted) setState(() => _startDates = const []);
      });
    }
  }

  /// Nearest ready alternative (journey PDF proposal 2): earliest valid start date,
  /// else the first other time that has every trip.
  AvailabilityChoice? get _nearest {
    final date = (_startDates ?? const []).where((d) => d['selectable'] == true).map((d) => '${d['starts_at']}').firstOrNull;
    if (date != null) return AvailabilityChoice(startsAt: date);
    final time = r.alternativeTimes.where((a) => a.selectable).firstOrNull;
    if (time != null) return AvailabilityChoice(tripId: time.tripId, departureTime: time.departureTime);
    return null;
  }

  SubscriptionAvailability get r => widget.result;

  String get _title {
    switch (r.status) {
      case 'no_schedule':
        return 'جدول الرحلات لهذه الفترة قيد التجهيز';
      case 'under_confirmation':
        return 'بعض رحلات الاشتراك تحت التأكيد';
      case 'all_full':
        return 'الميعاد مكتمل';
      case 'short_period':
        return 'الفترة أقصر من الباقة';
      default:
        return 'لا يمكن تأكيد الاشتراك الآن';
    }
  }

  IconData get _icon {
    switch (r.status) {
      case 'no_schedule':
        return Icons.schedule_rounded;
      case 'under_confirmation':
        return Icons.hourglass_top_rounded;
      case 'short_period':
        return Icons.info_outline_rounded;
      default:
        return Icons.warning_amber_rounded;
    }
  }

  Future<void> _requestNotification() async {
    setState(() => _busy = true);
    try {
      final req = await widget.api.join(widget.requestBody);
      if (!mounted) return;
      InAppBanner.show(title: 'تم تسجيل طلبك ${req.code}', message: 'هنبلغك أول ما يتوفر الاشتراك.', type: InAppBannerType.success);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => WaitlistRequestScreen(api: widget.api, requestId: req.id, initial: req)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      InAppBanner.show(title: e.toString(), type: InAppBannerType.error);
    }
  }

  void _openJoin() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WaitlistJoinScreen(api: widget.api, requestBody: widget.requestBody, labels: widget.labels),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (r.unavailableTrips.isNotEmpty) {
      children.addAll([
        const FlowSectionTitle('رحلات الفترة'),
        FlowCard(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
          child: Column(
            children: [
              for (int i = 0; i < r.unavailableTrips.length && i < 8; i++) ...[
                if (i > 0) const Divider(height: 1),
                _tripRow(r.unavailableTrips[i]),
              ],
              if (r.availableTrips > 0) ...[
                const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 10.h),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded, size: 18.sp, color: AppTheme.success),
                      SizedBox(width: 8.w),
                      Text('باقي الرحلات (${r.availableTrips})',
                          style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey)),
                      const Spacer(),
                      const FlowStatusChip('متاحة', AppTheme.success),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 18.h),
      ]);
    }

    final nearest = widget.showAlternatives ? _nearest : null;
    if (nearest != null) {
      children.addAll([
        const FlowSectionTitle('أقرب بديل جاهز'),
        _altCard(
          icon: nearest.startsAt != null ? Icons.event_available_rounded : Icons.schedule_rounded,
          title: nearest.startsAt != null
              ? 'ابدأ ${waitlistDayLabel(nearest.startsAt)}'
              : 'ميعاد ${Tools.to12h(nearest.departureTime ?? '')}',
          available: 1,
          total: 1,
          selectable: true,
          subtitle: 'كل رحلات الفترة متاحة',
          onTap: () => Navigator.pop(context, nearest),
        ),
        SizedBox(height: 18.h),
      ]);
    }

    if (widget.showAlternatives && (_startDates?.isNotEmpty ?? false)) {
      children.addAll([
        const FlowSectionTitle('تواريخ البداية المتاحة'),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [for (final d in _startDates!) _dateChip(d)],
        ),
        if (_tappedInvalid != null) ...[
          SizedBox(height: 8.h),
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 15.sp, color: AppTheme.normalGrey),
              SizedBox(width: 6.w),
              Expanded(
                child: Text('${waitlistDayLabel('${_tappedInvalid!['starts_at']}')}: ${_tappedInvalid!['reason'] ?? 'غير متاح'}',
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey)),
              ),
            ],
          ),
        ],
        SizedBox(height: 18.h),
      ]);
    }

    if (widget.showAlternatives && r.alternativeTimes.isNotEmpty) {
      children.addAll([
        const FlowSectionTitle('مواعيد أخرى على نفس الخط'),
        for (final alt in r.alternativeTimes) ...[
          _altCard(
            icon: Icons.schedule_rounded,
            title: alt.departureTime ?? '—',
            available: alt.availableTrips,
            total: alt.tripDays,
            selectable: alt.selectable,
            onTap: () => Navigator.pop(context, AvailabilityChoice(tripId: alt.tripId, departureTime: alt.departureTime)),
          ),
          SizedBox(height: 8.h),
        ],
        SizedBox(height: 10.h),
      ]);
    }

    // the start-date chips above replace these when they loaded
    if (widget.showAlternatives && r.alternativeStarts.isNotEmpty && (_startDates?.isEmpty ?? true)) {
      children.addAll([
        const FlowSectionTitle('تواريخ بداية أخرى'),
        for (final alt in r.alternativeStarts) ...[
          _altCard(
            icon: Icons.event_rounded,
            title: waitlistDayLabel(alt.startsAt),
            available: alt.availableTrips,
            total: alt.tripDays,
            selectable: alt.selectable,
            onTap: () => Navigator.pop(context, AvailabilityChoice(startsAt: alt.startsAt)),
          ),
          SizedBox(height: 8.h),
        ],
        SizedBox(height: 10.h),
      ]);
    }

    children.add(
      FlowCard(
        color: const Color(0xFFF5F7FA),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.verified_user_outlined, size: 18.sp, color: AppTheme.primary),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                r.isFull
                    ? 'لا يُباع اشتراك كامل برحلة ناقصة. كل بديل هنا متحقق من كل رحلاته، وقائمة الانتظار آخر حل ولا تعطي أي ضمان.'
                    : 'لن يُسحب أي مبلغ قبل التأكد من كل رحلات الفترة.',
                style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );

    Widget bottom;
    if (r.needsNotification) {
      bottom = FlowActions(
        primaryLabel: 'اطلب إشعاراً',
        primaryIcon: Icons.notifications_active_outlined,
        busy: _busy,
        onPrimary: _requestNotification,
        secondaryLabel: 'رجوع لتعديل الاختيار',
        onSecondary: () => Navigator.pop(context),
      );
    } else if (r.canPay) {
      bottom = FlowActions(
        primaryLabel: 'متابعة للدفع',
        onPrimary: () => Navigator.pop(context, const AvailabilityChoice(proceed: true)),
        secondaryLabel: 'رجوع لتعديل الاختيار',
        onSecondary: () => Navigator.pop(context),
      );
    } else {
      bottom = FlowActions(
        primaryLabel: 'انضم لقائمة الانتظار',
        primaryIcon: Icons.people_alt_outlined,
        onPrimary: _openJoin,
        secondaryLabel: 'رجوع لتعديل الاختيار',
        onSecondary: () => Navigator.pop(context),
      );
    }

    return BeepGoFlowScaffold(
      title: 'مراجعة اشتراكك',
      subtitle: 'راجعنا كل رحلة في الفترة بشكل مستقل',
      headerCard: _resultCard(),
      bottomBar: bottom,
      children: children,
    );
  }

  Widget _resultCard() {
    final color = r.canPay ? AppTheme.primary : (r.needsNotification ? const Color(0xFFB45309) : AppTheme.error);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.r),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.10), shape: BoxShape.circle),
              child: Icon(_icon, color: color, size: 22.sp),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(_title, style: TextStyle(fontSize: 15.5.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey)),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Text(r.message, style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey, height: 1.5)),
        if (r.tripDays > 0) ...[
          SizedBox(height: 14.h),
          FlowTripsProgress(available: r.availableTrips, total: r.tripDays, caption: 'متاحة'),
        ],
        SizedBox(height: 10.h),
        const Divider(height: 1),
        SizedBox(height: 6.h),
        FlowInfoRow('الخط', widget.labels.routeTitle),
        FlowInfoRow('الباقة', widget.labels.planLabel),
        FlowInfoRow('الميعاد', widget.labels.timeLabel),
        FlowInfoRow('تاريخ البداية', waitlistDayLabel(r.startsAt ?? widget.labels.startsAt)),
      ],
    );
  }

  /// Valid start dates are gold and selectable; invalid ones are grey and explain why when tapped.
  Widget _dateChip(Map<String, dynamic> d) {
    final ok = d['selectable'] == true;
    final starts = '${d['starts_at']}';
    final dt = DateTime.tryParse(starts);
    const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return GestureDetector(
      onTap: () => ok
          ? Navigator.pop(context, AvailabilityChoice(startsAt: starts))
          : setState(() => _tappedInvalid = d),
      child: Container(
        width: 64.w,
        padding: EdgeInsets.symmetric(vertical: 8.h),
        decoration: BoxDecoration(
          color: ok ? Colors.white : const Color(0xFFF1F3F7),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: ok ? AppTheme.gold : const Color(0xFFE2E8F0), width: ok ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Text(dt == null ? '' : days[dt.weekday - 1],
                style: TextStyle(fontSize: 10.5.sp, color: ok ? AppTheme.normalGrey : const Color(0xFF94A3B8))),
            Text(dt == null ? starts : '${dt.day}/${dt.month}',
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: ok ? AppTheme.primary : const Color(0xFF94A3B8))),
            Icon(ok ? Icons.check_rounded : Icons.block_rounded, size: 13.sp, color: ok ? AppTheme.success : const Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  Widget _tripRow(AvailabilityTrip t) {
    final full = t.status == 'full';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10.h),
      child: Row(
        children: [
          Icon(full ? Icons.event_busy_rounded : Icons.hourglass_top_rounded,
              size: 18.sp, color: full ? AppTheme.error : const Color(0xFFB45309)),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              '${waitlistDayLabel(t.date)} · ${t.direction == 'return' ? 'عودة' : 'ذهاب'} ${t.departureTime ?? ''}',
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
            ),
          ),
          FlowStatusChip(full ? 'مكتملة' : 'تحت التأكيد', full ? AppTheme.error : const Color(0xFFB45309)),
        ],
      ),
    );
  }

  Widget _altCard({
    required IconData icon,
    required String title,
    required int available,
    required int total,
    required bool selectable,
    required VoidCallback onTap,
    String? subtitle,
  }) {
    return GestureDetector(
      onTap: selectable ? onTap : null,
      child: Opacity(
        opacity: selectable ? 1 : 0.55,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: selectable ? AppTheme.gold.withValues(alpha: 0.6) : const Color(0xFFEFF2F6)),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.05), shape: BoxShape.circle),
                child: Icon(icon, color: AppTheme.primary, size: 20.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                    Text(
                      subtitle ?? (selectable ? '$available / $total متاحة' : '$available / $total — للمقارنة فقط'),
                      style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                    ),
                  ],
                ),
              ),
              if (selectable)
                Text('اختار', style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
            ],
          ),
        ),
      ),
    );
  }
}
