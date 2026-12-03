
import 'package:beepgo_customer/model/place.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';

import '../../widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
class FavoritePlacesScreen extends StatefulWidget {
  const FavoritePlacesScreen({Key? key}) : super(key: key);

  @override
  FavoritePlacesScreenState createState() => FavoritePlacesScreenState();
}

class FavoritePlacesScreenState extends State<FavoritePlacesScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  final List<String> errors = [];

  void removeAllErrors() {
    setState(() {
      errors.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: translation(context)?.favoritePlaces ?? 'Favorite Places',
        showBackButton: true,
      ),
      body: SafeArea(
        child: Consumer<ThisApplicationViewModel>(
          builder: (context, thisApplicationViewModel, child) {
            return _buildContent(thisApplicationViewModel);
          },
        ),
      ),
    );
  }

  Widget _buildContent(ThisApplicationViewModel vm) {
    if (vm.favoritePlacesLoadingState.inLoading()) {
      return loadingFavoritePlaces();
    } else if (vm.favoritePlacesLoadingState.loadingFinished()) {
      if (vm.favoritePlacesLoadingState.loadError != null) {
        return failedScreen(context, vm.favoritePlacesLoadingState.failState!);
      } else {
        final List<Place> allFavoritePlaces = [];

        // 1. Find or create Home
        Place? homePlace;
        try {
          homePlace = vm.favoritePlaces?.firstWhere((element) => element.type == 1);
        } catch (_) {}
        homePlace ??= Place(
          name: "Home",
          type: 1,
          favorite: 1,
          latitude: 0,
          longitude: 0,
        );
        allFavoritePlaces.add(homePlace);

        // 2. Find or create Work
        Place? workPlace;
        try {
          workPlace = vm.favoritePlaces?.firstWhere((element) => element.type == 2);
        } catch (_) {}
        workPlace ??= Place(
          name: "Work",
          type: 2,
          favorite: 1,
          latitude: 0,
          longitude: 0,
        );
        allFavoritePlaces.add(workPlace);

        // 3. Add all other custom places (type != 1 && type != 2)
        if (vm.favoritePlaces != null) {
          allFavoritePlaces.addAll(
            vm.favoritePlaces!.where((element) => element.type != 1 && element.type != 2),
          );
        }

        // Clear and collect errors if any
        errors.clear();
        for (var state in vm.deleteFavoritePlacesLoadingStates) {
          if (state.loadError == 1 && state.error != null) {
            errors.add(state.error!);
          }
        }

        return Column(
          children: [
            if (errors.isNotEmpty) FormError(errors: errors),
            Expanded(
              child: allFavoritePlaces.isEmpty
                  ? emptyScreen()
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.all(16.r),
                      itemCount: allFavoritePlaces.length,
                      itemBuilder: (context, index) {
                        return _buildFavoritePlaceCard(allFavoritePlaces[index], vm, index);
                      },
                    ),
            ),
            
            // Add New Place Button & Promo Banner Area
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SetLocationOnMapScreen(
                            action: "AddFavoritePlace",
                          ),
                        ),
                      );
                    },
                    icon: Icon(Icons.add_location_alt_rounded, color: Colors.white, size: 20.sp),
                    label: Text(
                      translation(context)?.addFavoritePlace ?? "Add New Place",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      minimumSize: Size(double.infinity, 50.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      elevation: 0,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  _buildPromoBanner(),
                ],
              ),
            ),
          ],
        );
      }
    }
    return const SizedBox();
  }

  Widget _buildFavoritePlaceCard(Place place, ThisApplicationViewModel vm, int index) {
    // Detect matching icons based on place name
    final nameLower = (place.name ?? "").toLowerCase();
    IconData placeIcon = Icons.stars_rounded;
    if (nameLower.contains("home") || nameLower.contains("منزل") || nameLower.contains("بيت")) {
      placeIcon = Icons.home_rounded;
    } else if (nameLower.contains("work") || nameLower.contains("عمل") || nameLower.contains("مكتب")) {
      placeIcon = Icons.work_rounded;
    } else if (nameLower.contains("university") || nameLower.contains("school") || nameLower.contains("جامع") || nameLower.contains("مدرس")) {
      placeIcon = Icons.school_rounded;
    }

    final hasAddress = (place.latitude != 0 || place.longitude != 0) && place.address != null;

    final favIndex = vm.favoritePlaces?.indexWhere((e) => e.id == place.id) ?? -1;
    final isDeleting = favIndex != -1 &&
        favIndex < vm.deleteFavoritePlacesLoadingStates.length &&
        vm.deleteFavoritePlacesLoadingStates[favIndex].inLoading();

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Row(
        children: [
          // Styled Icon Container
          Container(
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(placeIcon, color: AppTheme.primary, size: 24.sp),
          ),
          SizedBox(width: 14.w),
          
          // Details
          Expanded(
            child: InkWell(
              onTap: () {
                if (place.latitude != 0 || place.longitude != 0) {
                  Navigator.pop(context, place);
                } else if (place.type == 1 || place.type == 2) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SetLocationOnMapScreen(
                        action: "AddFavoritePlace",
                        currentPlace: place,
                      ),
                    ),
                  );
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(
                    builder: (context) {
                      String displayName = place.name ?? "";
                      if (displayName.toLowerCase() == "home") {
                        displayName = translation(context)?.homePlace ?? "Home";
                      } else if (displayName.toLowerCase() == "work") {
                        displayName = translation(context)?.workPlace ?? "Work";
                      }
                      if (displayName.isEmpty) {
                        displayName = "Saved Place";
                      }
                      return Text(
                        displayName,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      );
                    }
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    hasAddress
                        ? Tools.formatDisplayAddress(place.address!, context)
                        : (translation(context)?.noAddress ?? "No address"),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: hasAddress ? AppTheme.normalGrey : Colors.redAccent,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // Action Buttons
          if (place.type == 0) ...[
            SizedBox(width: 8.w),
            // Edit
            IconButton(
              icon: Icon(Icons.edit_outlined, color: AppTheme.primary, size: 20.sp),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SetLocationOnMapScreen(
                      action: "EditPlace",
                      currentPlace: place,
                    ),
                  ),
                );
              },
            ),
            // Delete / Loading
            isDeleting
                ? SizedBox(
                    width: 18.r,
                    height: 18.r,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.redAccent),
                    ),
                  )
                : IconButton(
                    icon: Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.sp),
                    onPressed: () {
                      showAlertDialog(context, vm, place.id);
                    },
                  ),
          ] else if (place.type == 1 || place.type == 2) ...[
            if (place.latitude != 0 || place.longitude != 0) ...[
              SizedBox(width: 8.w),
              // Edit
              IconButton(
                icon: Icon(Icons.edit_outlined, color: AppTheme.primary, size: 20.sp),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SetLocationOnMapScreen(
                        action: "EditPlace",
                        currentPlace: place,
                      ),
                    ),
                  );
                },
              ),
              // Delete / Loading
              isDeleting
                  ? SizedBox(
                      width: 18.r,
                      height: 18.r,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.redAccent),
                      ),
                    )
                  : IconButton(
                      icon: Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.sp),
                      onPressed: () {
                        showAlertDialog(context, vm, place.id);
                      },
                    ),
            ]
          ],
        ],
      ),
    );
  }

  Widget _buildPromoBanner() {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primary, AppTheme.primary.withOpacity(0.9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.flash_on_rounded, color: AppTheme.gold, size: 30.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  translation(context)?.oneTouchBooking ?? "One Touch Booking",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  translation(context)?.oneTouchBookingDesc ?? "Book your favorite route with one touch",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 11.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget failedScreen(BuildContext context, FailState failState) {
    return Stack(children: [
      Positioned.fill(
        child: Align(
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Container(),
            ],
          ),
        ),
      ),
      Container(
        constraints: BoxConstraints(
          minHeight: Tools.getScreenHeight(context) - 150,
        ),
        child: Center(
          child: onFailRequest(context, failState),
        ),
      )
    ]);
  }

  Widget emptyScreen() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(30.r),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              "assets/images/img_no_place.png",
              height: 180.h,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.location_off_rounded,
                size: 80.sp,
                color: AppTheme.primary.withOpacity(0.2),
              ),
            ),
            SizedBox(height: 20.h),
            Text(
              translation(context)?.noFavoritePlacesYet ?? "No favorite places yet",
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  showAlertDialog(BuildContext context, ThisApplicationViewModel vm, int? id) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
          title: Text(translation(context)?.warning ?? "Warning"),
          content: Text(translation(context)?.areYouSureDeletePlace ?? "Are you sure you want to delete this place?"),
          actions: [
            TextButton(
              child: Text(translation(context)?.cancel ?? "Cancel"),
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
            ),
            TextButton(
              child: Text(translation(context)?.delete ?? "Delete"),
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
                removeAllErrors();
                vm.deletePlaceEndpoint(id!, true, null);
              },
            ),
          ],
        );
      },
    );
  }

  Widget loadingFavoritePlaces() {
    return Center(
      child: SizedBox(
        width: 30.w,
        height: 30.h,
        child: const CircularProgressIndicator(
          backgroundColor: Colors.transparent,
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
        ),
      ),
    );
  }
}
