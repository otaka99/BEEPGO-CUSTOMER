import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/private_car_request.dart';
import 'package:beepgo_customer/gui/screens/private_car_request_details_screen.dart';
import 'package:beepgo_customer/utils/tools.dart';

class MyCarRequestsPlaceholderScreen extends StatefulWidget {
  const MyCarRequestsPlaceholderScreen({Key? key}) : super(key: key);

  @override
  State<MyCarRequestsPlaceholderScreen> createState() => _MyCarRequestsPlaceholderScreenState();
}

class _MyCarRequestsPlaceholderScreenState extends State<MyCarRequestsPlaceholderScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchRequests();
    });
  }

  void _fetchRequests() {
    Provider.of<ThisApplicationViewModel>(context, listen: false).fetchPrivateCarRequests();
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

  @override
  Widget build(BuildContext context) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final vm = Provider.of<ThisApplicationViewModel>(context);

    final isLoading = vm.privateCarRequestsLoadingState.inLoading();
    final hasError = vm.privateCarRequestsLoadingState.loadError == 1;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: l10n?.carRequests ?? "Car Requests",
        showBackButton: true,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _fetchRequests();
        },
        color: AppTheme.primary,
        child: Builder(
          builder: (context) {
            if (isLoading && vm.privateCarRequests.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

            if (hasError && vm.privateCarRequests.isEmpty) {
              return _buildErrorState(vm.privateCarRequestsLoadingState.error ?? '');
            }

            if (vm.privateCarRequests.isEmpty) {
              return _buildEmptyState();
            }

            return ListView.builder(
              padding: EdgeInsets.all(16.w),
              itemCount: vm.privateCarRequests.length,
              itemBuilder: (context, index) {
                final request = vm.privateCarRequests[index];
                return _buildRequestCard(request);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildRequestCard(PrivateCarRequest request) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final isTrip = request.requestType == 'private_car';
    final cardTitle = isTrip 
        ? (l10n?.privateTripRequest ?? "Private Trip Request")
        : (l10n?.carContractRequest ?? "Car Contract Request");

    final statusColor = _getStatusColor(request.status);
    final statusText = _getStatusText(request.status, context);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PrivateCarRequestDetailsScreen(requestId: request.id),
          ),
        ).then((_) => _fetchRequests()); // refresh list on return
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 16.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Request Type & Status Tag
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    cardTitle,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            Divider(height: 24.h, color: AppTheme.veryLightGrey),

            // Metadata fields based on request type
            if (isTrip) ...[
              // Pickup Address
              Row(
                children: [
                  Icon(Icons.location_on_rounded, size: 16.sp, color: AppTheme.gold),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      request.pickupAddress ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              // Dropoff Address
              Row(
                children: [
                  Icon(Icons.flag_rounded, size: 16.sp, color: AppTheme.primary),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      request.dropoffAddress ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              // Date & Time
              Row(
                children: [
                  Icon(Icons.access_time_rounded, size: 16.sp, color: AppTheme.normalGrey),
                  SizedBox(width: 8.w),
                  Text(
                    "${request.tripDate ?? ''}  |  ${request.departureTime?.substring(0, 5) ?? ''}",
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                  ),
                ],
              ),
            ] else ...[
              // Company details
              Row(
                children: [
                  Icon(Icons.business_rounded, size: 16.sp, color: AppTheme.normalGrey),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      "${request.companyName ?? ''} (${request.carsCount ?? 1} ${isRtl ? 'سيارات' : 'cars'})",
                      style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              // Duration
              Row(
                children: [
                  Icon(Icons.date_range_rounded, size: 16.sp, color: AppTheme.normalGrey),
                  SizedBox(width: 8.w),
                  Text(
                    "${l10n?.contractDuration ?? 'Duration'}: ${request.contractDuration ?? ''}",
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                  ),
                ],
              ),
            ],

            // Car type info if present
            if (request.carType != null) ...[
              SizedBox(height: 8.h),
              Row(
                children: [
                  Icon(Icons.directions_car_rounded, size: 16.sp, color: AppTheme.normalGrey),
                  SizedBox(width: 8.w),
                  Text(
                    request.carType!.getLocalizedName(context),
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.darkGrey),
                  ),
                ],
              ),
            ],

            // Price section
            if (request.adminPrice != null && request.adminPrice! > 0) ...[
              Divider(height: 24.h, color: AppTheme.veryLightGrey),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n?.offerPrice ?? "Offer Price",
                    style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                  ),
                  Text(
                    _formatPrice(request.adminPrice!, context),
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: 120.h),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.assignment_turned_in_rounded,
                size: 64.sp,
                color: AppTheme.normalGrey.withOpacity(0.3),
              ),
              SizedBox(height: 16.h),
              Text(
                isRtl ? "لا توجد طلبات حالية" : "No requests found",
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              SizedBox(height: 8.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 32.w),
                child: Text(
                  isRtl 
                      ? "لم تقم بتقديم أي طلبات لحجز سيارات خاصة بعد."
                      : "You have not submitted any private car booking requests yet.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.normalGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(String error) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: 120.h),
        Center(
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
                onPressed: _fetchRequests,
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
      ],
    );
  }
}
