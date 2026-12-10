import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'pay_for_trip_screen.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/gui/widgets/subscription_payment_summary_card.dart';

class RegularSubscriptionConfirmScreen extends StatelessWidget {
  final SubscriptionSelectionState state;

  const RegularSubscriptionConfirmScreen({
    super.key,
    required this.state,
  });

  String _formatAmount(double val) {
    if ((val - val.roundToDouble()).abs() < 0.005) {
      return val.round().toString();
    }
    return val.toStringAsFixed(2);
  }

  String _formatCurrency(double val, bool isRtl) {
    final formatted = _formatAmount(val);
    return isRtl ? '$formatted ج.م' : 'EGP $formatted';
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final plan = state.selectedPlan;

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final quote = vm.subscriptionQuote;

    // Authoritative price values from backend quote
    final double basePrice = quote?.subtotalPrice ?? quote?.subtotal ?? 0.0;
    final double discountPct = quote?.discountPercent ?? plan.discountPercent ?? 0.0;
    final double discount = quote?.discountAmount ?? 0.0;
    final double total = quote?.totalPrice ?? quote?.price ?? 0.0;
    final int ridesCount = quote?.ridesLimit ?? plan.effectiveRidesLimit;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            isRtl ? Icons.arrow_forward : Icons.arrow_back,
            color: AppTheme.primary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          translation(context)?.confirmSubscription ?? (isRtl ? "تأكيد الاشتراك" : "Confirm Subscription"),
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Stepper progress indicator ────────────────────────────────────
            Container(
              color: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 24.w),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStepperNode("1", translation(context)?.progressStepChoose ?? (isRtl ? "اختر" : "Choose"), isCompleted: true),
                  _buildStepperLine(isCompleted: true),
                  _buildStepperNode("2", translation(context)?.progressStepCustomize ?? (isRtl ? "تخصيص" : "Customize"), isCompleted: true),
                  _buildStepperLine(isCompleted: true),
                  _buildStepperNode("3", translation(context)?.progressStepReview ?? (isRtl ? "مراجعة" : "Review"), isActive: true),
                ],
              ),
            ),

            SizedBox(height: 16.h),

            // ── Subscription Details Summary Card ─────────────────────────────
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: SubscriptionPaymentSummaryCard(
                subscriptionState: state,
                quote: quote,
              ),
            ),

            SizedBox(height: 16.h),

            // ── Price Breakdown Section ───────────────────────────────────────
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w),
              padding: EdgeInsets.all(16.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: AppTheme.lightGrey.withOpacity(0.5)),
              ),
              child: Column(
                children: [
                  _buildPriceRow(
                    isRtl ? "نوع الاشتراك" : "Subscription Type",
                    plan.localizedTypeLabel(isRtl),
                  ),
                  SizedBox(height: 8.h),
                  _buildPriceRow(
                    isRtl ? "عدد الرحلات" : "Number of Rides",
                    isRtl ? "$ridesCount رحلة" : "$ridesCount rides",
                  ),
                  SizedBox(height: 8.h),
                  _buildPriceRow(
                    isRtl ? "السعر قبل الخصم" : "Price Before Discount",
                    _formatCurrency(basePrice, isRtl),
                  ),
                  SizedBox(height: 8.h),
                  _buildPriceRow(
                    isRtl ? "نسبة الخصم" : "Discount Percentage",
                    "${_formatAmount(discountPct)}%",
                  ),
                  if (discount > 0) ...[
                    SizedBox(height: 8.h),
                    _buildPriceRow(
                      isRtl ? "قيمة الخصم" : "Discount Amount",
                      "- ${_formatCurrency(discount, isRtl)}",
                      valueColor: AppTheme.success,
                    ),
                  ],
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isRtl ? "السعر النهائي" : "Final Price",
                        style: TextStyle(
                          color: AppTheme.darkGrey,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _formatCurrency(total, isRtl),
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            SizedBox(height: 12.h),
            Center(
              child: Text(
                isRtl ? "🔒 دفع آمن بواسطة BeepGo Pay" : "🔒 Secure Checkout powered by BeepGo Pay",
                style: TextStyle(
                  color: AppTheme.normalGrey,
                  fontSize: 11.sp,
                ),
              ),
            ),

            // ── Pay CTA Button ────────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.all(16.r),
              child: SizedBox(
                width: double.infinity,
                height: 52.h,
                child: ElevatedButton(
                  onPressed: total > 0
                      ? () {
                          final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PayForTripScreen(
                                subscriptionState: state,
                                subscriptionQuote: vm.subscriptionQuote,
                              ),
                            ),
                          );
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    foregroundColor: AppTheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    translation(context)?.confirmAndPay ?? (isRtl ? "تأكيد والدفع" : "Confirm & Pay"),
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 30.h),
          ],
        ),
      ),
    );
  }

  Widget _buildStepperNode(String step, String label, {bool isCompleted = false, bool isActive = false}) {
    return Column(
      children: [
        Container(
          width: 24.w,
          height: 24.h,
          decoration: BoxDecoration(
            color: isCompleted ? AppTheme.primary : (isActive ? AppTheme.gold : Colors.white),
            shape: BoxShape.circle,
            border: Border.all(
              color: isCompleted || isActive ? Colors.transparent : AppTheme.lightGrey,
              width: 1.5.w,
            ),
          ),
          child: Center(
            child: isCompleted
                ? Icon(Icons.check, color: Colors.white, size: 14.sp)
                : Text(
                    step,
                    style: TextStyle(
                      color: isActive ? Colors.white : AppTheme.normalGrey,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          label,
          style: TextStyle(
            color: isActive || isCompleted ? AppTheme.darkGrey : AppTheme.normalGrey,
            fontSize: 10.sp,
            fontWeight: isActive || isCompleted ? FontWeight.bold : FontWeight.normal,
          ),
        )
      ],
    );
  }

  Widget _buildStepperLine({bool isCompleted = false}) {
    return Container(
      width: 50.w,
      height: 2.h,
      margin: EdgeInsets.only(left: 4.w, right: 4.w, bottom: 12.h),
      color: isCompleted ? AppTheme.primary : AppTheme.lightGrey,
    );
  }

  Widget _buildPriceRow(String label, String amount, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: AppTheme.normalGrey, fontSize: 12.sp),
        ),
        Text(
          amount,
          style: TextStyle(
            color: valueColor ?? AppTheme.darkGrey,
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
