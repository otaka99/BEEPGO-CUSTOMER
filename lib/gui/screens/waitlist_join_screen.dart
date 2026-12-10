import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/gui/screens/subscription_availability_screen.dart';
import 'package:beepgo_customer/gui/screens/waitlist_request_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_flow_scaffold.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/model/waitlist.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Join the waitlist (spec p.32): explains what joining means before the tap.
/// Deliberately shows no price and no payment method, so it can't be read as a purchase.
class WaitlistJoinScreen extends StatefulWidget {
  final WaitlistApi api;
  final Map<String, Object?> requestBody;
  final SubscriptionChoiceLabels labels;

  const WaitlistJoinScreen({super.key, required this.api, required this.requestBody, required this.labels});

  @override
  State<WaitlistJoinScreen> createState() => _WaitlistJoinScreenState();
}

class _WaitlistJoinScreenState extends State<WaitlistJoinScreen> {
  bool _busy = false;

  Future<void> _join() async {
    setState(() => _busy = true);
    try {
      final req = await widget.api.join(widget.requestBody);
      if (!mounted) return;
      InAppBanner.show(
        title: 'انضممت لقائمة الانتظار',
        message: 'رقم طلبك ${req.code}${req.position != null ? ' — ترتيبك ${req.position}' : ''}',
        type: InAppBannerType.success,
      );
      // replace join + availability screens with the request status
      Navigator.of(context)
        ..pop()
        ..pushReplacement(MaterialPageRoute(
          builder: (_) => WaitlistRequestScreen(api: widget.api, requestId: req.id, initial: req),
        ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      InAppBanner.show(title: e.toString(), type: InAppBannerType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.labels;
    return BeepGoFlowScaffold(
      title: 'انضمام لقائمة الانتظار',
      subtitle: 'راجع تفاصيل طلبك قبل الانضمام',
      headerCard: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FlowInfoRow('الخط', l.routeTitle),
          FlowInfoRow('الباقة', l.planLabel),
          FlowInfoRow('الميعاد', l.timeLabel),
          FlowInfoRow('البداية المطلوبة', waitlistDayLabel(l.startsAt)),
          if (l.pickupName != null && l.dropoffName != null)
            FlowInfoRow('الصعود / النزول', '${l.pickupName} · ${l.dropoffName}'),
        ],
      ),
      bottomBar: FlowActions(
        primaryLabel: 'تأكيد الانضمام',
        primaryIcon: Icons.people_alt_outlined,
        busy: _busy,
        onPrimary: _join,
        secondaryLabel: 'رجوع للبدائل',
        onSecondary: () => Navigator.pop(context),
      ),
      children: [
        const FlowSectionTitle('قبل ما تنضم'),
        FlowCard(
          child: Column(
            children: const [
              _Bullet(Icons.money_off_rounded, 'الانضمام لا يعني تأكيد اشتراك ولا سحب أي مبلغ.'),
              _Bullet(Icons.notifications_active_outlined, 'يصلك إشعار فقط عند توفر كل الرحلات، لا بعضها.'),
              _Bullet(Icons.timer_outlined, 'عند الإشعار تُحجز الأماكن مؤقتاً لمدة محددة تراجع فيها وتدفع.'),
              _Bullet(Icons.format_list_numbered_rounded, 'الترتيب بالأسبقية: الطلب الأقدم أولاً.'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Bullet(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 7.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18.sp, color: AppTheme.gold),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey, height: 1.45, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
