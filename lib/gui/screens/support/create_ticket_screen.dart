import 'dart:io';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/customer_ticket.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'ticket_success_screen.dart';

class CreateTicketScreen extends StatefulWidget {
  final int? preselectedReservationId;
  final int? preselectedRefundRequestId;
  final String? preselectedCategory;

  const CreateTicketScreen({
    super.key,
    this.preselectedReservationId,
    this.preselectedRefundRequestId,
    this.preselectedCategory,
  });

  @override
  State<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends State<CreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String _selectedCategory = 'technical_support';
  int? _selectedReservationId;
  int? _selectedRefundRequestId;
  final List<File> _attachments = [];

  final List<TicketCategoryInfo> _fallbackCategories = [
    TicketCategoryInfo(
      key: 'booking_issue',
      nameAr: 'مشكلة في الحجز',
      description: 'مشاكل إلغاء، تعديل، أو تأكيد حجز مقعد',
      requiresReservation: true,
      requiresStartedTrip: false,
      icon: 'confirmation_number_outlined',
    ),
    TicketCategoryInfo(
      key: 'payment_issue',
      nameAr: 'مشكلة في الدفع',
      description: 'خصم مكرر، مشاكل شحن المحفظة، أو بطاقة الائتمان',
      requiresReservation: true,
      requiresStartedTrip: false,
      icon: 'payment_outlined',
    ),
    TicketCategoryInfo(
      key: 'refund_followup',
      nameAr: 'متابعة استرداد',
      description: 'الاستفسار عن حالة طلب استرداد مالي قيد المعالجة',
      requiresReservation: false,
      requiresRefundOrReservation: true,
      requiresStartedTrip: false,
      icon: 'currency_exchange_outlined',
    ),
    TicketCategoryInfo(
      key: 'subscription_issue',
      nameAr: 'مشكلة في الاشتراك',
      description: 'رصيد الرحلات، تغيير الميعاد، التجديد، أو استرداد الاشتراك',
      requiresReservation: false,
      requiresStartedTrip: false,
      icon: 'card_membership_outlined',
    ),
    TicketCategoryInfo(
      key: 'trip_service_issue',
      nameAr: 'مشكلة في الرحلة أو الخدمة',
      description: 'تأخير الحافلة، تكييف، مقاعد، مسار الرحلة',
      requiresReservation: true,
      requiresStartedTrip: true,
      icon: 'directions_bus_outlined',
    ),
    TicketCategoryInfo(
      key: 'driver_complaint',
      nameAr: 'شكوى على السائق',
      description: 'سلوك القيادة، التعامل، أو التوقف غير المجدول',
      requiresReservation: true,
      requiresStartedTrip: true,
      icon: 'person_outline',
    ),
    TicketCategoryInfo(
      key: 'technical_support',
      nameAr: 'دعم فني',
      description: 'مشكلة في التطبيق، تسجيل الدخول، أو الإشعارات',
      requiresReservation: false,
      requiresStartedTrip: false,
      icon: 'build_outlined',
    ),
    TicketCategoryInfo(
      key: 'inquiry',
      nameAr: 'استفسار',
      description: 'استفسار عن الخطوط، المواعيد، أو الأسعار',
      requiresReservation: false,
      requiresStartedTrip: false,
      icon: 'help_outline',
    ),
    TicketCategoryInfo(
      key: 'suggestion',
      nameAr: 'اقتراح',
      description: 'اقتراح خطوط جديدة أو تحسين الخدمات',
      requiresReservation: false,
      requiresStartedTrip: false,
      icon: 'lightbulb_outlined',
    ),
    TicketCategoryInfo(
      key: 'other',
      nameAr: 'أخرى',
      description: 'ملاحظات أو مواضيع أخرى',
      requiresReservation: false,
      requiresStartedTrip: false,
      icon: 'more_horiz',
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.preselectedCategory != null) {
      _selectedCategory = widget.preselectedCategory!;
    }
    _selectedReservationId = widget.preselectedReservationId;
    _selectedRefundRequestId = widget.preselectedRefundRequestId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      vm.loadEligibleContext();
    });
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  TicketCategoryInfo _getCurrentCategoryInfo(List<TicketCategoryInfo> list) {
    return list.firstWhere(
      (c) => c.key == _selectedCategory,
      orElse: () => _fallbackCategories.firstWhere((c) => c.key == _selectedCategory, orElse: () => _fallbackCategories.last),
    );
  }

  void _showAttachmentPicker() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 16.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'إرفاق ملف أو صورة',
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
                SizedBox(height: 16.h),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.primary),
                  title: const Text('التقاط صورة بالكاميرا'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final XFile? photo = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
                    if (photo != null) {
                      _addAttachment(File(photo.path));
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined, color: AppTheme.primary),
                  title: const Text('اختيار من المعرض'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                    if (image != null) {
                      _addAttachment(File(image.path));
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined, color: AppTheme.primary),
                  title: const Text('اختيار مستند PDF'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final FilePickerResult? result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf'],
                    );
                    if (result != null && result.files.single.path != null) {
                      _addAttachment(File(result.files.single.path!));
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

  void _addAttachment(File file) {
    final extension = file.path.split('.').last.toLowerCase();
    const allowed = ['jpg', 'jpeg', 'png', 'pdf', 'webp'];
    if (!allowed.contains(extension)) {
      InAppBanner.show(title: 'نوع الملف غير مدعوم. المسموح: PDF, JPG, PNG, WEBP.', type: InAppBannerType.warning);
      return;
    }
    setState(() {
      _attachments.add(file);
    });
  }

  Future<void> _submitTicket() async {
    if (!_formKey.currentState!.validate()) return;

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final catInfo = _getCurrentCategoryInfo(vm.ticketCategories.isNotEmpty ? vm.ticketCategories : _fallbackCategories);

    // Context validation
    if (catInfo.requiresReservation && (_selectedReservationId == null || _selectedReservationId! <= 0)) {
      InAppBanner.show(title: 'يرجى اختيار الحجز المعني بهذا الطلب.', type: InAppBannerType.warning);
      return;
    }

    if (catInfo.requiresRefundOrReservation &&
        (_selectedRefundRequestId == null || _selectedRefundRequestId! <= 0) &&
        (_selectedReservationId == null || _selectedReservationId! <= 0)) {
      InAppBanner.show(title: 'يرجى اختيار طلب الاسترداد أو الحجز المعني بالمتابعة.', type: InAppBannerType.warning);
      return;
    }

    FocusScope.of(context).unfocus();

    final res = await vm.submitNewCustomerTicket(
      category: _selectedCategory,
      subject: _subjectController.text.trim(),
      message: _messageController.text.trim(),
      reservationId: _selectedReservationId,
      refundRequestId: _selectedRefundRequestId,
      attachments: _attachments.isNotEmpty ? _attachments : null,
      onError: (err) {
        InAppBanner.show(title: err, type: InAppBannerType.error);
      },
    );

    if (res != null && mounted) {
      final ticketData = res['ticket'] is Map ? res['ticket'] : res;
      final int ticketId = ticketData['id'] is int ? ticketData['id'] : int.tryParse(ticketData['id'].toString()) ?? 0;
      final String ticketCode = ticketData['ticket_code']?.toString() ?? 'TCK-000000';
      final String subject = ticketData['subject']?.toString() ?? _subjectController.text.trim();
      final String categoryLabel = ticketData['category_label']?.toString() ?? catInfo.nameAr;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => TicketSuccessScreen(
            ticketId: ticketId,
            ticketCode: ticketCode,
            subject: subject,
            categoryLabel: categoryLabel,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        final categories = vm.ticketCategories.isNotEmpty ? vm.ticketCategories : _fallbackCategories;
        final currentCat = _getCurrentCategoryInfo(categories);
        final isSubmitting = vm.createTicketLoadingState.inLoading();

        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: const BeepGoAppHeader(
            title: 'إنشاء تذكرة جديدة',
            showBackButton: true,
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              children: [
                // Step 1: Category Selection
                _buildSectionHeader('1', 'نوع الطلب أو الشكوى'),
                SizedBox(height: 8.h),
                _buildCategorySelector(categories),
                SizedBox(height: 20.h),

                // Step 2: Context Selection (Reservation / Refund / Trip)
                _buildSectionHeader('2', 'سياق الطلب والربط'),
                SizedBox(height: 8.h),
                _buildContextSelector(currentCat, vm),
                SizedBox(height: 20.h),

                // Step 3: Subject
                _buildSectionHeader('3', 'عنوان التذكرة'),
                SizedBox(height: 8.h),
                TextFormField(
                  controller: _subjectController,
                  style: TextStyle(fontSize: 14.sp),
                  decoration: InputDecoration(
                    hintText: 'مثال: تأخر في موعد الرحلة، استفسار عن الاشتراك...',
                    hintStyle: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: const BorderSide(color: AppTheme.lightGrey),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'يرجى إدخال عنوان التذكرة';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 20.h),

                // Step 4: Message
                _buildSectionHeader('4', 'وصف المشكلة أو التفاصيل'),
                SizedBox(height: 8.h),
                TextFormField(
                  controller: _messageController,
                  minLines: 4,
                  maxLines: 7,
                  maxLength: 2000,
                  style: TextStyle(fontSize: 14.sp),
                  decoration: InputDecoration(
                    hintText: 'اكتب تفاصيل طلبك أو استفسارك هنا بكل وضوح لمساعدتنا في خدمتك سريعاً...',
                    hintStyle: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: const BorderSide(color: AppTheme.lightGrey),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                    ),
                    contentPadding: EdgeInsets.all(14.r),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'يرجى كتابة نص الرسالة أو وصف المشكلة';
                    }
                    if (val.trim().length < 10) {
                      return 'يرجى كتابة وصف تفصيلي (10 أحرف على الأقل)';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 20.h),

                // Step 5: Attachments
                _buildSectionHeader('5', 'المرفقات (اختياري)'),
                SizedBox(height: 8.h),
                _buildAttachmentsSection(),
                SizedBox(height: 28.h),

                // Submit Button
                ElevatedButton(
                  onPressed: isSubmitting ? null : _submitTicket,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
          foregroundColor: AppTheme.primary,
                    minimumSize: Size(double.infinity, 54.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    elevation: 2,
                  ),
                  child: isSubmitting
                      ? SizedBox(
                          width: 24.r,
                          height: 24.r,
                          child: const CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2.5),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.send_rounded, color: AppTheme.primary, size: 20.sp),
                            SizedBox(width: 8.w),
                            Text(
                              'إرسال التذكرة',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                ),
                SizedBox(height: 24.h),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(String number, String title) {
    return Row(
      children: [
        Container(
          width: 22.r,
          height: 22.r,
          decoration: const BoxDecoration(
            color: AppTheme.primary,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySelector(List<TicketCategoryInfo> categories) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Column(
        children: categories.map((cat) {
          final isSelected = cat.key == _selectedCategory;

          return InkWell(
            onTap: () {
              setState(() {
                _selectedCategory = cat.key;
                // If new category requires completed trip, verify reservation
                if (cat.requiresStartedTrip) {
                  _selectedRefundRequestId = null;
                }
              });
            },
            borderRadius: BorderRadius.circular(14.r),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: cat == categories.last ? Colors.transparent : const Color(0xFFF1F5F9),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.primary : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(
                      cat.iconData,
                      size: 20.sp,
                      color: isSelected ? Colors.white : AppTheme.primary,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat.nameAr,
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected ? AppTheme.primary : Colors.black87,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          cat.description,
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: AppTheme.normalGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Radio<String>(
                    value: cat.key,
                    groupValue: _selectedCategory,
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedCategory = val;
                        });
                      }
                    },
                    activeColor: AppTheme.primary,
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildContextSelector(TicketCategoryInfo currentCat, ThisApplicationViewModel vm) {
    if (vm.eligibleContextLoadingState.inLoading()) {
      return Container(
        padding: EdgeInsets.all(20.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppTheme.lightGrey),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }

    // Refund follow-up mode
    if (currentCat.key == 'refund_followup') {
      return _buildRefundFollowupSelector(vm);
    }

    // Reservation required or optional
    final eligibleResList = currentCat.requiresStartedTrip
        ? vm.eligibleReservations.where((r) => r.canComplainTrip).toList()
        : vm.eligibleReservations;

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (currentCat.requiresStartedTrip) ...[
            Container(
              padding: EdgeInsets.all(10.r),
              margin: EdgeInsets.only(bottom: 10.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16.sp, color: const Color(0xFFB45309)),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'شكاوى الرحلة والسائق تُقبل فقط على الرحلات التي بدأت أو اكتملت.',
                      style: TextStyle(fontSize: 11.sp, color: const Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (!currentCat.requiresReservation) ...[
            RadioListTile<int?>(
              value: null,
              groupValue: _selectedReservationId,
              title: Text('طلب عام (بدون ربط بحجز محدد)', style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold)),
              subtitle: Text('للاستفسارات العامة والملاحظات الفنية', style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey)),
              onChanged: (val) {
                setState(() {
                  _selectedReservationId = null;
                });
              },
              activeColor: AppTheme.primary,
              contentPadding: EdgeInsets.zero,
            ),
            Divider(color: AppTheme.lightGrey),
          ],

          if (eligibleResList.isEmpty && vm.eligibleContextLoadingState.loadError == 1) ...[
            // the bookings request failed: say so and offer a retry (not "you have no bookings")
            Row(
              children: [
                Expanded(
                  child: Text(
                    'تعذّر تحميل حجوزاتك الآن.',
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                  ),
                ),
                TextButton(
                  onPressed: () => vm.loadEligibleContext(),
                  child: Text('إعادة المحاولة',
                      style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: AppTheme.primary)),
                ),
              ],
            ),
          ] else if (eligibleResList.isEmpty && currentCat.requiresReservation) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: Text(
                currentCat.requiresStartedTrip
                    ? 'لا توجد لديك رحلات بدأت أو مكتملة حالياً مؤهلة للشكوى.'
                    : 'لا توجد حجوزات يمكن ربطها بهذا الطلب.',
                style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
              ),
            ),
          ] else if (eligibleResList.isEmpty) ...[
            // general requests don't need a booking: nothing more to say
          ] else ...[
            Text(
              currentCat.requiresReservation ? 'اختر الحجز المعني بالطلب: *' : 'أو اختر حجزاً مرتبطاً بالطلب (اختياري):',
              style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 8.h),
            ...eligibleResList.map((res) {
              final isSelected = _selectedReservationId == res.id;

              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: isSelected ? AppTheme.primary : AppTheme.lightGrey,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: RadioListTile<int?>(
                  value: res.id,
                  groupValue: _selectedReservationId,
                  onChanged: (val) {
                    setState(() {
                      _selectedReservationId = val;
                    });
                  },
                  activeColor: AppTheme.primary,
                  title: Text(
                    res.routeName,
                    style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 2.h),
                      Text(
                        'تذكرة #${res.ticketNumber} • ${res.tripDate}',
                        style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                      ),
                      if (res.driverName != null) ...[
                        Text(
                          'السائق: ${res.driverName}',
                          style: TextStyle(fontSize: 11.sp, color: AppTheme.primary),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildRefundFollowupSelector(ThisApplicationViewModel vm) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'اختر طلب الاسترداد المعني بالمتابعة: *',
            style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
          ),
          SizedBox(height: 8.h),
          if (vm.eligibleRefundRequests.isEmpty) ...[
            Text(
              'لا توجد طلبات استرداد مسجلة، يمكنك اختيار حجز لمتابعة استرداده بدلاً من ذلك.',
              style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
            ),
            SizedBox(height: 8.h),
            ...vm.eligibleReservations.map((res) {
              final isSelected = _selectedReservationId == res.id;
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: isSelected ? AppTheme.primary : AppTheme.lightGrey,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: RadioListTile<int?>(
                  value: res.id,
                  groupValue: _selectedReservationId,
                  title: Text(res.routeName, style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold)),
                  subtitle: Text('حجز #${res.ticketNumber} • ${res.tripDate}', style: TextStyle(fontSize: 11.sp)),
                  onChanged: (val) {
                    setState(() {
                      _selectedReservationId = val;
                      _selectedRefundRequestId = null;
                    });
                  },
                  activeColor: AppTheme.primary,
                ),
              );
            }),
          ] else ...[
            ...vm.eligibleRefundRequests.map((rf) {
              final isSelected = _selectedRefundRequestId == rf.id;
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: isSelected ? AppTheme.primary : AppTheme.lightGrey,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: RadioListTile<int?>(
                  value: rf.id,
                  groupValue: _selectedRefundRequestId,
                  onChanged: (val) {
                    setState(() {
                      _selectedRefundRequestId = val;
                      _selectedReservationId = null;
                    });
                  },
                  activeColor: AppTheme.primary,
                  title: Text(
                    'طلب رقم: ${rf.requestCode}',
                    style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                  subtitle: Text(
                    'المبلغ: ${rf.requestedAmount?.toStringAsFixed(2) ?? ""} ر.س • الحالة: ${rf.status}',
                    style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildAttachmentsSection() {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _showAttachmentPicker,
            borderRadius: BorderRadius.circular(10.r),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 14.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: AppTheme.primary.withOpacity(0.3), style: BorderStyle.solid),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_photo_alternate_outlined, color: AppTheme.primary, size: 20.sp),
                  SizedBox(width: 8.w),
                  Text(
                    'إضافة صورة أو مستند PDF',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_attachments.isNotEmpty) ...[
            SizedBox(height: 12.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: _attachments.map((f) {
                return Chip(
                  avatar: const Icon(Icons.attach_file, size: 16),
                  label: Text(
                    f.path.split(Platform.pathSeparator).last,
                    style: TextStyle(fontSize: 11.sp),
                  ),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  onDeleted: () {
                    setState(() {
                      _attachments.remove(f);
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
