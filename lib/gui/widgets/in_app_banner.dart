import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:overlay_support/overlay_support.dart';
import 'package:beepgo_customer/utils/app_theme.dart';

enum InAppBannerType { info, success, warning, error, notification }

/// Floating in-app banner that slides in at the top, auto-dismisses after a few
/// seconds (with a countdown bar), and can be swiped up or tapped.
/// Replaces blocking alert dialogs for messages that need no decision.
class InAppBanner {
  static OverlaySupportEntry? _current;

  static void show({
    required String title,
    String? message,
    InAppBannerType type = InAppBannerType.info,
    Duration duration = const Duration(seconds: 4),
    VoidCallback? onTap,
  }) {
    _current?.dismiss(animate: false);
    _current = showOverlayNotification(
      (context) => _InAppBannerView(
        title: title,
        message: message,
        type: type,
        duration: duration,
        onTap: onTap,
      ),
      duration: duration,
      position: NotificationPosition.top,
    );
  }

  static void dismiss() {
    _current?.dismiss();
    _current = null;
  }
}

class _InAppBannerView extends StatefulWidget {
  final String title;
  final String? message;
  final InAppBannerType type;
  final Duration duration;
  final VoidCallback? onTap;

  const _InAppBannerView({
    required this.title,
    required this.message,
    required this.type,
    required this.duration,
    required this.onTap,
  });

  @override
  State<_InAppBannerView> createState() => _InAppBannerViewState();
}

class _InAppBannerViewState extends State<_InAppBannerView> with SingleTickerProviderStateMixin {
  late final AnimationController _countdown;

  @override
  void initState() {
    super.initState();
    _countdown = AnimationController(vsync: this, duration: widget.duration)..forward();
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  ({Color color, Color bg, IconData icon}) get _style {
    switch (widget.type) {
      case InAppBannerType.success:
        return (color: const Color(0xFF16A34A), bg: const Color(0xFFDCFCE7), icon: Icons.check_circle_rounded);
      case InAppBannerType.warning:
        return (color: const Color(0xFFD97706), bg: const Color(0xFFFEF3C7), icon: Icons.warning_amber_rounded);
      case InAppBannerType.error:
        return (color: const Color(0xFFDC2626), bg: const Color(0xFFFEE2E2), icon: Icons.error_outline_rounded);
      case InAppBannerType.notification:
        return (color: AppTheme.colorSecondary, bg: const Color(0xFFFFF4DE), icon: Icons.notifications_active_rounded);
      case InAppBannerType.info:
        return (color: AppTheme.primary, bg: const Color(0xFFE8EEF8), icon: Icons.info_outline_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;

    return SafeArea(
      bottom: false,
      child: SlideDismissible(
        key: ValueKey(widget.title),
        direction: DismissDirection.up,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: () {
                OverlaySupportEntry.of(context)?.dismiss();
                widget.onTap?.call();
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(color: const Color(0xFFEEF2F6)),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.16),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18.r),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(12.w, 12.h, 14.w, 12.h),
                        child: Row(
                          crossAxisAlignment: widget.message == null
                              ? CrossAxisAlignment.center
                              : CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38.r,
                              height: 38.r,
                              decoration: BoxDecoration(
                                color: style.bg,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Icon(style.icon, color: style.color, size: 21.sp),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5.sp,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.darkGrey,
                                    ),
                                  ),
                                  if (widget.message != null && widget.message!.isNotEmpty) ...[
                                    SizedBox(height: 2.h),
                                    Text(
                                      widget.message!,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        height: 1.4,
                                        color: AppTheme.normalGrey,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (widget.onTap != null) ...[
                              SizedBox(width: 6.w),
                              Icon(
                                Directionality.of(context) == TextDirection.rtl
                                    ? Icons.chevron_left_rounded
                                    : Icons.chevron_right_rounded,
                                color: const Color(0xFF94A3B8),
                                size: 20.sp,
                              ),
                            ],
                          ],
                        ),
                      ),
                      // Countdown bar
                      AnimatedBuilder(
                        animation: _countdown,
                        builder: (context, _) => Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: 1 - _countdown.value,
                            child: Container(height: 3, color: style.color.withValues(alpha: 0.7)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
