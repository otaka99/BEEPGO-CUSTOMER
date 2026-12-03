import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/private_car_request.dart';
import 'package:beepgo_customer/gui/screens/wallet_screen.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:beepgo_customer/utils/tools.dart';

class PrivateCarRequestDetailsScreen extends StatefulWidget {
  final int requestId;

  const PrivateCarRequestDetailsScreen({Key? key, required this.requestId}) : super(key: key);

  @override
  State<PrivateCarRequestDetailsScreen> createState() => _PrivateCarRequestDetailsScreenState();
}

class _PrivateCarRequestDetailsScreenState extends State<PrivateCarRequestDetailsScreen> {
  PrivateCarRequest? _request;
  bool _isLoadingDetails = true;
  String? _errorMessage;
  bool _isPaying = false;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoadingDetails = true;
      _errorMessage = null;
    });

    try {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final details = await vm.fetchPrivateCarRequestDetails(widget.requestId);
      setState(() {
        _request = details;
        _isLoadingDetails = false;
      });
    } catch (e) {
      debugPrint("Error loading request details: $e");
      setState(() {
        _errorMessage = e.toString().replaceAll("Exception: ", "");
        _isLoadingDetails = false;
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'awaiting_payment':
        return AppTheme.primary;
      case 'confirmed':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      case 'completed':
        return Colors.teal;
      default:
        return AppTheme.primary;
    }
  }

  String _getStatusText(String status, BuildContext context) {
    final l10n = translation(context);
    switch (status) {
      case 'pending':
        return l10n?.waitingForOffer ?? "Waiting for offer";
      case 'awaiting_payment':
        return l10n?.offerSent ?? "Offer sent";
      case 'confirmed':
        return l10n?.paid ?? "Paid";
      case 'rejected':
        return l10n?.rejected ?? "Rejected";
      case 'cancelled':
        return l10n?.cancelled ?? "Cancelled";
      case 'completed':
        return l10n?.completed ?? "Completed";
      default:
        return status;
    }
  }

  String _formatPrice(double price, BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final formattedPrice = price.toStringAsFixed(0);
    if (isRtl) {
      return "$formattedPrice جنيه";
    }
    return "EGP $formattedPrice";
  }

  Future<void> _handlePayment() async {
    final l10n = translation(context);
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);

    if (_request == null || _request!.adminPrice == null) return;

    final offerPrice = _request!.adminPrice!;
    final userWallet = vm.currentUser?.wallet ?? 0.0;

    // 1. Check local balance
    if (userWallet < offerPrice) {
      _showInsufficientBalanceDialog(offerPrice, userWallet);
      return;
    }

    // 2. Show Confirmation Dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Text(l10n?.confirmPayment ?? "Confirm Payment", style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
        content: Text(
          l10n?.confirmPaymentMsg ?? "Do you want to pay the offer amount from your wallet?",
          style: TextStyle(fontSize: 14.sp, color: AppTheme.darkGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(Directionality.of(context) == TextDirection.rtl ? "إلغاء" : "Cancel", style: TextStyle(color: AppTheme.normalGrey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            child: Text(Directionality.of(context) == TextDirection.rtl ? "تأكيد" : "Confirm", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isPaying = true;
    });

    try {
      final response = await vm.payPrivateCarRequest(widget.requestId);
      if (response['success'] == true) {
        Fluttertoast.showToast(msg: l10n?.paymentSuccessMsg ?? "Payment completed successfully");
        _loadDetails(); // Reload request details to show confirmed/paid status
      } else {
        throw Exception(response['message'] ?? "Payment failed");
      }
    } catch (e) {
      debugPrint("Payment processing error: $e");
      String errorMsg = e.toString().replaceAll("Exception: ", "");
      if (errorMsg.toLowerCase().contains("insufficient")) {
        _showInsufficientBalanceDialog(offerPrice, userWallet);
      } else {
        Fluttertoast.showToast(msg: errorMsg);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPaying = false;
        });
      }
    }
  }

  void _showInsufficientBalanceDialog(double offerPrice, double currentWallet) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24.sp),
            SizedBox(width: 8.w),
            Text(
              l10n?.insufficientWalletBalance ?? "Insufficient wallet balance",
              style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isRtl 
                  ? "رصيدك الحالي غير كافٍ لإتمام عملية الدفع."
                  : "Your current wallet balance is not enough to complete this payment.",
              style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey),
            ),
            SizedBox(height: 12.h),
            Text(
              "${isRtl ? 'قيمة العرض:' : 'Offer Price:'} ${_formatPrice(offerPrice, context)}",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 4.h),
            Text(
              "${isRtl ? 'رصيد المحفظة الحالي:' : 'Current Wallet:'} ${_formatPrice(currentWallet, context)}",
              style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isRtl ? "إلغاء" : "Cancel", style: TextStyle(color: AppTheme.normalGrey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx); // Close dialog
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const WalletScreen(),
                ),
              ).then((_) => setState(() {})); // reload wallet balance display on return
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.gold,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            child: Text(isRtl ? "شحن المحفظة" : "Top Up Wallet", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: l10n?.requestDetails ?? "Request Details",
        showBackButton: true,
      ),
      body: Builder(
        builder: (context) {
          if (_isLoadingDetails) {
            return const Center(child: CircularProgressIndicator());
          }

          if (_errorMessage != null) {
            return _buildErrorState(_errorMessage!);
          }

          if (_request == null) {
            return const Center(child: Text("No details found."));
          }

          return _buildContent(_request!);
        },
      ),
    );
  }

  Widget _buildContent(PrivateCarRequest request) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final isTrip = request.requestType == 'private_car';
    final requestTitle = isTrip 
        ? (l10n?.privateTripRequest ?? "Private Trip Request")
        : (l10n?.carContractRequest ?? "Car Contract Request");

    final statusColor = _getStatusColor(request.status);
    final statusText = _getStatusText(request.status, context);

    // Show Pay button only if awaiting_payment, unpaid, and adminPrice > 0
    final showPayButton = request.status == 'awaiting_payment' && 
                          request.paymentStatus == 'unpaid' &&
                          request.adminPrice != null &&
                          request.adminPrice! > 0;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(16.w),
            children: [
              // 1. Overview Card (ID, Status, Payment Status)
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "${isRtl ? 'طلب رقم' : 'Request #'} ${request.id}",
                          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            statusText,
                            style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold, color: statusColor),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      "${isRtl ? 'تاريخ الطلب:' : 'Requested on:'} ${request.createdAt.split('T').first}",
                      style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                    ),
                    SizedBox(height: 12.h),
                    Row(
                      children: [
                        Text(
                          "${isRtl ? 'حالة الدفع:' : 'Payment:'} ",
                          style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey),
                        ),
                        Text(
                          request.paymentStatus == 'paid' 
                              ? (l10n?.paid ?? "Paid")
                              : (l10n?.unpaid ?? "Unpaid"),
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: request.paymentStatus == 'paid' ? Colors.green : Colors.red,
                          ),
                        ),
                        if (request.paymentReference != null) ...[
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              "(${request.paymentReference})",
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // 2. Specific details (Trip details or Contract details)
              Text(
                isRtl ? "تفاصيل الطلب" : "Request Details",
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
              ),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isTrip) ...[
                      _buildDetailRow(Icons.location_on_rounded, l10n?.pickupAddress ?? "Pickup Address", request.pickupAddress ?? '', iconColor: AppTheme.gold),
                      _buildDetailRow(Icons.flag_rounded, l10n?.dropoffAddress ?? "Dropoff Address", request.dropoffAddress ?? '', iconColor: AppTheme.primary),
                      _buildDetailRow(Icons.calendar_today_rounded, l10n?.tripDate ?? "Trip Date", request.tripDate ?? ''),
                      _buildDetailRow(Icons.access_time_rounded, l10n?.departureTime ?? "Departure Time", request.departureTime?.substring(0, 5) ?? ''),
                      _buildDetailRow(Icons.swap_calls_rounded, l10n?.tripType ?? "Trip Type", request.tripType == 'round_trip' ? (l10n?.roundTrip ?? 'Round Trip') : (l10n?.oneWay ?? 'One Way')),
                      if (request.tripType == 'round_trip')
                        _buildDetailRow(Icons.access_time_rounded, l10n?.returnTime ?? "Return Time", request.returnTime?.substring(0, 5) ?? ''),
                      if (request.customerNotes != null)
                        _buildDetailRow(Icons.notes_rounded, l10n?.notes ?? "Notes", request.customerNotes ?? ''),
                    ] else ...[
                      _buildDetailRow(Icons.date_range_rounded, l10n?.contractDuration ?? "Contract Duration", request.contractDuration ?? ''),
                      _buildDetailRow(Icons.business_rounded, l10n?.companyName ?? "Company Name", request.companyName ?? ''),
                      _buildDetailRow(Icons.person_outline_rounded, l10n?.contactPersonName ?? "Contact Person Name", request.contactPersonName ?? ''),
                      _buildDetailRow(Icons.phone_android_rounded, l10n?.contactPhone ?? "Contact Phone", request.contactPhone ?? ''),
                      _buildDetailRow(Icons.directions_car_rounded, l10n?.carsCount ?? "Cars Count", request.carsCount?.toString() ?? '1'),
                      if (request.serviceArea != null)
                        _buildDetailRow(Icons.map_rounded, l10n?.serviceArea ?? "Service Area", request.serviceArea ?? ''),
                      if (request.contractStartDate != null)
                        _buildDetailRow(Icons.calendar_today_rounded, l10n?.contractStartDate ?? "Contract Start Date", request.contractStartDate ?? ''),
                      if (request.contractNotes != null)
                        _buildDetailRow(Icons.notes_rounded, l10n?.contractNotes ?? "Contract Notes", request.contractNotes ?? ''),
                    ],
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // 3. Vehicle Information if selected
              if (request.carType != null || request.car != null) ...[
                Text(
                  isRtl ? "معلومات السيارة" : "Vehicle Details",
                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: AppTheme.veryLightGrey),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (request.carType != null)
                        _buildDetailRow(Icons.class_rounded, l10n?.carType ?? "Car Type", request.carType!.getLocalizedName(context)),
                      if (request.car != null)
                        _buildDetailRow(Icons.directions_car_rounded, l10n?.car ?? "Car", "${request.car!.getLocalizedName(context)} (${request.car!.getSubtitle(context)})"),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
              ],

              // 4. Admin Offer Details
              if (request.adminPrice != null && request.adminPrice! > 0) ...[
                Text(
                  l10n?.offerPrice ?? "Offer Price",
                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n?.tripPrice ?? "Trip Price",
                            style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey),
                          ),
                          Text(
                            _formatPrice(request.adminPrice!, context),
                            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                          ),
                        ],
                      ),
                      if (request.adminNotes != null && request.adminNotes!.isNotEmpty) ...[
                        Divider(height: 24.h, color: AppTheme.primary.withOpacity(0.2)),
                        Text(
                          isRtl ? "ملاحظات الإدارة:" : "Admin Notes:",
                          style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold, color: AppTheme.darkGrey),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          request.adminNotes!,
                          style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 24.h),
              ],
            ],
          ),
        ),

        // Pay button container at bottom
        if (showPayButton)
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4)),
              ],
            ),
            child: SafeArea(
              child: ElevatedButton(
                onPressed: _isPaying ? null : _handlePayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  disabledBackgroundColor: AppTheme.normalGrey,
                  minimumSize: Size(double.infinity, 48.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: _isPaying
                    ? SizedBox(
                        width: 24.r,
                        height: 24.r,
                        child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(
                        l10n?.payFromWallet ?? "Pay from Wallet",
                        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value, {Color? iconColor}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16.sp, color: iconColor ?? AppTheme.normalGrey),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                ),
                SizedBox(height: 2.h),
                Text(
                  value,
                  style: TextStyle(fontSize: 13.sp, color: AppTheme.darkGrey, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 48.sp, color: AppTheme.error),
            SizedBox(height: 12.h),
            Text(
              l10n?.errorOccurred ?? "Something went wrong, please try again",
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.normalGrey, fontSize: 13.sp),
            ),
            SizedBox(height: 12.h),
            ElevatedButton(
              onPressed: _loadDetails,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
              ),
              child: Text(isRtl ? "إعادة المحاولة" : "Retry"),
            ),
          ],
        ),
      ),
    );
  }
}
