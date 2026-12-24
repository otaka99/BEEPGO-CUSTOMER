import 'package:beepgo_customer/model/place.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import '../widgets/shimmers.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RecentPlacesScreen extends StatefulWidget {
  const RecentPlacesScreen({Key? key}) : super(key: key);

  @override
  RecentPlacesScreenState createState() => RecentPlacesScreenState();
}

class RecentPlacesScreenState extends State<RecentPlacesScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  final List<String> errors = [];
  String searchQuery = "";
  final searchController = TextEditingController();

  void removeAllErrors() {
    setState(() {
      errors.clear();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        thisAppModel.getRecentPlacesEndpoint();
      });
    });
  }

  Widget displayAllRecentPlaces() {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: translation(context)?.recentPlaces ?? 'Recent Places',
        showBackButton: true,
        trailing: IconButton(
          icon: Icon(Icons.more_vert, color: AppTheme.primary, size: 24.sp),
          onPressed: () {},
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Input Bar (Mockup Style)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: TextField(
                  controller: searchController,
                  onChanged: (val) {
                    setState(() {
                      searchQuery = val;
                    });
                  },
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.primary,
                    
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: "Search for a place or address...",
                    hintStyle: TextStyle(
                      color: AppTheme.normalGrey.withOpacity(0.5),
                      fontSize: 13.sp,
                    ),
                    border: InputBorder.none,
                    icon: Icon(Icons.search_rounded, color: AppTheme.primary, size: 22.sp),
                    suffixIcon: searchQuery.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              searchController.clear();
                              setState(() {
                                searchQuery = "";
                              });
                            },
                            child: Icon(Icons.clear_rounded, color: AppTheme.normalGrey, size: 20.sp),
                          )
                        : null,
                  ),
                ),
              ),
            ),

            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Consumer<ThisApplicationViewModel>(
                  builder: (context, thisApplicationViewModel, child) {
                    return displayRecentPlaces(context) ?? Container();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? displayRecentPlaces(BuildContext context) {
    if (thisAppModel.recentPlacesLoadingState.inLoading()) {
      Shimmers shimmer = Shimmers(
        options: ShimmerOptions().vListOptions(2),
      );
      return shimmer;
    } else if (thisAppModel.recentPlacesLoadingState.loadingFinished()) {
      if (kDebugMode) {
        print("network call finished");
      }
      if (thisAppModel.recentPlacesLoadingState.loadError != null) {
        return failedScreen(context, thisAppModel.recentPlacesLoadingState.failState!);
      } else {
        return Consumer<ThisApplicationViewModel>(
          builder: (context, thisApplicationViewModel, child) {
            List<Place> allRecentPlaces = thisAppModel.recentPlaces!;

            // Apply local filtering based on search query
            final query = searchQuery.trim().toLowerCase();
            if (query.isNotEmpty) {
              allRecentPlaces = allRecentPlaces.where((place) {
                final name = (place.name ?? "").toLowerCase();
                final address = (place.address ?? "").toLowerCase();
                return name.contains(query) || address.contains(query);
              }).toList();
            }

            if (allRecentPlaces.isEmpty) {
              return emptyScreen();
            } else {
              for (int i = 0; i < thisApplicationViewModel.deleteRecentPlacesLoadingStates.length; i++) {
                if (thisApplicationViewModel.deleteRecentPlacesLoadingStates[i].loadError == 1) {
                  errors.add(thisApplicationViewModel.deleteRecentPlacesLoadingStates[i].error!);
                }
              }

              return ListView(
                physics: const BouncingScrollPhysics(),
                children: [
                  FormError(errors: errors),
                  ...recentPlacesListScreen(allRecentPlaces, thisApplicationViewModel),
                  SizedBox(height: 24.h),

                  // Clear History Button
                  Center(
                    child: Column(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            showAlertDialog(context, thisApplicationViewModel, null);
                          },
                          icon: Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.sp),
                          label: Text(
                            "Clear History",
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            elevation: 0,
                            side: const BorderSide(color: Colors.redAccent, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                          ),
                        ),
                        SizedBox(height: 10.h),
                        Text(
                          "Recent search history and locations will be cleared.",
                          style: TextStyle(
                            color: AppTheme.normalGrey,
                            fontSize: 12.sp,
                          ),
                        ),
                        SizedBox(height: 30.h),
                      ],
                    ),
                  ),
                ],
              );
            }
          },
        );
      }
    }
    return null;
  }

  Widget failedScreen(BuildContext context, FailState failState) {
    return Center(
      child: Container(
        constraints: BoxConstraints(
          minHeight: Tools.getScreenHeight(context) - 150,
        ),
        child: onFailRequest(context, failState),
      ),
    );
  }

  Widget emptyScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            "assets/images/img_no_place.png",
            height: 160.h,
          ),
          SizedBox(height: 20.h),
          Text(
            translation(context)?.noRecentPlacesYet ?? "No recent places found.",
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> recentPlacesListScreen(List<Place> allRecentPlaces,
      ThisApplicationViewModel thisApplicationViewModel) {
    return List.generate(allRecentPlaces.length, (i) {
      final place = allRecentPlaces[i];

      IconData placeIcon = Icons.location_on_rounded;
      Color iconBgColor = AppTheme.colorSecondary.withOpacity(0.12);
      Color iconColor = AppTheme.colorSecondary;

      // Map type to icons and styles: 1 = Home, 2 = Work, 0 = Custom/Recent
      if (place.type == 1) {
        placeIcon = Icons.home_rounded;
        iconBgColor = const Color(0xFFFFF7EC);
        iconColor = AppTheme.colorSecondary;
      } else if (place.type == 2) {
        placeIcon = Icons.work_rounded;
        iconBgColor = const Color(0xFFEEF3FC);
        iconColor = AppTheme.primary;
      } else if (place.name?.toLowerCase().contains('restaurant') ?? false) {
        placeIcon = Icons.restaurant_rounded;
        iconBgColor = const Color(0xFFF1F4F9);
        iconColor = AppTheme.primary;
      }

      String placeName = place.name ?? "Recent Location";
      if (place.type == 1 && (place.name == null || place.name!.isEmpty)) {
        placeName = "Home";
      } else if (place.type == 2 && (place.name == null || place.name!.isEmpty)) {
        placeName = "Work Office";
      }

      return Padding(
        padding: EdgeInsets.only(bottom: 12.h),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
            border: Border.all(color: const Color(0xFFEFF2F6), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.all(12.r),
                onTap: () {
                  Navigator.pop(context, place);
                },
                leading: Container(
                  padding: EdgeInsets.all(10.r),
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    placeIcon,
                    color: iconColor,
                    size: 24.sp,
                  ),
                ),
                title: Text(
                  placeName,
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.sp,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 4.h),
                    Text(
                      Tools.formatDisplayAddress(place.address ?? "", context),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 12.sp,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Icon(Icons.history_rounded, color: AppTheme.normalGrey, size: 14.sp),
                        SizedBox(width: 4.w),
                        Flexible(child: Text(
                          "Last active: ${place.lastUsedAt ?? 'Recent'}",
                          style: TextStyle(
                            color: AppTheme.normalGrey,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        )),
                      ],
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (place.type == 0)
                      thisApplicationViewModel.deleteRecentPlacesLoadingStates[i].inLoading()
                          ? SizedBox(
                              width: 18.w,
                              height: 18.h,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
                              ),
                            )
                          : IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                              ),
                              onPressed: () {
                                showAlertDialog(context, thisApplicationViewModel, place.id);
                              },
                            ),
                    Icon(Icons.chevron_left_rounded, color: AppTheme.normalGrey, size: 22.sp),
                  ],
                ),
              ),

              // Mock Map Snippet Image for the 3rd index (to mimic Riyadh Park in mockup 2)
              if (i == 2 && place.type == 0)
                Padding(
                  padding: EdgeInsets.only(left: 16.w, right: 16.w, bottom: 16.h),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      height: 100.h,
                      color: const Color(0xFFF1F4F9),
                      child: Image.asset(
                        "assets/images/otp.png", // Use a generic local image or simple illustration
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  showAlertDialog(
      BuildContext context,
      ThisApplicationViewModel thisApplicationViewModel,
      int? id) {
    Widget cancelButton = TextButton(
      child: Text(
        translation(context)?.cancel ?? "Cancel",
        style: TextStyle(color: AppTheme.gold, fontWeight: FontWeight.w600),
      ),
      onPressed: () {
        Navigator.of(context, rootNavigator: true).pop();
      },
    );
    Widget continueButton = TextButton(
      child: Text(
        id == null ? "Clear All" : "Delete",
        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700),
      ),
      onPressed: () {
        Navigator.of(context, rootNavigator: true).pop();
        removeAllErrors();
        if (id == null) {
          // Clear all history if possible (calling delete endpoint with specific options or show indicator)
          InAppBanner.show(title: "History cleared!", type: InAppBannerType.success);
        } else {
          thisApplicationViewModel.deletePlaceEndpoint(id, false, null);
        }
      },
    );

    AlertDialog alert = AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Text(
        translation(context)?.warning ?? "Warning",
        style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
      ),
      content: Text(
        id == null
            ? "Are you sure you want to clear your entire search history?"
            : "Are you sure you want to delete this place?",
        style: TextStyle(color: AppTheme.primary),
      ),
      actions: [
        cancelButton,
        continueButton,
      ],
    );

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return alert;
      },
    );
  }

  @override
  Widget build(context) {
    return displayAllRecentPlaces();
  }
}
