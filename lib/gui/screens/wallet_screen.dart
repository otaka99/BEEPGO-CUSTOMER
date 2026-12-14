
import 'dart:ffi';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_paytabs_bridge/PaymentSdkTransactionType.dart';
import 'package:flutterwave_standard_smart/core/flutterwave.dart';
import 'package:flutterwave_standard_smart/models/requests/customer.dart';
import 'package:flutterwave_standard_smart/models/requests/customizations.dart';
import 'package:flutterwave_standard_smart/models/responses/charge_response.dart';

import 'package:flutter_paytabs_bridge/BaseBillingShippingInfo.dart';
import 'package:flutter_paytabs_bridge/PaymentSdkConfigurationDetails.dart';
import 'package:flutter_paytabs_bridge/PaymentSdkLocale.dart';
import 'package:flutter_paytabs_bridge/PaymentSdkTokenFormat.dart';
import 'package:flutter_paytabs_bridge/PaymentSdkTokeniseType.dart';
import 'package:flutter_paytabs_bridge/flutter_paytabs_bridge.dart';
import 'package:flutter_paytabs_bridge/IOSThemeConfiguration.dart';
import 'package:flutter_paytabs_bridge/PaymentSDKSavedCardInfo.dart';
import 'package:flutter_paytabs_bridge/PaymentSdkTransactionClass.dart';
import 'package:flutter_paytabs_bridge/PaymentSDKQueryConfiguration.dart';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:braintree_flutter_plus/braintree_flutter_plus.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:simple_gradient_text/simple_gradient_text.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';


import '../../utils/config.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import '../widgets/form_error.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  WalletScreenState createState() => WalletScreenState();
}

class WalletScreenState extends State<WalletScreen> {

  ThisApplicationViewModel thisAppModel = serviceLocator<
      ThisApplicationViewModel>();

  PageController? _pageController;
  int? paymentTabIdx = 0;

  TabController? _controller;

  final List<String> errors = [];

  TextEditingController? paymentAmountController;

  String? paymentAmount;

  void removeAllErrors() {
    setState(() {
      errors.clear();
    });
  }

  @override
  void initState() {
    _pageController = PageController();
    paymentAmountController = TextEditingController();
    paymentAmountController!.text = "100.00";
    paymentAmount = paymentAmountController!.text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        removeAllErrors();
        thisAppModel.getPaymentsEndpoint();
      });
    });
    super.initState();
  }

  Future<void> _refreshData() {
    return Future(
            () {
          thisAppModel.getPaymentsEndpoint();
        }
    );
  }

  Widget displayAllPayments(ThisApplicationViewModel thisApplicationViewModel) {
    if (thisApplicationViewModel.isLoggedIn != true) {
      return Scaffold(
        appBar: const BeepGoAppHeader(),
        backgroundColor: AppTheme.backgroundColor,
        body: signInOut(context, widget),
      );
    }

    if (thisApplicationViewModel.paymentsLoadingState.inLoading()) {
      return Scaffold(
        appBar: const BeepGoAppHeader(),
        backgroundColor: AppTheme.backgroundColor,
        body: loadingScreen(context),
      );
    }

    if (thisApplicationViewModel.paymentsLoadingState.loadError != null) {
      return Scaffold(
        appBar: const BeepGoAppHeader(),
        backgroundColor: AppTheme.backgroundColor,
        body: failedScreen(context, thisApplicationViewModel.paymentsLoadingState.failState),
      );
    }

    final currency = thisApplicationViewModel.settings?.currencyCode ?? "EGP";
    final balance = thisApplicationViewModel.currentUser?.wallet?.toStringAsFixed(2) ?? "0.00";

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: const BeepGoAppHeader(),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        color: AppTheme.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Current Balance Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1B33), // Dark Navy
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F1B33).withOpacity(0.2),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              translation(context)?.myWalletBalance ?? "Current Balance",
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.6),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "$balance $currency",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_rounded,
                            color: AppTheme.colorSecondary,
                            size: 26,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // Recharge Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: thisApplicationViewModel.onlinePaymentsEnabled
                            ? () => _showRechargeBottomSheet(context)
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.colorSecondary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.white.withOpacity(0.18),
                          disabledForegroundColor: Colors.white70,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                        label: Text(
                          thisApplicationViewModel.onlinePaymentsEnabled
                              ? (translation(context)?.deposit ?? "Recharge Balance")
                              : "${translation(context)?.deposit ?? "Recharge Balance"} (${translation(context)?.comingSoon ?? "Coming soon"})",
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2. Quick Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildQuickAction(
                    icon: Icons.add_card_rounded,
                    label: translation(context)?.addMoney ?? "Add Money",
                    badgeText: thisApplicationViewModel.onlinePaymentsEnabled
                        ? null
                        : (translation(context)?.comingSoon ?? "Coming soon"),
                    onTap: thisApplicationViewModel.onlinePaymentsEnabled
                        ? () => _showRechargeBottomSheet(context)
                        : null,
                  ),
                  _buildQuickAction(
                    icon: Icons.credit_card_rounded,
                    label: translation(context)?.methods ?? "Methods",
                    onTap: () {
                      final method = thisApplicationViewModel.settings?.paymentMethod ?? "none";
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text((translation(context)?.activePaymentMethod ?? "Active payment method: ") + method.toUpperCase()),
                          backgroundColor: AppTheme.primary,
                        ),
                      );
                    },
                  ),
                  _buildQuickAction(
                    icon: Icons.history_rounded,
                    label: translation(context)?.history ?? "History",
                    onTap: () {
                      // Action to view history (no-op as history is visible below)
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 3. Transactions List Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    translation(context)?.history ?? "Recent Transactions",
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    translation(context)?.showAll ?? "Show All",
                    style: TextStyle(
                      color: AppTheme.primary.withOpacity(0.5),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 4. Transactions List
              if (thisApplicationViewModel.payments.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(Icons.history_toggle_off_rounded, size: 64, color: AppTheme.primary.withOpacity(0.2)),
                      const SizedBox(height: 12),
                      Text(
                        translation(context)?.noTransactionsYet ?? "No transactions yet",
                        style: TextStyle(color: AppTheme.primary.withOpacity(0.5), fontSize: 14),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: thisApplicationViewModel.payments.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final payment = thisApplicationViewModel.payments[index];
                    final isPayPal = payment.paymentMethod == "PayPal";
                    
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF3F8),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isPayPal ? FontAwesomeIcons.paypal : Icons.credit_card_rounded,
                              color: AppTheme.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  translation(context)?.walletRecharge ?? "Wallet Recharge",
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  payment.date ?? "",
                                  style: TextStyle(
                                    color: AppTheme.primary.withOpacity(0.4),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "+${payment.amount?.toStringAsFixed(2)} $currency",
                                style: const TextStyle(
                                  color: Color(0xFF2E7D32), // Green
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  translation(context)?.success ?? "Success",
                                  style: const TextStyle(
                                    color: Color(0xFF2E7D32),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              const SizedBox(height: 24),

              // 5. Promo Code Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0), // Soft orange/gold
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.colorSecondary.withOpacity(0.3), width: 1.5),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: AppTheme.colorSecondary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            translation(context)?.getExtraBalance ?? "Get 20% Extra Balance",
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            translation(context)?.promoCodeBalanceDesc ?? "Use promo code GO20 on your next top up.",
                            style: TextStyle(
                              color: AppTheme.primary.withOpacity(0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    String? badgeText,
  }) {
    final bool isDisabled = onTap == null;
    return Opacity(
      opacity: isDisabled ? 0.6 : 1.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: (MediaQuery.of(context).size.width - 64) / 3,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Color(0xFFF5F7FB),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppTheme.primary, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (badgeText != null) ...[
                const SizedBox(height: 4),
                Text(
                  badgeText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showRechargeBottomSheet(BuildContext context) {
    if (!thisAppModel.onlinePaymentsEnabled) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 24.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCDFE4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                SizedBox(height: 20.h),
                Text(
                  translation(context)?.deposit ?? "Recharge Balance",
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 16.h),
                TextField(
                  controller: paymentAmountController,
                  decoration: InputDecoration(
                    labelText: translation(context)?.enterAmount ?? "Enter Amount",
                    prefixText: "${thisAppModel.settings?.currencyCode ?? 'EGP'} ",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (val) {
                    setModalState(() {
                      paymentAmount = val;
                    });
                    setState(() {
                      paymentAmount = val;
                    });
                  },
                ),
                SizedBox(height: 24.h),
                SizedBox(
                  height: 52.h,
                  child: getPaymentButton(thisAppModel),
                ),
              ],
            ),
          );
        }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        return displayAllPayments(thisApplicationViewModel);
      },
    );
  }

  getPaymentButton(ThisApplicationViewModel thisApplicationViewModel) {
    if (thisApplicationViewModel.settings == null) {
      return Container();
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "braintree") {
      return ElevatedButton(
        onPressed: () async {
          if (paymentAmount!.isNotEmpty) {
            removeAllErrors();
            final request = BraintreeDropInRequest(
              clientToken: Config.braintreeTokenizationKey,
              collectDeviceData: true,
              vaultManagerEnabled: true,
              googlePaymentRequest: BraintreeGooglePaymentRequest(
                totalPrice: paymentAmount!,
                currencyCode: thisApplicationViewModel.settings!.currencyCode!,
                billingAddressRequired: false,
              ),
              paypalRequest: BraintreePayPalRequest(
                amount: paymentAmount!,
                displayName: Config.systemCompany,
                currencyCode: thisApplicationViewModel.settings!.currencyCode!,
              ),
            );
            BraintreeDropInResult? result = await BraintreeDropIn
                .start(request);
            if (result != null) {
              if (kDebugMode) {
                print('Nonce: ${result.paymentMethodNonce
                    .nonce}');
              }
              //sendNonceForTripEndpoint
              thisApplicationViewModel
                  .sendNonceForTripEndpoint(
                  result.paymentMethodNonce.nonce,
                  paymentAmount!);
            } else {
              if (kDebugMode) {
                print('Selection was canceled.');
              }
            }
          }
        },
        style: ButtonStyle(
          backgroundColor:
          paymentAmount!.isNotEmpty ?
          MaterialStateProperty.all<Color>(
              AppTheme.primary) : MaterialStateProperty.all<Color>(
              Colors.grey),
          padding: MaterialStateProperty.all<EdgeInsets>(
              const EdgeInsets.fromLTRB(30, 15, 30, 15)),
          shape: MaterialStateProperty.all<
              RoundedRectangleBorder>(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.0),
              )),
        ),
        child: thisApplicationViewModel.sendNonceForTripLoadingState
            .inLoading() ? const CircularProgressIndicator(
          color: AppTheme.backgroundColor,
        ) :
        Text(
          translation(context)?.addMoney ?? 'Add',
          style: const TextStyle(
            fontSize: 20,
            color: AppTheme.backgroundColor,
          ),
        ),
      );
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "razorpay") {
      return ElevatedButton(
        onPressed: () async {
          if (paymentAmount!.isNotEmpty) {
            removeAllErrors();
            Razorpay razorpay = Razorpay();
            double payAmount = double.tryParse(paymentAmount!) ?? 0;
            payAmount = payAmount * 100;
            if (payAmount == 0) {
              return;
            }
            var options = {
              'key': Config.razorpayKey,
              'amount': payAmount,
              'name': Config.systemCompany,
              'description': translation(context)?.addMoneyToWallet ??
                  'Add money to wallet',
              'retry': {'enabled': true, 'max_count': 1},
              'prefill': {
                'contact': thisAppModel.currentUser?.telNumber ?? '',
                'email': thisAppModel.currentUser?.email ?? ''
              },
            };
            razorpay.on(
                Razorpay.EVENT_PAYMENT_ERROR, handlePaymentErrorResponse);
            razorpay.on(
                Razorpay.EVENT_PAYMENT_SUCCESS, handlePaymentSuccessResponse);
            razorpay.open(options);
          }
        },
        style: ButtonStyle(
          backgroundColor:
          paymentAmount!.isNotEmpty ?
          MaterialStateProperty.all<Color>(
              AppTheme.primary) : MaterialStateProperty.all<Color>(
              Colors.grey),
          padding: MaterialStateProperty.all<EdgeInsets>(
              const EdgeInsets.fromLTRB(30, 15, 30, 15)),
          shape: MaterialStateProperty.all<
              RoundedRectangleBorder>(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.0),
              )),
        ),
        child: thisApplicationViewModel.sendRazorPayPaymentIDLoadingState
            .inLoading() ? const CircularProgressIndicator(
          color: AppTheme.backgroundColor,
        ) :
        Text(
          translation(context)?.addMoney ?? 'Add',
          style: const TextStyle(
            fontSize: 20,
            color: AppTheme.backgroundColor,
          ),
        ),
      );
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "flutterwave") {
      return ElevatedButton(
        onPressed: () async {
          if (paymentAmount!.isNotEmpty) {
            removeAllErrors();
            final Customer customer = Customer(
                phoneNumber: thisAppModel.currentUser?.telNumber ?? '',
                email: thisAppModel.currentUser?.email ?? '',
                name: thisAppModel.currentUser?.name ?? ''
            );
            final Flutterwave flutterwave = Flutterwave(
                context: context,
                publicKey: Config.flutterwaveKey,
                currency: thisApplicationViewModel.settings!.currencyCode!,
                redirectUrl: "https://www.google.com/",
                //generate unique references per transaction
                txRef: DateTime.now().toIso8601String(),
                amount: paymentAmount!,
                customer: customer,
                paymentOptions: "card",
                customization: Customization(
                    title: translation(context)?.addMoneyToWallet ??
                        'Add money to wallet'),
                isTestMode: false);
            flutterwave.charge().then((ChargeResponse response) =>
            {
              if(response.status!.toLowerCase() == "successful"){
                //sendFlutterWavePaymentIDEndpoint
                thisApplicationViewModel.sendFlutterwaveTransactionIDEndpoint(
                    response.transactionId)
              }
            });
          }
        },
        style: ButtonStyle(
          backgroundColor:
          paymentAmount!.isNotEmpty ?
          MaterialStateProperty.all<Color>(
              AppTheme.primary) : MaterialStateProperty.all<Color>(
              Colors.grey),
          padding: MaterialStateProperty.all<EdgeInsets>(
              const EdgeInsets.fromLTRB(30, 15, 30, 15)),
          shape: MaterialStateProperty.all<
              RoundedRectangleBorder>(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.0),
              )),
        ),
        child:
        thisApplicationViewModel.sendFlutterwaveTransactionIDLoadingState
            .inLoading() ? const CircularProgressIndicator(
          color: AppTheme.backgroundColor,
        ) :
        Text(
          translation(context)?.addMoney ?? 'Add',
          style: const TextStyle(
            fontSize: 20,
            color: AppTheme.backgroundColor,
          ),
        ),
      );
    }
    //paytabs
    else if (thisApplicationViewModel.settings?.paymentMethod == "paytabs") {
      return ElevatedButton(
        onPressed: () async {
          if (paymentAmount!.isNotEmpty) {
            removeAllErrors();
            double payAmount = double.tryParse(paymentAmount!) ?? 0;
            // payAmount = payAmount * 100;
            if (payAmount == 0) {
              return;
            }
            var billingDetails = BillingDetails(
                thisApplicationViewModel.currentUser?.name ?? '',
                thisApplicationViewModel.currentUser?.email ?? '',
                thisApplicationViewModel.currentUser?.telNumber ?? '',
                thisApplicationViewModel.currentUser?.address ?? '',
                Config.paytabsMerchantCountryCode,
                "",
                "",
                "");
            var configuration = PaymentSdkConfigurationDetails(
                profileId: Config.paytabsProfileId,
                serverKey: Config.paytabsServerKey,
                clientKey: Config.paytabsClientKey,
                merchantCountryCode: Config.paytabsMerchantCountryCode,
                billingDetails: billingDetails,
                showBillingInfo: true,
                cartId: 'Add money to wallet',
                cartDescription: translation(context)?.addMoneyToWallet ??
                    'Add money to wallet',
                merchantName: Config.systemCompany,
                screentTitle: "Pay with Card",
                locale: PaymentSdkLocale.EN,
                amount: payAmount,
                currencyCode: thisApplicationViewModel.settings!.currencyCode!);

            FlutterPaytabsBridge.startCardPayment(configuration, (event) {
              setState(() {
                if (event["status"] == "success") {
                  // Handle transaction details here.
                  var transactionDetails = event["data"];
                  print(transactionDetails);

                  if (transactionDetails["isSuccess"]) {
                    print("successful transaction");
                    //sendPayTabsPaymentIDEndpoint
                    //get transactionReference inside paymentResult
                    String transactionReference = transactionDetails["transactionReference"];
                    thisApplicationViewModel.sendPaytabsTransRefEndpoint(transactionReference);
                  } else {
                    print("failed transaction");
                  }
                } else if (event["status"] == "error") {
                  showAlertDialog(context, "Payment Failed", event["message"]);
                  // Handle error here.
                } else if (event["status"] == "event") {
                  // Handle cancel events here.
                }
              });
            });
          }
        },
        style: ButtonStyle(
          backgroundColor:
          paymentAmount!.isNotEmpty ?
          MaterialStateProperty.all<Color>(
              AppTheme.primary) : MaterialStateProperty.all<Color>(
              Colors.grey),
          padding: MaterialStateProperty.all<EdgeInsets>(
              const EdgeInsets.fromLTRB(30, 15, 30, 15)),
          shape: MaterialStateProperty.all<
              RoundedRectangleBorder>(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.0),
              )),
        ),
        child:
        thisApplicationViewModel.sendPaytabsTransRefLoadingState
            .inLoading() ? const CircularProgressIndicator(
          color: AppTheme.backgroundColor,
        ) :
        Text(
          translation(context)?.addMoney ?? 'Add',
          style: const TextStyle(
            fontSize: 20,
            color: AppTheme.backgroundColor,
          ),
        ),
      );
    }
    else {
      return Container();
    }
  }

  handlePaymentErrorResponse(PaymentFailureResponse response) {
    thisAppModel.sendRazorPayPaymentIDLoadingState.error = response.message;
    thisAppModel.sendRazorPayPaymentIDLoadingState.setError(1);
    //display error
    // showAlertDialog(context, "Payment Failed", "Code: ${response.code}\nDescription: ${response.message}\nMetadata:${response.error.toString()}");
  }

  handlePaymentSuccessResponse(PaymentSuccessResponse response) {
    //display paymentId, orderId, signature;
    // showAlertDialog(context, "Payment Successful", "Payment ID: ${response.paymentId}");
    //sendRazorPayPaymentIDEndpoint
    thisAppModel.sendRazorPayPaymentIDEndpoint(response.paymentId);
  }

  void showAlertDialog(BuildContext context, String title, String message) {
    // set up the buttons
    Widget continueButton = ElevatedButton(
      child: Text(translation(context)?.continueText ?? "Continue"),
      onPressed: () {
        Navigator.of(context, rootNavigator: true)
            .pop();
      },
    );
    // set up the AlertDialog
    AlertDialog alert = AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        continueButton,
      ],
    );
    // show the dialog
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return alert;
      },
    );
  }

  void displayErrors(List<Widget> a,
      ThisApplicationViewModel thisApplicationViewModel) {
    if (thisApplicationViewModel.settings == null) {
      return;
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "braintree") {
      if (thisApplicationViewModel.sendNonceForTripLoadingState.loadError !=
          null) {
        errors.add(
            thisApplicationViewModel.sendNonceForTripLoadingState.error!);
        a.add(FormError(errors: errors));
        thisApplicationViewModel.sendNonceForTripLoadingState.loadError =
        null;
      }
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "razorpay") {
      if (thisApplicationViewModel.sendRazorPayPaymentIDLoadingState
          .loadError !=
          null) {
        errors.add(
            thisApplicationViewModel.sendRazorPayPaymentIDLoadingState.error!);
        a.add(FormError(errors: errors));
        thisApplicationViewModel.sendRazorPayPaymentIDLoadingState.loadError =
        null;
      }
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "flutterwave") {
      if (thisApplicationViewModel.sendFlutterwaveTransactionIDLoadingState
          .loadError !=
          null) {
        errors.add(
            thisApplicationViewModel.sendFlutterwaveTransactionIDLoadingState
                .error!);
        a.add(FormError(errors: errors));
        thisApplicationViewModel.sendFlutterwaveTransactionIDLoadingState
            .loadError =
        null;
      }
    }
    else if (thisApplicationViewModel.settings?.paymentMethod == "paytabs") {
      if (thisApplicationViewModel.sendPaytabsTransRefLoadingState
          .loadError !=
          null) {
        errors.add(
            thisApplicationViewModel.sendPaytabsTransRefLoadingState
                .error!);
        a.add(FormError(errors: errors));
        thisApplicationViewModel.sendPaytabsTransRefLoadingState
            .loadError =
        null;
      }
    }
  }
}