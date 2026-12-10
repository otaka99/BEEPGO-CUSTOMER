import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Layout shared by the booking / subscription flow screens (same as PayForTripScreen):
/// navy review header, first card overlapping it, scrolling content, fixed bottom bar.
class BeepGoFlowScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget headerCard;
  final List<Widget> children;
  final Widget? bottomBar;
  final bool canPop;

  const BeepGoFlowScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.headerCard,
    this.children = const [],
    this.bottomBar,
    this.canPop = true,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return PopScope(
      canPop: canPop,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        bottomNavigationBar: bottomBar == null
            ? null
            : Container(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h + MediaQuery.of(context).padding.bottom),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.10),
                      blurRadius: 20,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: bottomBar,
              ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  Container(
                    height: topPad + 200.h,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppTheme.primary, AppTheme.darkPrimary],
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(16.w, topPad + 10.h, 16.w, 0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // back on the leading side (right in Arabic), logo at the end
                            GestureDetector(
                              onTap: canPop ? () => Navigator.maybePop(context) : null,
                              child: Container(
                                padding: EdgeInsets.all(8.r),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 17.sp),
                              ),
                            ),
                            const Spacer(),
                            Image.asset(
                              'assets/images/beepgo_logo.png',
                              height: 32.h,
                              fit: BoxFit.contain,
                              color: Colors.white,
                              colorBlendMode: BlendMode.srcIn,
                            ),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 20.sp, fontWeight: FontWeight.w800),
                        ),
                        if (subtitle != null) ...[
                          SizedBox(height: 4.h),
                          Text(
                            subtitle!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12.5.sp),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, topPad + 140.h, 16.w, 0),
                    child: FlowCard(child: headerCard),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White rounded card with the soft shadow used across the flow screens.
class FlowCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;

  const FlowCard({super.key, required this.child, this.padding, this.color, this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class FlowSectionTitle extends StatelessWidget {
  final String text;
  const FlowSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Text(
        text,
        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
      ),
    );
  }
}

/// Label / value row (same look as the price rows).
class FlowInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const FlowInfoRow(this.label, this.value, {super.key, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110.w,
            child: Text(label, style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: valueColor ?? AppTheme.darkGrey),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small coloured status pill.
class FlowStatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const FlowStatusChip(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(label, style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.w800, color: color)),
    );
  }
}

/// Gold primary + optional outlined secondary action, stacked (for the fixed bottom bar).
class FlowActions extends StatelessWidget {
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final IconData? primaryIcon;
  final bool busy;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const FlowActions({
    super.key,
    required this.primaryLabel,
    this.onPrimary,
    this.primaryIcon,
    this.busy = false,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52.h,
          child: ElevatedButton.icon(
            onPressed: busy ? null : onPrimary,
            icon: busy
                ? SizedBox(
                    width: 20.r,
                    height: 20.r,
                    child: const CircularProgressIndicator(strokeWidth: 2.5, valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary)),
                  )
                : Icon(primaryIcon ?? Icons.check_circle_outline_rounded, color: AppTheme.primary, size: 20.sp),
            label: Text(primaryLabel, style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold, color: AppTheme.primary)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gold,
              disabledBackgroundColor: AppTheme.gold.withValues(alpha: 0.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              elevation: 0,
            ),
          ),
        ),
        if (secondaryLabel != null) ...[
          SizedBox(height: 8.h),
          SizedBox(
            height: 46.h,
            child: OutlinedButton(
              onPressed: busy ? null : onSecondary,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primary,
                side: const BorderSide(color: AppTheme.lightGrey),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              ),
              child: Text(secondaryLabel!, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ],
    );
  }
}

/// "9 من 10 رحلات" with a progress bar.
class FlowTripsProgress extends StatelessWidget {
  final int available;
  final int total;
  final String? caption;
  const FlowTripsProgress({super.key, required this.available, required this.total, this.caption});

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (available / total).clamp(0.0, 1.0);
    final complete = total > 0 && available >= total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '$available من $total رحلات',
              style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w900, color: AppTheme.primary),
            ),
            const Spacer(),
            if (caption != null) Text(caption!, style: TextStyle(fontSize: 11.5.sp, color: AppTheme.normalGrey)),
          ],
        ),
        SizedBox(height: 8.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(6.r),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8.h,
            backgroundColor: AppTheme.veryLightGrey,
            valueColor: AlwaysStoppedAnimation<Color>(complete ? AppTheme.success : AppTheme.gold),
          ),
        ),
      ],
    );
  }
}
