import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';

/// Who is riding (Terms & Conditions section 2, children):
/// - children 2 to 11 take their own seat at the full fare (counted in [seats])
/// - under-2s ride on an adult's lap, no seat, free, one per adult
/// - nobody under 16 rides without an adult (the customer confirms it)
/// The backend checks the same rules (PassengerCompositionService).
class PassengerRulesCard extends StatelessWidget {
  final int seats;
  final int childSeats;
  final int infants;
  final bool confirmed;
  final bool isRtl;
  final bool enabled;
  final void Function(int childSeats, int infants, bool confirmed) onChanged;

  const PassengerRulesCard({
    super.key,
    required this.seats,
    required this.childSeats,
    required this.infants,
    required this.confirmed,
    required this.isRtl,
    required this.onChanged,
    this.enabled = true,
  });

  /// Counts kept inside the rules when the seats change.
  static int maxChildSeats(int seats) => (seats - 1).clamp(0, 99);
  static int maxInfants(int seats, int childSeats) => (seats - childSeats).clamp(0, 99);

  Widget _stepBtn(IconData icon, bool active, VoidCallback onTap) {
    final color = active ? AppTheme.primary : const Color(0xFFD5DBE5);
    return InkWell(
      onTap: active ? onTap : null,
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        width: 32.r,
        height: 32.r,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color)),
        child: Icon(icon, size: 18.sp, color: color),
      ),
    );
  }

  Widget _stepper(String title, String hint, int value, int max, ValueChanged<int> onValue) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w700, color: AppTheme.darkGrey)),
                SizedBox(height: 2.h),
                Text(hint, style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey, height: 1.3)),
              ],
            ),
          ),
          _stepBtn(Icons.remove_rounded, enabled && value > 0, () => onValue(value - 1)),
          SizedBox(
            width: 34.w,
            child: Text('$value',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
          ),
          _stepBtn(Icons.add_rounded, enabled && value < max, () => onValue(value + 1)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int child = childSeats.clamp(0, maxChildSeats(seats));
    final int adults = seats - child;
    final int inf = infants.clamp(0, maxInfants(seats, child));

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isRtl ? 'الركاب' : 'Passengers',
              style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800, color: AppTheme.primary)),
          SizedBox(height: 4.h),
          Text(
            isRtl
                ? '$adults ${adults == 1 ? 'راكب بالغ' : 'ركاب بالغين'} (12 سنة فأكثر)${child > 0 ? ' و$child ${child == 1 ? 'طفل' : 'أطفال'} بمقاعد' : ''}'
                : '$adults adult${adults == 1 ? '' : 's'} (12+)${child > 0 ? ' and $child child${child == 1 ? '' : 'ren'} with seats' : ''}',
            style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(height: 6.h),
          _stepper(
            isRtl ? 'أطفال من سنتين إلى 11 سنة' : 'Children 2 to 11',
            isRtl ? 'مقعد مستقل بسعر الرحلة كاملًا (من ضمن المقاعد)' : 'Own seat at the full fare (counted in your seats)',
            child,
            maxChildSeats(seats),
            (v) => onChanged(v, inf.clamp(0, maxInfants(seats, v)), confirmed),
          ),
          _stepper(
            isRtl ? 'أطفال دون سنتين' : 'Infants under 2',
            isRtl ? 'على حجر المرافق بدون مقعد ومجانًا، طفل واحد لكل بالغ' : "On an adult's lap, no seat, free; one per adult",
            inf,
            maxInfants(seats, child),
            (v) => onChanged(child, v, confirmed),
          ),
          Divider(height: 18.h, color: const Color(0xFFEFF2F6)),
          InkWell(
            onTap: enabled ? () => onChanged(child, inf, !confirmed) : null,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28.r,
                  height: 28.r,
                  child: Checkbox(
                    value: confirmed,
                    activeColor: AppTheme.primary,
                    checkColor: Colors.white,
                    onChanged: enabled ? (v) => onChanged(child, inf, v ?? false) : null,
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    isRtl
                        ? 'أؤكد أنه لن يركب أي راكب دون 16 سنة في هذا الحجز بدون مرافق بالغ (18 سنة فأكثر).'
                        : 'I confirm no passenger under 16 in this booking will ride without an accompanying adult (18+).',
                    style: TextStyle(fontSize: 12.5.sp, color: AppTheme.darkGrey, fontWeight: FontWeight.w600, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
