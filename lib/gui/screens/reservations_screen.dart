
import 'package:beepgo_customer/gui/widgets/driver_rating_bottom_sheet.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/screens/round_trip_bookings_screen.dart';
import 'package:beepgo_customer/gui/widgets/tab_choice_widget.dart';
import 'package:beepgo_customer/gui/widgets/ticket_widget.dart';
import 'package:beepgo_customer/gui/widgets/my_subscriptions_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';

import '../../model/reservation.dart';
import '../../widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../languages/language_constants.dart';

class ReservationsScreen extends StatefulWidget {
  final bool? showBar;
  final bool onlyActive;

  const ReservationsScreen({super.key, this.showBar, this.onlyActive = false});
  @override
  ReservationsScreenState createState() => ReservationsScreenState();
}

class ReservationsScreenState extends State<ReservationsScreen> with TickerProviderStateMixin {
  bool isLoading = false;
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  // 0 = رحلاتي (My Trips), 1 = اشتراكاتي (My Subscriptions)
  int _mainSegmentIdx = 0;

  int reservationTypeIdx = 0;
  TabController? _controller;
  PageController? _pageController;

  @override
  void initState() {
    _pageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _refreshData();
        thisAppModel.getMySubscriptionPassesEndpoint();
      });
    });
    super.initState();
  }

  @override
  void dispose() {
    _pageController?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _refreshData() async {
    thisAppModel.getReservationsEndpoint();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        _checkAutoRatingPrompt(thisAppModel);
      }
    });
  }

  void _checkAutoRatingPrompt(ThisApplicationViewModel m) async {
    if (!mounted || m.isAutoPromptActive || m.pastReservations.isEmpty) return;

    Reservation candidate = Reservation(id: -1);
    for (var r in m.pastReservations) {
      if (!m.dismissedRatingPrompts.contains(r.id)) {
        candidate = r;
        break;
      }
    }

    if (candidate.id == -1) return;

    final status = await m.fetchDriverRatingStatus(candidate.id);
    if (!mounted) return;

    if (status != null && status.canRate && !status.alreadyRated && !m.isAutoPromptActive) {
      DriverRatingBottomSheet.show(context, candidate);
    }
  }

  Widget displayAllReservations(ThisApplicationViewModel thisAppModel) {
    if (widget.onlyActive) {
      return Padding(
        padding: const EdgeInsets.all(8.0),
        child: RefreshIndicator(
          onRefresh: _refreshData,
          child: displayReservations(thisAppModel, 0),
        ),
      );
    }
    return Column(
      children: [
        SizedBox(height: 6.h),
        Center(
          child: TabChoiceWidget(
            color: AppTheme.colorSecondary,
            choices: [
              translation(context)?.active ?? "Active",
              translation(context)?.history ?? "History"
            ],
            pageController: _pageController,
          ),
        ),
        Expanded(
          child: PageView(
              controller: _pageController,
              onPageChanged: (pageIndex) {
                setState(() {
                  reservationTypeIdx = pageIndex;
                });
                _controller?.animateTo(pageIndex);
              },
              children: List.generate(2, (index) {
                return Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: RefreshIndicator(
                    onRefresh: _refreshData,
                    child: displayReservations(thisAppModel, index),
                  ),
                );
              })
          ),
        ),
      ],
    );
  }

  Widget displayReservations(ThisApplicationViewModel thisAppModel, int index) {
    if (thisAppModel.isLoggedIn != true) {
      return signInOut(context, widget);
    }
    if (thisAppModel.reservationsLoadingState.inLoading()) {
      return loadingScreen(context);
    }
    else {
      if (thisAppModel.reservationsLoadingState.loadError != null) {
        if (kDebugMode) {
          print("page loading error. Display the error");
        }
        return failedScreen(context,
            thisAppModel.reservationsLoadingState.failState);
      }
      final List<Reservation> reservations =
          index == 0 ? thisAppModel.activeReservations : thisAppModel.pastReservations;

      if (reservations.isNotEmpty) {
        return ListView.separated(
          key: ValueKey('res_list_${index == 0 ? "active" : "past"}'),
          itemBuilder: (context, i) {
            final res = reservations[i];
            return Padding(
              key: ValueKey('res_pad_${res.id}'),
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
              child: TicketContentWidget(
                key: ValueKey('res_ticket_${res.id}'),
                index: i,
                reservation: res,
                isDialog: false,
              ),
            );
          },
          itemCount: reservations.length,
          separatorBuilder: (context, i) {
            return const SizedBox(height: 10);
          },
        );
      } else {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 60.h),
              Image.asset("assets/images/no_bus.png", height: MediaQuery
                  .of(context)
                  .orientation == Orientation.landscape ? 150 : 250,),
              Padding(
                padding: EdgeInsets.only(top: 30.h),
                child: Column(
                  children: [
                    Text(translation(context)?.noTripsFound ?? "No trips found",
                      style: AppTheme.textGreyLarge,
                      textAlign: TextAlign.center,),
                    SizedBox(height: 30.h),
                  ],
                ),
              ),
            ],
          ),
        );
      }
    }
  }

  bool checkReservationsExist(ThisApplicationViewModel thisAppModel, int index) {
    if (index == 0 && thisAppModel.activeReservations.isNotEmpty) {
      return true;
    }
    else
    if (index == 1 && thisAppModel.pastReservations.isNotEmpty) {
      return true;
    }
    return false;
  }

  List<Widget> reservationsListScreen(ThisApplicationViewModel thisAppModel, int index) {
    List<Reservation> reservations = index == 0 ? thisAppModel.activeReservations : thisAppModel.pastReservations;
    return List.generate(reservations.length, (i) {
      return Padding(
        key: ValueKey('res_pad_${reservations[i].id}'),
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
        child: TicketContentWidget(
          key: ValueKey('res_ticket_${reservations[i].id}'),
          index: i,
          reservation: reservations[i],
          isDialog: false,
        ),
      );
    });
  }

  @override
  Widget build(context) {
    return Consumer<ThisApplicationViewModel>(
        builder: (context, thisAppModel, child) {
          final token = thisAppModel.apiToken;
          return Scaffold(
              backgroundColor: AppTheme.backgroundColor,
              appBar: BeepGoAppHeader(
                title: widget.onlyActive
                    ? (translation(context)?.myTrips ?? 'My Trips')
                    : (translation(context)?.tripHistory ?? 'Trip History'),
                showBackButton: widget.showBar ?? !widget.onlyActive,
              ),
              body: Column(
                children: [
                  TripsSubscriptionsSegmentedTabs(
                    selectedIndex: _mainSegmentIdx,
                    onTabChanged: (idx) {
                      setState(() {
                        _mainSegmentIdx = idx;
                      });
                      if (idx == 1 && thisAppModel.mySubscriptionPasses.isEmpty) {
                        thisAppModel.getMySubscriptionPassesEndpoint();
                      }
                    },
                  ),
                  if (_mainSegmentIdx == 0 && !widget.onlyActive && token != null && token.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => RoundTripBookingsScreen(api: RoundTripApi(token)),
                      )),
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(Directionality.of(context) == TextDirection.rtl ? 'حجوزات الذهاب والعودة' : 'Round-trip bookings'),
                    ),
                  Expanded(
                    child: _mainSegmentIdx == 0
                        ? displayAllReservations(thisAppModel)
                        : MySubscriptionsContent(parentWidget: widget),
                  ),
                ],
              ),
          );
        });
  }
}



