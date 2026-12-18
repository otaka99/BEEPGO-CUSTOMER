import 'package:beepgo_customer/connection/waitlist_api.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// Waitlist spec p.38 "تنبيهات اشتراكك": what changed on this subscription after it started
/// (company-cancelled or rescheduled trips, vehicle changes, time change, renewal, refund).
class SubscriptionAlertsCard extends StatefulWidget {
  final WaitlistApi api;
  final String passId;

  const SubscriptionAlertsCard({super.key, required this.api, required this.passId});

  @override
  State<SubscriptionAlertsCard> createState() => _SubscriptionAlertsCardState();
}

class _SubscriptionAlertsCardState extends State<SubscriptionAlertsCard> {
  List<Map> _alerts = const [];
  bool _loaded = false;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    widget.api.passAlerts(widget.passId).then((d) {
      if (mounted) {
        setState(() {
          _alerts = ((d['alerts'] as List?) ?? const []).whereType<Map>().toList();
          _loaded = true;
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  (IconData, Color, String) _look(String type, bool ar) {
    switch (type) {
      case 'trip_cancelled':
      case 'trip_emergency_ended':
        return (Icons.event_busy_rounded, const Color(0xFFB91C1C), ar ? 'رحلة ملغاة' : 'Trip cancelled');
      case 'trip_rescheduled':
        return (Icons.update_rounded, const Color(0xFFB45309), ar ? 'تغيير في الموعد' : 'Time changed');
      case 'vehicle_changed':
        return (Icons.airport_shuttle_rounded, const Color(0xFFB45309), ar ? 'تغيير المركبة' : 'Vehicle changed');
      case 'subscription_time_changed':
        return (Icons.schedule_rounded, AppTheme.primary, ar ? 'تغيير ميعاد الاشتراك' : 'Departure changed');
      case 'subscription_renewal':
        return (Icons.autorenew_rounded, AppTheme.primary, ar ? 'تجديد الاشتراك' : 'Renewal');
      case 'refund':
        return (Icons.assignment_return_rounded, const Color(0xFF15803D), ar ? 'الاسترداد' : 'Refund');
      default:
        return (Icons.notifications_rounded, AppTheme.primary, ar ? 'تنبيه' : 'Alert');
    }
  }

  String _when(String? iso, bool ar) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return ar ? 'منذ ${diff.inMinutes.clamp(1, 59)} دقيقة' : '${diff.inMinutes.clamp(1, 59)} min ago';
    if (diff.inHours < 24) return ar ? 'منذ ${diff.inHours} ساعة' : '${diff.inHours} h ago';
    return Tools.toLatinDigits(DateFormat('d MMMM', ar ? 'ar' : 'en').format(d));
  }

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    if (!_loaded) return const SizedBox.shrink();
    final shown = _showAll ? _alerts : _alerts.take(3).toList();

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18.r)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.notifications_active_rounded, color: AppTheme.primary, size: 20.sp),
              SizedBox(width: 8.w),
              Text(ar ? 'تنبيهات اشتراكك' : 'Subscription alerts',
                  style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
            ],
          ),
          SizedBox(height: 8.h),
          if (_alerts.isEmpty)
            Text(ar ? 'لا توجد تغييرات على رحلات اشتراكك.' : 'No changes to your subscription trips.',
                style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey))
          else
            for (final a in shown) _alertRow(a, ar),
          if (_alerts.length > 3)
            TextButton(
              onPressed: () => setState(() => _showAll = !_showAll),
              child: Text(
                _showAll ? (ar ? 'عرض أقل' : 'Show less') : (ar ? 'عرض كل التنبيهات (${_alerts.length})' : 'Show all (${_alerts.length})'),
                style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: AppTheme.primary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _alertRow(Map a, bool ar) {
    final (icon, color, label) = _look('${a['type']}', ar);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34.r,
            height: 34.r,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), shape: BoxShape.circle),
            child: Icon(icon, size: 17.sp, color: color),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${a['title'] ?? label}',
                          style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w800, color: AppTheme.darkGrey)),
                    ),
                    Text(_when(a['created_at']?.toString(), ar), style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey)),
                  ],
                ),
                SizedBox(height: 2.h),
                Text('${a['message'] ?? ''}', style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
