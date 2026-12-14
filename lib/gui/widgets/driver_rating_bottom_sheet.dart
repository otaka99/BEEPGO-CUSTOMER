import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';

class DriverRatingBottomSheet extends StatefulWidget {
  final Reservation reservation;

  const DriverRatingBottomSheet({
    Key? key,
    required this.reservation,
  }) : super(key: key);

  static Future<bool?> show(BuildContext context, Reservation reservation) {
    final viewModel = serviceLocator<ThisApplicationViewModel>();
    viewModel.isAutoPromptActive = true;

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DriverRatingBottomSheet(reservation: reservation),
    ).then((result) {
      viewModel.dismissRatingPrompt(reservation.id);
      return result;
    });
  }

  @override
  State<DriverRatingBottomSheet> createState() => _DriverRatingBottomSheetState();
}

class _DriverRatingBottomSheetState extends State<DriverRatingBottomSheet> {
  final ThisApplicationViewModel _viewModel = serviceLocator<ThisApplicationViewModel>();
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();

  int _selectedRating = 0;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  String _getRatingLabel(BuildContext context, int rating) {
    switch (rating) {
      case 1:
        return translation(context)?.veryBad ?? "Very Bad";
      case 2:
        return translation(context)?.bad ?? "Bad";
      case 3:
        return translation(context)?.good ?? "Good";
      case 4:
        return translation(context)?.veryGood ?? "Very Good";
      case 5:
        return translation(context)?.excellent ?? "Excellent";
      default:
        return "";
    }
  }

  Future<void> _submitRating() async {
    if (_selectedRating <= 0 || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final result = await _viewModel.submitDriverRating(
        widget.reservation.id,
        _selectedRating,
        _commentController.text,
      );

      if (!mounted) return;

      bool isSuccess = result['success'] == true;
      bool alreadyRated = result['already_rated'] == true;

      if (isSuccess || alreadyRated) {
        final successMsg = alreadyRated
            ? (translation(context)?.tripAlreadyRated ?? "This trip has already been rated")
            : (translation(context)?.thanksForRating ?? "Thanks for your rating");

        Fluttertoast.showToast(
          msg: successMsg,
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: AppTheme.primary,
          textColor: Colors.white,
        );

        Navigator.of(context).pop(true);
      } else {
        final serverMsg = result['message']?.toString() ??
            (translation(context)?.unableToSubmitRating ?? "Unable to submit rating");
        setState(() {
          _isSubmitting = false;
          _errorMessage = serverMsg;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString().replaceAll("Exception: ", "");
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final driver = widget.reservation.trip?.driver;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    const brandNavy = Color(0xFF082C69);
    const brandGold = Color(0xFFF5A114);

    return WillPopScope(
      onWillPop: () async {
        if (_commentFocusNode.hasFocus) {
          _commentFocusNode.unfocus();
          return false;
        }
        return !_isSubmitting;
      },
      child: Container(
        padding: EdgeInsets.only(bottom: bottomInset),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24.r),
            topRight: Radius.circular(24.r),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top drag handle & dismiss button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(width: 32),
                  Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: Colors.grey[600], size: 22.sp),
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              SizedBox(height: 12.h),

              // Title & Subtitle
              Center(
                child: Text(
                  translation(context)?.howWasYourTrip ?? "How was your trip?",
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w800,
                    color: brandNavy,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(height: 6.h),
              Center(
                child: Text(
                  translation(context)?.rateYourExperienceWithDriver ??
                      "Rate your experience with the driver",
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(height: 16.h),

              // Driver Card (if driver info available)
              if (driver != null && (driver.name != null && driver.name!.isNotEmpty)) ...[
                Container(
                  padding: EdgeInsets.all(10.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F9FC),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(color: const Color(0xFFEFF2F6)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22.r,
                        backgroundColor: brandNavy.withOpacity(0.1),
                        backgroundImage: (driver.avatar != null && driver.avatar!.isNotEmpty)
                            ? CachedNetworkImageProvider(driver.avatar!)
                            : null,
                        child: (driver.avatar == null || driver.avatar!.isEmpty)
                            ? Icon(Icons.person_rounded, color: brandNavy, size: 24.sp)
                            : null,
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driver.name ?? '',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                                color: brandNavy,
                              ),
                            ),
                            if (widget.reservation.trip?.bus?.license != null)
                              Text(
                                widget.reservation.trip!.bus!.license,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
              ],

              // 5 Stars Touch Selector
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starNum = index + 1;
                  final isSelected = starNum <= _selectedRating;
                  return GestureDetector(
                    onTap: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _selectedRating = starNum;
                              _errorMessage = null;
                            });
                          },
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6.w),
                      child: AnimatedScale(
                        scale: isSelected ? 1.15 : 1.0,
                        duration: const Duration(milliseconds: 150),
                        child: Icon(
                          isSelected ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: isSelected ? brandGold : Colors.grey[400],
                          size: 38.sp,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              SizedBox(height: 8.h),

              // Rating label feedback
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _selectedRating > 0 ? 1.0 : 0.0,
                child: Center(
                  child: Text(
                    _getRatingLabel(context, _selectedRating),
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                      color: brandGold,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 16.h),

              // Comment Input
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    translation(context)?.addCommentOptional ?? "Add a comment (optional)",
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: brandNavy,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  TextField(
                    controller: _commentController,
                    focusNode: _commentFocusNode,
                    enabled: !_isSubmitting,
                    maxLength: 500,
                    maxLines: 3,
                    style: TextStyle(fontSize: 13.sp, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: translation(context)?.shareYourOpinion ??
                          "Tell us about your trip and driver",
                      hintStyle: TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
                      filled: true,
                      fillColor: const Color(0xFFF7F9FC),
                      contentPadding: EdgeInsets.all(12.r),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: const BorderSide(color: Color(0xFFEFF2F6)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: const BorderSide(color: Color(0xFFEFF2F6)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: const BorderSide(color: brandNavy, width: 1.5),
                      ),
                      counterStyle: TextStyle(fontSize: 11.sp, color: Colors.grey[500]),
                    ),

                  ),
                ],
              ),

              // Error Banner (if any)
              if (_errorMessage != null) ...[
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE8E8),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: const Color(0xFFF8B4B4)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: Colors.red[700], size: 18.sp),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(fontSize: 12.sp, color: Colors.red[900]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: 16.h),

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: (_selectedRating > 0 && !_isSubmitting) ? _submitRating : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brandGold,
                    disabledBackgroundColor: Colors.grey[300],
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                  ),
                  child: _isSubmitting
                      ? SizedBox(
                          height: 22.h,
                          width: 22.h,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          translation(context)?.submitRating ?? "Submit Rating",
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
