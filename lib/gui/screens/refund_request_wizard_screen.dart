import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/refund_request.dart';
import 'package:beepgo_customer/model/reservation.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'refund_request_success_screen.dart';

class RefundRequestWizardScreen extends StatefulWidget {
  final Reservation reservation;
  final RefundEligibility eligibility;

  const RefundRequestWizardScreen({
    super.key,
    required this.reservation,
    required this.eligibility,
  });

  @override
  State<RefundRequestWizardScreen> createState() => _RefundRequestWizardScreenState();
}

class _RefundRequestWizardScreenState extends State<RefundRequestWizardScreen> {
  final ThisApplicationViewModel _thisAppModel = serviceLocator<ThisApplicationViewModel>();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _reasonController = TextEditingController();

  int _currentStep = 0; // 0 = Review, 1 = Reason, 2 = Final Review
  final List<File> _attachments = [];
  bool _isSubmitting = false;
  String? _reasonError;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String _formatPaymentMethod(int? method, bool isArabic) {
    switch (method) {
      case 1:
        return isArabic ? 'نقدي' : 'Cash';
      case 2:
        return isArabic ? 'محفظة بيب جو' : 'BeepGo Wallet';
      case 3:
        return isArabic ? 'رصيد اشتراك' : 'Route Pass / Quota';
      case 4:
        return isArabic ? 'بطاقة بنكية / دفع إلكتروني' : 'Card / Electronic';
      default:
        return isArabic ? 'دفع إلكتروني' : 'Electronic';
    }
  }

  Future<void> _pickAttachment() async {
    if (_attachments.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الحد الأقصى للمرفقات هو 5 ملفات.')),
      );
      return;
    }

    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  translation(context)?.attachDocumentOrImage ?? (isArabic ? 'إرفاق مستند أو صورة' : 'Attach Document or Image'),
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                SizedBox(height: 16.h),
                ListTile(
                  leading: const Icon(Icons.camera_alt_rounded, color: AppTheme.primary),
                  title: Text(isArabic ? 'التقاط صورة بالكاميرا' : 'Take Photo'),
                  onTap: () async {
                    Navigator.pop(context);
                    final XFile? image = await _picker.pickImage(
                      source: ImageSource.camera,
                      imageQuality: 80,
                    );
                    if (image != null) {
                      _addFile(File(image.path));
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_rounded, color: AppTheme.primary),
                  title: Text(isArabic ? 'اختيار من معرض الصور' : 'Choose from Gallery'),
                  onTap: () async {
                    Navigator.pop(context);
                    final XFile? image = await _picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 80,
                    );
                    if (image != null) {
                      _addFile(File(image.path));
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_rounded, color: AppTheme.primary),
                  title: Text(isArabic ? 'اختيار مستند PDF' : 'Choose PDF Document'),
                  onTap: () async {
                    Navigator.pop(context);
                    final FilePickerResult? result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf'],
                    );
                    if (result != null && result.files.single.path != null) {
                      _addFile(File(result.files.single.path!));
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _addFile(File file) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final extension = file.path.split('.').last.toLowerCase();
    const allowedExtensions = ['jpg', 'jpeg', 'png', 'pdf', 'webp'];

    if (!allowedExtensions.contains(extension)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'نوع الملف غير مدعوم. الأنواع المسموحة: PDF, JPG, PNG, WEBP.'
                : 'Unsupported file format. Allowed types: PDF, JPG, PNG, WEBP.',
          ),
        ),
      );
      return;
    }

    final sizeInBytes = file.lengthSync();
    if (sizeInBytes > 5 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'حجم الملف يتجاوز الحد الأقصى (5 ميجابايت).'
                : 'File size exceeds 5MB limit.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _attachments.add(file);
    });
  }

  void _removeFile(int index) {
    setState(() {
      _attachments.removeAt(index);
    });
  }

  bool _validateReason() {
    final text = _reasonController.text.trim();
    if (text.isEmpty || text.length < 5) {
      setState(() {
        _reasonError = translation(context)?.refundReasonRequired ??
            'يرجى كتابة سبب طلب الاسترداد (5 أحرف على الأقل).';
      });
      return false;
    }
    setState(() {
      _reasonError = null;
    });
    return true;
  }

  Future<void> _submitRequest() async {
    if (_isSubmitting) return;

    final bookingId = widget.reservation.bookingGroupId ??
        (widget.reservation.ticketNumber != null && widget.reservation.ticketNumber!.isNotEmpty
            ? widget.reservation.ticketNumber
            : widget.reservation.id);

    setState(() {
      _isSubmitting = true;
    });

    try {
      final refundReq = await _thisAppModel.submitRefundRequest(
        bookingId: bookingId,
        reason: _reasonController.text.trim(),
        attachments: _attachments.isNotEmpty ? _attachments : null,
      );

      if (!mounted) return;

      if (refundReq != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => RefundRequestSuccessScreen(
              refundRequest: refundReq,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });

      final errorMsg = e.toString().replaceAll('Exception: ', '');
      showDialog(
        context: context,
        builder: (ctx) {
          final isArabic = Localizations.localeOf(ctx).languageCode == 'ar';
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
            title: Text(
              isArabic ? 'تنبيه' : 'Notice',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 16.sp),
            ),
            content: Text(
              errorMsg,
              style: TextStyle(fontSize: 13.5.sp, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  isArabic ? 'حسناً' : 'OK',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      );
    }
  }

  Widget _buildStepIndicator() {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final steps = [
      translation(context)?.bookingReview ?? (isArabic ? 'مراجعة الحجز' : 'Booking Review'),
      translation(context)?.refundReason ?? (isArabic ? 'سبب الطلب' : 'Reason'),
      translation(context)?.reviewAndSubmit ?? (isArabic ? 'مراجعة وإرسال' : 'Review & Submit'),
    ];

    return Container(
      color: Colors.white,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: List.generate(steps.length, (index) {
          final isCompleted = index < _currentStep;
          final isCurrent = index == _currentStep;

          Color numBg = isCurrent
              ? AppTheme.primary
              : (isCompleted ? const Color(0xFF10B981) : const Color(0xFFF1F5F9));
          Color numFg = (isCurrent || isCompleted) ? Colors.white : const Color(0xFF94A3B8);

          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 24.r,
                        height: 24.r,
                        decoration: BoxDecoration(
                          color: numBg,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: isCompleted
                              ? Icon(Icons.check_rounded, color: Colors.white, size: 14.sp)
                              : Text(
                                  "${index + 1}",
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.bold,
                                    color: numFg,
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Flexible(
                        child: Text(
                          steps[index],
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                            color: isCurrent ? AppTheme.primary : const Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (index < steps.length - 1)
                  Container(
                    width: 16.w,
                    height: 2.h,
                    margin: EdgeInsets.symmetric(horizontal: 4.w),
                    color: index < _currentStep ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSummaryCard({required List<Widget> rows}) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: rows,
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor, bool isBold = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(width: 12.w),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                color: valueColor ?? const Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── STEP 1: Booking Review ──────────────────────────────────────────
  Widget _buildStep1BookingReview(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final res = widget.reservation;
    final elig = widget.eligibility;

    final bookingRef = res.bookingGroupId != null
        ? "GRP-${res.bookingGroupId!.substring(0, res.bookingGroupId!.length > 8 ? 8 : res.bookingGroupId!.length)}"
        : (res.ticketNumber ?? "BKG-${res.id}");

    final routeName = res.trip?.route?.name ?? res.startAddress ?? '—';
    final startPoint = res.firstStop?.name ?? res.startAddress ?? '—';
    final endPoint = res.destinationAddress ?? '—';
    final tripDate = res.reservationDate ?? '—';
    final tripTime = res.plannedStartTime != null
        ? Tools.formatTimeLocalized(res.plannedStartTime, Localizations.localeOf(context).languageCode)
        : '';

    final seatsCount = elig.seatsCount > 0 ? elig.seatsCount : 1;

    // Collect seat numbers for INFORMATION ONLY (NO customer selection)
    String seatsStr = '';
    if (elig.seats.isNotEmpty) {
      seatsStr = elig.seats.map((s) => s.seatNumber ?? '—').join('، ');
    } else if (res.seatNumber != null) {
      seatsStr = res.seatNumber.toString();
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Text(
            translation(context)?.bookingReview ?? (isArabic ? 'مراجعة بيانات الحجز' : 'Booking Details Review'),
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            isArabic
                ? 'يرجى مراجعة تفاصيل الحجز قبل متابعة طلب الاسترداد.'
                : 'Please review booking details before proceeding with your refund request.',
            style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(height: 14.h),

          _buildSummaryCard(
            rows: [
              _buildInfoRow(isArabic ? 'رقم الحجز' : 'Booking Ref', bookingRef, isBold: true),
              _buildInfoRow(isArabic ? 'الرحلة / الخط' : 'Route', routeName),
              _buildInfoRow(isArabic ? 'نقطة الصعود' : 'Pickup Stop', startPoint),
              _buildInfoRow(isArabic ? 'نقطة النزول' : 'Dropoff Stop', endPoint),
              _buildInfoRow(isArabic ? 'تاريخ الرحلة' : 'Trip Date', tripTime.isNotEmpty ? "$tripDate ($tripTime)" : tripDate),
              _buildInfoRow(isArabic ? 'عدد المقاعد' : 'Seats Count', "$seatsCount"),
              if (seatsStr.isNotEmpty)
                _buildInfoRow(
                  translation(context)?.bookedSeats ?? (isArabic ? 'المقاعد المحجوزة' : 'Booked Seats'),
                  seatsStr,
                  valueColor: const Color(0xFF0F766E),
                  isBold: true,
                ),
              if (res.paidPrice != null)
                _buildInfoRow(
                  isArabic ? 'المبلغ المدفوع' : 'Paid Amount',
                  "${res.paidPrice!.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                ),
              _buildInfoRow(
                translation(context)?.paymentMethod ?? (isArabic ? 'طريقة الدفع' : 'Payment Method'),
                _formatPaymentMethod(elig.paymentMethod ?? res.paymentMethod, isArabic),
              ),
            ],
          ),

          SizedBox(height: 14.h),

          // Expected Refund Card based strictly on eligibility
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.monetization_on_outlined, color: const Color(0xFF16A34A), size: 20.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        translation(context)?.maxExpectedRefundAmount ??
                            (isArabic ? 'المبلغ الأقصى المتوقع للاسترداد' : 'Maximum Expected Refund Amount'),
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF166534),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Text(
                  "${elig.maxRefundableAmount.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF15803D),
                  ),
                ),
                SizedBox(height: 8.h),
                // Explanatory text (Requirement 10)
                Text(
                  translation(context)?.refundReviewNotice ??
                      'سيتم مراجعة طلبك من خدمة العملاء وتحديد قيمة الاسترداد النهائية وفق حالة الحجز وسياسة الاسترداد.',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(0xFF166534),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          // Multi-seat informative notice
          if (seatsCount > 1) ...[
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: AppTheme.primary, size: 18.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'طلب الاسترداد يُقدّم لكامل الحجز ($seatsCount مقاعد)، ويقوم فريق خدمة العملاء بتحديد قيمة وقرار الاسترداد وفق الحالة.'
                          : 'The refund request applies to the entire booking ($seatsCount seats). Customer Service will determine the final refund decision.',
                      style: TextStyle(fontSize: 12.sp, color: const Color(0xFF475569), height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],

          SizedBox(height: 24.h),

          // Next Button
          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: ElevatedButton(
              onPressed: () {
                setState(() {
                  _currentStep = 1;
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
              child: Text(
                isArabic ? 'المتابعة إلى سبب الاسترداد' : 'Continue to Refund Reason',
                style: TextStyle(
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── STEP 2: Refund Reason ──────────────────────────────────────────
  Widget _buildStep2Reason(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            translation(context)?.refundReason ?? (isArabic ? 'سبب طلب الاسترداد' : 'Refund Reason'),
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            translation(context)?.refundReasonHelper ??
                'وضح سبب طلب الاسترداد لمساعدة فريق خدمة العملاء في مراجعة الطلب.',
            style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(height: 16.h),

          // Reason TextField (multiline, min 5 chars)
          TextField(
            controller: _reasonController,
            maxLines: 5,
            maxLength: 1000,
            onChanged: (_) {
              if (_reasonError != null) {
                setState(() {
                  _reasonError = null;
                });
              }
            },
            decoration: InputDecoration(
              hintText: isArabic
                  ? 'اكتب هنا سبب طلب الاسترداد بالتفصيل...'
                  : 'Please write the reason for your refund request in detail...',
              hintStyle: TextStyle(fontSize: 13.sp, color: const Color(0xFF94A3B8)),
              errorText: _reasonError,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14.r),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14.r),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14.r),
                borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
              ),
            ),
          ),

          SizedBox(height: 16.h),

          // Attachments Section (Optional)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                translation(context)?.attachDocumentOrImage ?? (isArabic ? 'المرفقات (اختياري)' : 'Attachments (Optional)'),
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              Text(
                "${_attachments.length}/5",
                style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(
            isArabic
                ? 'يمكنك إرفاق صور أو مستندات تدعم طلبك (حد أقصى 5 ملفات، 5 ميجابايت لكل ملف).'
                : 'You may attach supporting photos or documents (up to 5 files, 5MB each).',
            style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(height: 12.h),

          // Attach Button
          OutlinedButton.icon(
            onPressed: _pickAttachment,
            icon: Icon(Icons.attach_file_rounded, size: 18.sp, color: AppTheme.primary),
            label: Text(
              translation(context)?.attachDocumentOrImage ?? (isArabic ? 'إرفاق مستند أو صورة' : 'Attach Document or Image'),
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
            ),
          ),

          // Attachments List
          if (_attachments.isNotEmpty) ...[
            SizedBox(height: 12.h),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _attachments.length,
              itemBuilder: (context, index) {
                final file = _attachments[index];
                final fileName = file.path.split(Platform.pathSeparator).last;
                final sizeKb = (file.lengthSync() / 1024).round();

                return Container(
                  margin: EdgeInsets.only(bottom: 8.h),
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.image_outlined, color: AppTheme.primary, size: 20.sp),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fileName,
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E293B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              "$sizeKb KB",
                              style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _removeFile(index),
                        icon: Icon(Icons.close_rounded, color: Colors.red[600], size: 18.sp),
                        tooltip: translation(context)?.removeAttachment ?? 'إزالة',
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          SizedBox(height: 28.h),

          // Action buttons: Next & Back
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 50.h,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _currentStep = 0;
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: Text(
                      isArabic ? 'السابق' : 'Previous',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 50.h,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_validateReason()) {
                        setState(() {
                          _currentStep = 2;
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: Text(
                      isArabic ? 'مراجعة الطلب' : 'Review Request',
                      style: TextStyle(
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── STEP 3: Review & Submit ──────────────────────────────────────────
  Widget _buildStep3Review(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final res = widget.reservation;
    final elig = widget.eligibility;

    final bookingRef = res.bookingGroupId != null
        ? "GRP-${res.bookingGroupId!.substring(0, res.bookingGroupId!.length > 8 ? 8 : res.bookingGroupId!.length)}"
        : (res.ticketNumber ?? "BKG-${res.id}");

    final routeName = res.trip?.route?.name ?? res.startAddress ?? '—';
    final tripDate = res.reservationDate ?? '—';
    final tripTime = res.plannedStartTime != null
        ? Tools.formatTimeLocalized(res.plannedStartTime, Localizations.localeOf(context).languageCode)
        : '';

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            translation(context)?.reviewAndSubmit ?? (isArabic ? 'مراجعة وإرسال الطلب' : 'Review & Submit Request'),
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            isArabic
                ? 'يرجى التأكد من صحة البيانات قبل إرسال الطلب إلى خدمة العملاء.'
                : 'Please verify all details before submitting to Customer Service.',
            style: TextStyle(fontSize: 12.5.sp, color: AppTheme.normalGrey),
          ),
          SizedBox(height: 14.h),

          _buildSummaryCard(
            rows: [
              _buildInfoRow(isArabic ? 'رقم الحجز' : 'Booking Ref', bookingRef, isBold: true),
              _buildInfoRow(isArabic ? 'المسار' : 'Route', routeName),
              _buildInfoRow(isArabic ? 'تاريخ الرحلة' : 'Trip Date', tripTime.isNotEmpty ? "$tripDate ($tripTime)" : tripDate),
              if (res.paidPrice != null)
                _buildInfoRow(
                  isArabic ? 'المبلغ المدفوع' : 'Paid Amount',
                  "${res.paidPrice!.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                ),
              // CRITICAL: Label is "المبلغ المتوقع" NOT "المبلغ المعتمد" (Requirement 14)
              _buildInfoRow(
                translation(context)?.expectedAmount ?? (isArabic ? 'المبلغ المتوقع للاسترداد' : 'Expected Refund Amount'),
                "${elig.maxRefundableAmount.toStringAsFixed(2)} ${isArabic ? 'جنيه' : 'EGP'}",
                valueColor: const Color(0xFF15803D),
                isBold: true,
              ),
              _buildInfoRow(
                translation(context)?.paymentMethod ?? (isArabic ? 'طريقة الدفع' : 'Payment Method'),
                _formatPaymentMethod(elig.paymentMethod ?? res.paymentMethod, isArabic),
              ),
              _buildInfoRow(
                translation(context)?.refundReason ?? (isArabic ? 'سبب الطلب' : 'Reason'),
                _reasonController.text.trim(),
              ),
              _buildInfoRow(
                translation(context)?.attachments ?? (isArabic ? 'المرفقات' : 'Attachments'),
                _attachments.isNotEmpty
                    ? "${_attachments.length} ${isArabic ? 'ملف' : 'file(s)'}"
                    : (translation(context)?.noAttachments ?? (isArabic ? 'لا توجد مرفقات' : 'None')),
              ),
            ],
          ),

          SizedBox(height: 14.h),

          // Explanatory Note (Requirement 14)
          Container(
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, color: const Color(0xFFD97706), size: 18.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    translation(context)?.refundFinalAmountNotice ??
                        'القيمة النهائية للاسترداد تحدد بعد مراجعة خدمة العملاء.',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFF92400E),
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 24.h),

          // Primary Submit Button & Secondary Back Button
          SizedBox(
            width: double.infinity,
            height: 52.h,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitRequest,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                elevation: 0,
                disabledBackgroundColor: AppTheme.primary.withValues(alpha: 0.6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
              child: _isSubmitting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20.r,
                          height: 20.r,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          isArabic ? 'جاري إرسال الطلب...' : 'Submitting...',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      translation(context)?.submitRefundRequest ?? (isArabic ? 'إرسال طلب الاسترداد' : 'Submit Refund Request'),
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),

          SizedBox(height: 10.h),

          SizedBox(
            width: double.infinity,
            height: 48.h,
            child: TextButton(
              onPressed: _isSubmitting
                  ? null
                  : () {
                      setState(() {
                        _currentStep = 1;
                      });
                    },
              child: Text(
                translation(context)?.backToEdit ?? (isArabic ? 'رجوع للتعديل' : 'Back to Edit'),
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: translation(context)?.refundRequest ?? 'طلب استرداد',
        showBackButton: true,
      ),
      body: Column(
        children: [
          _buildStepIndicator(),
          Expanded(
            child: Builder(
              builder: (context) {
                switch (_currentStep) {
                  case 0:
                    return _buildStep1BookingReview(context);
                  case 1:
                    return _buildStep2Reason(context);
                  case 2:
                  default:
                    return _buildStep3Review(context);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
