import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/language_constants.dart';

Future<void> showDeleteAccountConfirmDialog(
  BuildContext context,
  ThisApplicationViewModel thisApplicationViewModel, {
  bool popToFirstOnSuccess = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      bool isSubmitting = false;
      String? errorText;

      return StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) {
          return PopScope(
            canPop: !isSubmitting,
            child: AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
              title: Text(translation(ctx)?.deleteAccount ?? 'Delete Account'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    translation(ctx)?.deleteAccountConfirmMessage ??
                        'Are you sure you want to delete your account? Your account will be permanently deleted within 3 days. You will be signed out now and will not be able to sign in again during this period.',
                  ),
                  if (errorText != null && errorText!.isNotEmpty) ...[
                    SizedBox(height: 12.h),
                    Text(
                      errorText!,
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(ctx).pop(),
                  child: Text(translation(ctx)?.cancel ?? 'Cancel'),
                ),
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final successMsg =
                              translation(ctx)?.deleteAccountRequestSuccess ??
                                  'Account deletion scheduled. Your account will be permanently deleted within 3 days, and you have been signed out.';
                          final fallbackErr =
                              translation(ctx)?.error ?? 'Error';

                          setDialogState(() {
                            isSubmitting = true;
                            errorText = null;
                          });

                          final ok = await thisApplicationViewModel
                              .submitDeleteAccountRequest();

                          if (!ok) {
                            if (!ctx.mounted) return;
                            setDialogState(() {
                              isSubmitting = false;
                              errorText = thisApplicationViewModel
                                      .requestDeleteAccountLoadingState
                                      .error ??
                                  fallbackErr;
                            });
                            return;
                          }

                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                          }

                          Fluttertoast.showToast(
                            msg: successMsg,
                            toastLength: Toast.LENGTH_LONG,
                            gravity: ToastGravity.BOTTOM,
                            backgroundColor: AppTheme.normalGrey,
                            textColor: Colors.white,
                          );

                          await thisApplicationViewModel.signOut();

                          if (popToFirstOnSuccess && context.mounted) {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          }
                        },
                  child: isSubmitting
                      ? SizedBox(
                          width: 18.w,
                          height: 18.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.red,
                          ),
                        )
                      : Text(
                          translation(ctx)?.delete ?? 'Delete',
                          style: const TextStyle(color: Colors.red),
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
