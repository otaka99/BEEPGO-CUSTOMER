import 'dart:io';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/customer_ticket.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

class TicketDetailScreen extends StatefulWidget {
  final int ticketId;

  const TicketDetailScreen({
    super.key,
    required this.ticketId,
  });

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final List<File> _pendingAttachments = [];
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _loadData() {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    vm.loadTicketDetail(widget.ticketId);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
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
      _pendingAttachments.add(file);
    });
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty && _pendingAttachments.isEmpty) return;

    setState(() {
      _isSending = true;
    });

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final success = await vm.sendTicketReply(
      ticketId: widget.ticketId,
      message: text.isNotEmpty ? text : 'تم إرفاق ملف من العميل',
      attachments: _pendingAttachments.isNotEmpty ? List.from(_pendingAttachments) : null,
      onError: (err) {
        InAppBanner.show(title: err, type: InAppBannerType.error);
      },
    );

    if (mounted) {
      setState(() {
        _isSending = false;
        if (success) {
          _replyController.clear();
          _pendingAttachments.clear();
          _scrollToBottom();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        final isLoading = vm.ticketDetailLoadingState.inLoading();
        final detail = vm.selectedTicketDetail;

        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: BeepGoAppHeader(
            title: detail != null ? detail.ticketCode : 'تفاصيل التذكرة',
            showBackButton: true,
          ),
          body: isLoading && detail == null
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                )
              : detail == null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.error_outline, size: 48.sp, color: Colors.grey),
                          SizedBox(height: 12.h),
                          Text(
                            vm.ticketDetailLoadingState.error ?? 'تعذر تحميل بيانات التذكرة',
                            style: TextStyle(fontSize: 14.sp, color: AppTheme.normalGrey),
                          ),
                          SizedBox(height: 16.h),
                          ElevatedButton(
                            onPressed: _loadData,
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.gold,
          foregroundColor: AppTheme.primary),
                            child: const Text('إعادة المحاولة', style: TextStyle(color: AppTheme.primary)),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async => _loadData(),
                      color: AppTheme.primary,
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView(
                              controller: _scrollController,
                              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                              children: [
                                // Top status & category card
                                _buildTopHeaderCard(detail),
                                SizedBox(height: 12.h),

                                // Waiting customer alert banner
                                if (detail.isWaitingCustomer) ...[
                                  _buildWaitingCustomerBanner(),
                                  SizedBox(height: 12.h),
                                ],

                                // Linked context card (booking or refund)
                                if (detail.reservation != null) ...[
                                  _buildLinkedBookingCard(detail.reservation!),
                                  SizedBox(height: 12.h),
                                ],
                                if (detail.refundRequest != null) ...[
                                  _buildLinkedRefundCard(detail.refundRequest!),
                                  SizedBox(height: 12.h),
                                ],

                                // Attachments card if any
                                if (detail.attachments.isNotEmpty) ...[
                                  _buildAttachmentsCard(detail.attachments),
                                  SizedBox(height: 12.h),
                                ],

                                // Section title
                                Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8.h),
                                  child: Row(
                                    children: [
                                      Icon(Icons.forum_outlined, size: 20.sp, color: AppTheme.primary),
                                      SizedBox(width: 8.w),
                                      Text(
                                        'سجل المحادثة والردود',
                                        style: TextStyle(
                                          fontSize: 15.sp,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Messages thread
                                if (detail.messages.isEmpty) ...[
                                  Container(
                                    padding: EdgeInsets.all(16.r),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12.r),
                                      border: Border.all(color: AppTheme.lightGrey),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'لا توجد رسائل إضافية حتى الآن.',
                                        style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
                                      ),
                                    ),
                                  ),
                                ] else ...[
                                  ...detail.messages.map((m) => _buildMessageBubble(m)),
                                ],
                                SizedBox(height: 16.h),
                              ],
                            ),
                          ),

                          // Bottom Composer
                          _buildBottomComposer(detail),
                        ],
                      ),
                    ),
        );
      },
    );
  }

  Widget _buildTopHeaderCard(CustomerTicketDetail detail) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  detail.ticketCode,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: detail.statusBgColor,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  detail.customerStatusLabel,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: detail.statusTextColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            detail.subject,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: AppTheme.gold.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: Text(
                  detail.categoryLabel,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              const Spacer(),
              if (detail.createdAt != null)
                Text(
                  detail.createdAt!,
                  style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingCustomerBanner() {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFF87171), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: const Color(0xFFDC2626), size: 22.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'خدمة العملاء بانتظار ردك',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFDC2626),
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  'فريق خدمة العملاء يحتاج إلى معلومات إضافية منك لمتابعة طلبك. يرجى إضافة ردك بالأسفل.',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(0xFF991B1B),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkedBookingCard(EligibleReservation res) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.confirmation_number_outlined, size: 18.sp, color: AppTheme.primary),
              SizedBox(width: 8.w),
              Text(
                'الحجز المرتبط',
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
              ),
              const Spacer(),
              Text(
                '#${res.ticketNumber}',
                style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: AppTheme.normalGrey),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            res.routeName,
            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          SizedBox(height: 4.h),
          Row(
            children: [
              Icon(Icons.calendar_today_outlined, size: 14.sp, color: AppTheme.normalGrey),
              SizedBox(width: 4.w),
              Text(
                '${res.tripDate} ${res.tripTime ?? ""}',
                style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
              ),
              if (res.driverName != null) ...[
                SizedBox(width: 12.w),
                Icon(Icons.person_outline, size: 14.sp, color: AppTheme.normalGrey),
                SizedBox(width: 4.w),
                Text(
                  'السائق: ${res.driverName}',
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLinkedRefundCard(EligibleRefundRequest ref) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.r),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2FE),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(Icons.currency_exchange_outlined, color: const Color(0xFF0369A1), size: 20.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'طلب الاسترداد المرتبط: ${ref.requestCode}',
                  style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
                SizedBox(height: 2.h),
                Text(
                  'المبلغ المطلوب: ${ref.requestedAmount?.toStringAsFixed(2) ?? ""} ر.س',
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentsCard(List<CustomerTicketAttachment> attachments) {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.attach_file_rounded, size: 18.sp, color: AppTheme.primary),
              SizedBox(width: 8.w),
              Text(
                'المرفقات (${attachments.length})',
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: attachments.map((att) {
              return InkWell(
                onTap: () async {
                  if (att.downloadUrl.isNotEmpty) {
                    final uri = Uri.parse(att.downloadUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  }
                },
                borderRadius: BorderRadius.circular(8.r),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: AppTheme.lightGrey),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        att.isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined,
                        size: 16.sp,
                        color: AppTheme.primary,
                      ),
                      SizedBox(width: 6.w),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 160.w),
                        child: Text(
                          att.originalName,
                          style: TextStyle(fontSize: 12.sp, color: Colors.black87),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      Icon(Icons.download_rounded, size: 14.sp, color: AppTheme.normalGrey),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(CustomerTicketMessage msg) {
    final isMe = msg.isCustomer;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                msg.senderName,
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                  color: isMe ? AppTheme.primary : AppTheme.normalGrey,
                ),
              ),
              if (msg.createdAt != null) ...[
                SizedBox(width: 6.w),
                Text(
                  msg.createdAt!,
                  style: TextStyle(fontSize: 10.sp, color: Colors.grey.shade500),
                ),
              ],
            ],
          ),
          SizedBox(height: 4.h),
          Container(
            constraints: BoxConstraints(maxWidth: 280.w),
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: isMe ? AppTheme.primary : Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14.r),
                topRight: Radius.circular(14.r),
                bottomLeft: Radius.circular(isMe ? 14.r : 2.r),
                bottomRight: Radius.circular(isMe ? 2.r : 14.r),
              ),
              border: isMe ? null : Border.all(color: AppTheme.lightGrey),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              msg.message,
              style: TextStyle(
                fontSize: 14.sp,
                color: isMe ? Colors.white : Colors.black87,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomComposer(CustomerTicketDetail detail) {
    if (detail.isClosed) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppTheme.lightGrey)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, size: 18.sp, color: AppTheme.normalGrey),
            SizedBox(width: 8.w),
            Text(
              'هذه التذكرة مغلقة ولا يمكن إضافة ردود جديدة.',
              style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preview attached files
            if (_pendingAttachments.isNotEmpty) ...[
              Wrap(
                spacing: 8.w,
                runSpacing: 4.h,
                children: _pendingAttachments.map((f) {
                  return Chip(
                    label: Text(
                      f.path.split(Platform.pathSeparator).last,
                      style: TextStyle(fontSize: 11.sp),
                    ),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () {
                      setState(() {
                        _pendingAttachments.remove(f);
                      });
                    },
                  );
                }).toList(),
              ),
              SizedBox(height: 6.h),
            ],

            Row(
              children: [
                IconButton(
                  onPressed: _showAttachmentPicker,
                  icon: const Icon(Icons.attach_file_rounded, color: AppTheme.primary),
                  tooltip: 'إرفاق ملف',
                ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: AppTheme.lightGrey),
                    ),
                    child: TextField(
                      controller: _replyController,
                      minLines: 1,
                      maxLines: 4,
                      style: TextStyle(fontSize: 14.sp),
                      decoration: InputDecoration(
                        hintText: 'اكتب ردك هنا...',
                        hintStyle: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                CircleAvatar(
                  radius: 22.r,
                  backgroundColor: AppTheme.primary,
                  child: _isSending
                      ? SizedBox(
                          width: 20.r,
                          height: 20.r,
                          child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : IconButton(
                          onPressed: _sendReply,
                          icon: Icon(Icons.send_rounded, color: Colors.white, size: 18.sp),
                          padding: EdgeInsets.zero,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
