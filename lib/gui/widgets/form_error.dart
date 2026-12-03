
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class FormError extends StatelessWidget {
  const FormError({
    Key? key,
    this.errors,
  }) : super(key: key);

  final List<String?>? errors;

  @override
  Widget build(BuildContext context) {
    if (errors == null || errors!.isEmpty) return const SizedBox.shrink();

    return Column(
      children: List.generate(
        errors!.length,
        (index) => formErrorText(context, error: errors?[index]),
      ),
    );
  }

  Widget formErrorText(BuildContext context, {String? error}) {
    if (error == null || error.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: Colors.redAccent,
              size: 18.sp,
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                error,
                style: TextStyle(
                  color: Colors.redAccent.shade700,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
