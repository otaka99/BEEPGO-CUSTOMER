import 'dart:async';

import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/screens/waitlist_checkout_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_flow_scaffold.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/model/waitlist.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;

/// Self-service status of a waitlist / notify-me request (spec pp.33-36).
class WaitlistRequestScreen extends StatefulWidget {
  final WaitlistApi api;
  final int requestId;
  final WaitlistRequest? initial;

  const WaitlistRequestScreen({super.key, required this.api, required this.requestId, this.initial});

  @override
  State<WaitlistRequestScreen> createState() => _WaitlistRequestScreenState();
}

class _WaitlistRequestScreenState extends State<WaitlistRequestScreen> {
  WaitlistRequest? _req;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Timer? _ticker;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _req = widget.initial;
    _loading = widget.initial == null;
    _syncCountdown();
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final req = await widget.api.show(widget.requestId);
      if (!mounted) return;
      setState(() {
        _req = req;
        _loading = false;
        _error = null;
      });
      _syncCountdown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = Tools.friendlyError(e);
      });
    }
  }

  void _syncCountdown() {
    _ticker?.cancel();
    final expires = _req?.holdExpiresAt;
    if (_req?.status != 'notified' || expires == null) return;
    void tick() {
      final left = expires.difference(DateTime.now());
      if (!mounted) return;
      setState(() => _left = left.isNegative ? Duration.zero : left);
      if (left.isNegative) {
        _ticker?.cancel();
        _load();
      }
    }

    tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _run(Future<WaitlistRequest> Function() action, String successText) async {
    setState(() => _busy = true);
    try {
      final req = await action();
      if (!mounted) return;
      setState(() {
        _req = req;
        _busy = false;
      });
      _syncCountdown();
      InAppBanner.show(title: successText, type: InAppBannerType.success);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      InAppBanner.show(title: e.toString(), type: InAppBannerType.error);
    }
  }

  Future<void> _cancel() async {
    final ok = await showBeepGoActionSheet(
      context,
      icon: Icons.cancel_outlined,
      title: 'إلغاء الطلب؟',
      message: 'هيخرج طلبك من القائمة، ومفيش أي مبلغ للاسترداد.',
      confirmText: 'إلغاء الطلب',
      cancelText: 'رجوع',
      destructive: true,
    );
    if (ok == true) {
      _run(() => widget.api.cancel(widget.requestId), 'تم إلغاء طلبك');
    }
  }

  Future<void> _release() async {
    final ok = await showBeepGoActionSheet(
      context,
      icon: Icons.directions_walk_rounded,
      title: 'مش محتاج الاشتراك؟',
      message: 'الأماكن هتنتقل فوراً للعميل التالي في القائمة.',
      confirmText: 'سيب دوري',
      cancelText: 'رجوع',
      destructive: true,
    );
    if (ok == true) {
      _run(() => widget.api.release(widget.requestId), 'تم ترك دورك');
    }
  }

  Future<void> _rejoin() async {
    final req = _req;
    if (req == null) return;
    setState(() => _busy = true);
    try {
      final fresh = await widget.api.join(req.toJoinBody());
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => WaitlistRequestScreen(api: widget.api, requestId: fresh.id, initial: fresh)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      InAppBanner.show(title: e.toString(), type: InAppBannerType.error);
    }
  }

  void _openCheckout() {
    final req = _req;
    if (req == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WaitlistCheckoutScreen(api: widget.api, request: req)),
    ).then((_) => _load());
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  String get _countdown => '${_two(_left.inHours)}:${_two(_left.inMinutes % 60)}:${_two(_left.inSeconds % 60)}';

  @override
  Widget build(BuildContext context) {
    final req = _req;
    if (req == null) {
      return BeepGoFlowScaffold(
        title: 'طلبك',
        headerCard: _loading
            ? Padding(padding: EdgeInsets.all(24.r), child: const Center(child: CircularProgressIndicator()))
            : Column(
                children: [
                  Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 36.sp),
                  SizedBox(height: 8.h),
                  Text(_error ?? 'تعذر تحميل الطلب', textAlign: TextAlign.center),
                  TextButton(onPressed: _load, child: const Text('حاول مرة أخرى')),
                ],
              ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: BeepGoFlowScaffold(
        title: _titleFor(req),
        subtitle: '${req.code} · ${req.routeName ?? ''}',
        headerCard: _statusCard(req),
        bottomBar: _bottomFor(req),
        children: [
          const FlowSectionTitle('تفاصيل الطلب'),
          FlowCard(
            child: Column(
              children: [
                FlowInfoRow('الخط', req.routeName ?? '—'),
                FlowInfoRow('الباقة والميعاد',
                    '${req.planLabel} · ${req.departureTime ?? '—'}${req.returnDepartureTime != null ? ' / عودة ${req.returnDepartureTime}' : ''}'),
                FlowInfoRow('البداية المطلوبة', waitlistDayLabel(req.startsAt)),
                if (req.pickupStopName != null) FlowInfoRow('الصعود / النزول', '${req.pickupStopName} · ${req.dropoffStopName ?? ''}'),
                if (req.requestedAt != null)
                  FlowInfoRow('تاريخ الطلب', intl.DateFormat('d/M · HH:mm').format(req.requestedAt!)),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          FlowCard(
            color: const Color(0xFFF5F7FA),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 18.sp, color: AppTheme.primary),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    'وقت الطلب هو ما يحدد أسبقيتك عند أي تعارض. لم يُسحب منك أي مبلغ في أي خطوة من قائمة الانتظار.',
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _titleFor(WaitlistRequest req) {
    switch (req.status) {
      case 'notified':
        return 'رحلات اشتراكك متاحة الآن';
      case 'expired':
      case 'released':
        return 'انتهت مهلة التأكيد';
      case 'converted':
        return 'تم تفعيل اشتراكك';
      case 'cancelled':
        return 'تم إلغاء الطلب';
      case 'needs_new_start':
        return 'تاريخ البداية فات';
      default:
        return req.kind == 'waitlist' ? 'طلبك في قائمة الانتظار' : 'طلب إشعار';
    }
  }

  Widget _statusCard(WaitlistRequest req) {
    final header = Row(
      children: [
        Expanded(
          child: Text(req.code, style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w900, color: AppTheme.darkGrey)),
        ),
        FlowStatusChip(req.statusLabel, req.statusColor),
      ],
    );

    switch (req.status) {
      case 'notified':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            SizedBox(height: 12.h),
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 20.sp),
                SizedBox(width: 8.w),
                Flexible(child: Text('توفرت كل رحلاتك — ${req.availableTrips} من ${req.requiredTrips}',
                    style: TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w800, color: AppTheme.success))),
              ],
            ),
            SizedBox(height: 14.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 14.h),
              decoration: BoxDecoration(
                color: AppTheme.gold.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Column(
                children: [
                  Text('الوقت المتبقي للتأكيد', style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey)),
                  SizedBox(height: 4.h),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(_countdown,
                        style: TextStyle(fontSize: 28.sp, fontWeight: FontWeight.w900, color: AppTheme.primary, letterSpacing: 1)),
                  ),
                ],
              ),
            ),
            SizedBox(height: 10.h),
            Text('الأماكن محجوزة باسمك مؤقتاً حتى انتهاء المهلة، وبعدها تنتقل للعميل التالي.',
                style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, height: 1.5)),
          ],
        );
      case 'waiting':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            SizedBox(height: 14.h),
            if (req.position != null && req.kind == 'waitlist')
              Row(
                children: [
                  Text('ترتيبك في الانتظار', style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey)),
                  const Spacer(),
                  Text('${req.position}', style: TextStyle(fontSize: 26.sp, fontWeight: FontWeight.w900, color: AppTheme.primary)),
                ],
              ),
            if (req.kind != 'waitlist')
              Text(
                req.kind == 'schedule'
                    ? 'جدول الرحلات للفترة قيد التجهيز. هنعيد الفحص تلقائياً ونبلغك.'
                    : 'بعض الرحلات تحت تأكيد العمليات. هنبلغك فور التأكيد.',
                style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey, height: 1.5),
              ),
            if (req.requiredTrips > 0) ...[
              SizedBox(height: 12.h),
              FlowTripsProgress(available: req.availableTrips, total: req.requiredTrips, caption: 'متوفرة لطلبك'),
              SizedBox(height: 8.h),
              Text('يصلك الإشعار عند اكتمال ${req.requiredTrips} من ${req.requiredTrips} — توفر جزء لا يكفي.',
                  style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey)),
            ],
          ],
        );
      case 'needs_new_start':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            SizedBox(height: 12.h),
            Text('تاريخ البداية المطلوب (${waitlistDayLabel(req.startsAt)}) فات وانت في الانتظار. تقدر تنقل طلبك لأقرب بداية مع الاحتفاظ بترتيبك.',
                style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey, height: 1.5)),
          ],
        );
      default:
        final expired = req.status == 'expired' || req.status == 'released';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            SizedBox(height: 12.h),
            Text(
              expired
                  ? 'طلب ${req.code} لم يُؤكَّد خلال المدة المحددة، فانتقلت الأماكن للعميل التالي.'
                  : req.status == 'converted'
                      ? 'اشتراكك نشط ويظهر في الاشتراكات ورحلاتي.'
                      : 'الطلب مغلق.',
              style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey, height: 1.5),
            ),
          ],
        );
    }
  }

  Widget? _bottomFor(WaitlistRequest req) {
    switch (req.status) {
      case 'notified':
        return FlowActions(
          primaryLabel: 'راجع وأكّد الاشتراك',
          busy: _busy,
          onPrimary: _left > Duration.zero ? _openCheckout : null,
          secondaryLabel: 'مش محتاجه — سيب دوري',
          onSecondary: _release,
        );
      case 'waiting':
        return FlowActions(
          primaryLabel: 'تحديث الحالة',
          primaryIcon: Icons.refresh_rounded,
          busy: _busy || _loading,
          onPrimary: _load,
          secondaryLabel: 'إلغاء الطلب',
          onSecondary: _cancel,
        );
      case 'needs_new_start':
        return FlowActions(
          primaryLabel: 'انقل لأقرب بداية',
          primaryIcon: Icons.event_repeat_rounded,
          busy: _busy,
          onPrimary: () => _run(() => widget.api.moveStart(widget.requestId), 'تم نقل طلبك مع الاحتفاظ بترتيبك'),
          secondaryLabel: 'إلغاء الطلب',
          onSecondary: _cancel,
        );
      case 'expired':
      case 'released':
        return FlowActions(
          primaryLabel: 'أعد الانضمام للقائمة',
          primaryIcon: Icons.people_alt_outlined,
          busy: _busy,
          onPrimary: _rejoin,
          secondaryLabel: 'رجوع',
          onSecondary: () => Navigator.pop(context),
        );
      default:
        return null;
    }
  }
}
