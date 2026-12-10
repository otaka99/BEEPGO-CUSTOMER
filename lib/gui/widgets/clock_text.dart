import 'package:flutter/material.dart';

/// A 12-hour time ("6:00 ص" / "6:00 PM") on one line: the digits at full size,
/// the period as a smaller suffix. Narrow columns scale it down instead of wrapping.
class ClockText extends StatelessWidget {
  final String time;
  final TextStyle style;

  const ClockText(this.time, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(.*?\d{1,2}:\d{2})\s*(ص|م|AM|PM|am|pm)$').firstMatch(time.trim());
    final Widget text = m == null
        ? Text(time, maxLines: 1, softWrap: false, style: style)
        : Text.rich(
            TextSpan(children: [
              TextSpan(text: m.group(1), style: style),
              TextSpan(
                text: ' ${m.group(2)}',
                style: style.copyWith(
                  fontSize: (style.fontSize ?? 14) * 0.68,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ]),
            maxLines: 1,
            softWrap: false,
          );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: text,
    );
  }
}
