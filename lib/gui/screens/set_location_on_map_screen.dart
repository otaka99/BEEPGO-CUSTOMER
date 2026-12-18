import 'package:beepgo_customer/gui/screens/favorite_places_screen.dart';
import 'package:beepgo_customer/gui/screens/recent_places_screen.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:flutter_google_places_hoc081098/google_maps_webservice_places.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_api_headers/google_api_headers.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/widgets/direction_positioned.dart';
import '../../connection/utils.dart';
import '../../model/place.dart';
import '../../services/service_locator.dart';
import '../../utils/config.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/language_constants.dart';
import '../widgets/google_map_with_icon.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class SetLocationOnMapOptions {
  final bool? showHistoryButton;
  final bool? showFavoriteButton;
  final String? title;
  final String? saveButtonText;
  final String? saveButtonAction;

  SetLocationOnMapOptions({
    this.showHistoryButton,
    this.showFavoriteButton,
    this.title,
    this.saveButtonText,
    this.saveButtonAction,
  });

  addNewFavoritePlaceOptions(BuildContext context) {
    return SetLocationOnMapOptions(
      showHistoryButton: true,
      showFavoriteButton: false,
      title: translation(context)?.addFavoritePlace ?? "Add Favorite Place",
      saveButtonText: translation(context)?.ok ?? "OK",
      saveButtonAction: "addNewFavoritePlace",
    );
  }

  editFavoritePlaceOptions(BuildContext context) {
    return SetLocationOnMapOptions(
      showHistoryButton: true,
      showFavoriteButton: false,
      title: translation(context)?.editPlace ?? "Edit Place",
      saveButtonText: translation(context)?.ok ?? "OK",
      saveButtonAction: "editFavoritePlace",
    );
  }

  setAddressOptions(BuildContext context) {
    return SetLocationOnMapOptions(
      showHistoryButton: true,
      showFavoriteButton: true,
      title: translation(context)?.setAddress ?? "Set Address",
      saveButtonText: translation(context)?.ok ?? "OK",
      saveButtonAction: "getAddress",
    );
  }
}

class SetLocationOnMapScreen extends StatefulWidget {

  final Place? currentPlace;
  final String? action;

  const SetLocationOnMapScreen({Key? key, this.currentPlace, this.action}) : super(key: key);

  @override
  SetLocationOnMapScreenState createState() => SetLocationOnMapScreenState(currentPlace: currentPlace, action: action);
}

class SetLocationOnMapScreenState extends State<SetLocationOnMapScreen> {
  String? currentAddress;
  LatLng? currentLatLng;

  bool? acquiringLocation;


  SetLocationOnMapScreenState({this.currentPlace, this.action});

  SetLocationOnMapOptions? options;
  String? action;

  Place? currentPlace;

  Place? place;
  bool? showSaveButton = true;
  bool? showHistoryButton = true;
  final _nameTextFieldController = TextEditingController();
  final GlobalKey<GoogleMapWithIconState> _mapWidgetKey = GlobalKey<GoogleMapWithIconState>();
  ThisApplicationViewModel? thisAppModel = serviceLocator<ThisApplicationViewModel>();
  @override
  void initState() {
    if (currentPlace != null) {
      if (currentPlace!.latitude != null && currentPlace!.latitude != 0 &&
          currentPlace!.longitude != null && currentPlace!.longitude != 0) {
        currentLatLng = LatLng(
            currentPlace!.latitude as double,
            currentPlace!.longitude as double);
        thisAppModel!.mapData?.currentLatLng = currentLatLng!;
      }
      if (currentPlace!.address != null && currentPlace!.address!.isNotEmpty) {
        currentAddress = currentPlace!.address!;
        thisAppModel!.mapData?.currentAddress = currentAddress!;
      }
      if (currentPlace!.name != null) {
        _nameTextFieldController.text = currentPlace!.name!;
      }
      place = currentPlace!;
    } else {
      place = Place();
    }
    super.initState();
  }

  @override
  didChangeDependencies() {
    super.didChangeDependencies();
    if(action == "AddFavoritePlace") {
      options = SetLocationOnMapOptions().addNewFavoritePlaceOptions(context);
    } else if(action == "EditPlace") {
      options = SetLocationOnMapOptions().editFavoritePlaceOptions(context);
    } else if(action == "SetAddress") {
      options = SetLocationOnMapOptions().setAddressOptions(context);
    } else {
      options = SetLocationOnMapOptions();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
        builder: (context, thisAppModel, child) {
          return Scaffold(
              body: Stack(
                  children: [
                    GoogleMapWithIcon(
                      key: _mapWidgetKey,
                      currentLatLng: currentLatLng,
                      currentAddress: currentAddress,
                      bottomPadding: 240.h,
                    ),
                    // Premium Floating Search Bar
                    DirectionPositioned(
                        top: 45.h,
                        left: 16.w,
                        right: 16.w,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.12),
                                blurRadius: 20,
                                offset: const Offset(0, 4),
                              )
                            ],
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.primary),
                              ),
                              Container(
                                height: 24.h,
                                width: 1.w,
                                color: AppTheme.lightGrey,
                                margin: EdgeInsets.symmetric(horizontal: 8.w),
                              ),
                              Expanded(
                                child: InkWell(
                                    onTap: () async {
                                      final prediction = await showSearch<Prediction?>(
                                        context: context,
                                        delegate: PlaceSearchDelegate(
                                          currentLatLng: thisAppModel.mapData?.currentLatLng ?? currentLatLng,
                                          apiKey: Config.googleApikey,
                                        ),
                                      );

                                      if (prediction != null) {
                                        setState(() {
                                          thisAppModel.mapData?.currentAddress =
                                              prediction.description.toString();
                                          thisAppModel.mapData?.currentDisplayName =
                                              prediction.structuredFormatting?.mainText;
                                        });
                                        final plist = GoogleMapsPlaces(
                                          apiKey: Config.googleApikey,
                                          apiHeaders: await const GoogleApiHeaders().getHeaders(),
                                        );
                                        String placeId = prediction.placeId ?? "0";
                                        final detail = await plist.getDetailsByPlaceId(placeId);
                                        final geometry = detail.result.geometry;
                                        final double? lat = geometry?.location.lat;
                                        final double? lang = geometry?.location.lng;
                                        setState(() {
                                          thisAppModel.mapData?.currentLatLng = LatLng(lat!, lang!);
                                        });

                                        if (kDebugMode) {
                                          print(thisAppModel.mapData?.currentLatLng!);
                                        }
                                        thisAppModel.mapController?.animateCamera(
                                            CameraUpdate.newCameraPosition(
                                                CameraPosition(
                                                    target: thisAppModel.mapData!.currentLatLng!,
                                                    zoom: 17)));
                                      }
                                    },
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(vertical: 12.h),
                                      child: Text(
                                        thisAppModel.mapData?.currentAddress ?? "Search address...",
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: thisAppModel.mapData?.currentAddress != null
                                              ? AppTheme.primary
                                              : AppTheme.normalGrey,
                                          
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ),
                              ),
                              Icon(Icons.search_rounded, color: AppTheme.colorSecondary, size: 22.sp),
                              SizedBox(width: 8.w),
                            ],
                          ),
                        )
                    ),
                    
                    // Zoom Buttons on the Left (Floating above bottom sheet)
                    DirectionPositioned(
                      left: 16.w,
                      bottom: 240.h + MediaQuery.of(context).padding.bottom + 16.h,
                      child: Column(
                        children: [
                          FloatingActionButton.small(
                            heroTag: "zoom_in_btn",
                            backgroundColor: Colors.white,
                            elevation: 4,
                            child: const Icon(Icons.add_rounded, color: AppTheme.primary),
                            onPressed: () {
                              thisAppModel.mapController?.animateCamera(CameraUpdate.zoomIn());
                            },
                          ),
                          SizedBox(height: 8.h),
                          FloatingActionButton.small(
                            heroTag: "zoom_out_btn",
                            backgroundColor: Colors.white,
                            elevation: 4,
                            child: const Icon(Icons.remove_rounded, color: AppTheme.primary),
                            onPressed: () {
                              thisAppModel.mapController?.animateCamera(CameraUpdate.zoomOut());
                            },
                          ),
                        ],
                      ),
                    ),
                    
                    // Control Action Buttons on the Right (Floating above bottom sheet)
                    DirectionPositioned(
                      right: 16.w,
                      bottom: 240.h + MediaQuery.of(context).padding.bottom + 16.h,
                      child: Column(
                        children: [
                          if (options!.showHistoryButton == true)
                            Padding(
                              padding: EdgeInsets.only(bottom: 8.h),
                              child: FloatingActionButton.small(
                                heroTag: "history_btn",
                                backgroundColor: Colors.white,
                                elevation: 4,
                                onPressed: () async {
                                  final result = await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) => const RecentPlacesScreen()),
                                  );
                                  if (result != null) {
                                    setState(() {
                                      thisAppModel.mapData?.currentLatLng =
                                          LatLng(result.latitude, result.longitude);
                                      thisAppModel.mapData?.currentAddress = result.address;
                                    });
                                    thisAppModel.mapController?.animateCamera(
                                        CameraUpdate.newCameraPosition(
                                            CameraPosition(
                                                target: thisAppModel.mapData!.currentLatLng!,
                                                zoom: 17)));
                                  }
                                },
                                child: const Icon(Icons.history, color: AppTheme.primary),
                              ),
                            ),
                          if (options!.showFavoriteButton == true)
                            Padding(
                              padding: EdgeInsets.only(bottom: 8.h),
                              child: FloatingActionButton.small(
                                heroTag: "fav_btn",
                                backgroundColor: Colors.white,
                                elevation: 4,
                                onPressed: () async {
                                  final result = await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) => const FavoritePlacesScreen()),
                                  );
                                  if (result != null) {
                                    setState(() {
                                      thisAppModel.mapData?.currentLatLng =
                                          LatLng(result.latitude, result.longitude);
                                      thisAppModel.mapData?.currentAddress = result.address;
                                    });
                                    thisAppModel.mapController?.animateCamera(
                                        CameraUpdate.newCameraPosition(
                                            CameraPosition(
                                                target: thisAppModel.mapData!.currentLatLng!,
                                                zoom: 17)));
                                  }
                                },
                                child: const Icon(Icons.favorite_border_rounded, color: Colors.redAccent),
                              ),
                            ),
                          FloatingActionButton.small(
                            heroTag: "my_location_btn",
                            backgroundColor: AppTheme.primary,
                            elevation: 4,
                            child: const Icon(Icons.my_location_rounded, color: AppTheme.colorSecondary),
                            onPressed: () {
                              setState(() {
                                acquiringLocation = true;
                              });
                              checkLocationService(context).then((LocationServicesStatus value) {
                                showToast(value);
                                if (value != LocationServicesStatus.enabled) {
                                  setState(() {
                                    acquiringLocation = false;
                                  });
                                }
                                else {
                                  getLocation().then((value) {
                                    setState(() {
                                      acquiringLocation = false;
                                      Position position = value;
                                      thisAppModel.mapData!.currentLatLng = LatLng(
                                          position.latitude,
                                          position.longitude);
                                      thisAppModel.mapData!.currentAddress = "Current Location";
                                    });
                                    thisAppModel.mapController?.animateCamera(
                                        CameraUpdate.newCameraPosition(
                                            CameraPosition(
                                                target: thisAppModel.mapData!.currentLatLng!,
                                                zoom: 17)));
                                  });
                                }
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    Center(
                      child: acquiringLocation != null && acquiringLocation! ? const CircularProgressIndicator() : Container(),
                    ),
                    
                    // Beautiful Rounded Bottom Card with Address Preview & Confirm Button
                    DirectionPositioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: showSaveButton!
                          ? Container(
                              padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 30.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F7FB),
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(32.r),
                                  topRight: Radius.circular(32.r),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 20,
                                    offset: const Offset(0, -6),
                                  ),
                                ],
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
                                        borderRadius: BorderRadius.circular(2.r),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 16.h),
                                  Text(
                                    options!.title ?? (translation(context)?.setLocation ?? "Set Location"),
                                    style: TextStyle(
                                      color: AppTheme.primary,
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w800,
                                      
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    Directionality.of(context) == TextDirection.rtl
                                        ? "تأكد من دقة الموقع على الخريطة"
                                        : "Please verify the pickup location accuracy",
                                    style: TextStyle(
                                      color: AppTheme.normalGrey,
                                      fontSize: 12.sp,
                                      
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  SizedBox(height: 16.h),
                                  // Selected Address Box
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF3F8),
                                      borderRadius: BorderRadius.circular(16.r),
                                      border: Border.all(color: const Color(0xFFE4E8EE), width: 1),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.all(8.r),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFFBEBD4),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.location_on_rounded,
                                            color: AppTheme.colorSecondary,
                                            size: 20.sp,
                                          ),
                                        ),
                                        SizedBox(width: 12.w),
                                        Expanded(
                                          child: Text(
                                            thisAppModel.mapData?.currentAddress != null
                                                ? Tools.formatDisplayAddress(thisAppModel.mapData!.currentAddress!, context)
                                                : (translation(context)?.selectLocation ?? "Select a location on the map"),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.sp,
                                              color: AppTheme.primary,
                                              
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 20.h),
                                  // Confirm Button
                                  SizedBox(
                                    height: 52.h,
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        final exactLatLng = await _mapWidgetKey.currentState?.getPinLatLng();
                                        if (exactLatLng != null) {
                                          thisAppModel.mapData?.currentLatLng = exactLatLng;
                                        }
                                        if (thisAppModel.mapData?.currentLatLng == null) {
                                          return;
                                        }
                                        place!.name = place!.type == 1
                                            ? (translation(context)?.homePlace ?? "Home")
                                            : place!.type == 2
                                                ? (translation(context)?.workPlace ?? "Work")
                                                : (thisAppModel.mapData?.currentDisplayName ?? "New Place");
                                        place!.address = thisAppModel.mapData?.currentAddress;
                                        place!.latitude = thisAppModel.mapData?.currentLatLng?.latitude;
                                        place!.longitude = thisAppModel.mapData?.currentLatLng?.longitude;
                                        if (action == "AddFavoritePlace" || action == "EditPlace") {
                                          place!.favorite = 1;
                                        } else {
                                          place!.favorite = 0;
                                        }

                                        if (action == "SetAddress") {
                                          Navigator.pop(context, place);
                                        } else {
                                          if (place!.type != 1 && place!.type != 2) {
                                            setState(() {
                                              if ((action == "AddFavoritePlace") || (action == "EditPlace")) {
                                                showSaveButton = false;
                                              }
                                            });

                                            _showTextInputDialog(context).then((value) {
                                              if (value != null) {
                                                place!.name = value.isEmpty ? "New Place" : value;
                                                thisAppModel.addPlaceEndpoint(place!, context);
                                              }
                                            }).whenComplete(() {
                                              setState(() {
                                                showSaveButton = true;
                                              });
                                            });
                                          } else {
                                            thisAppModel.addPlaceEndpoint(place!, context);
                                          }
                                        }
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: thisAppModel.mapData?.currentLatLng == null
                                            ? Colors.grey
                                            : AppTheme.colorSecondary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12.r),
                                        ),
                                        elevation: 0,
                                      ),
                                      child: thisAppModel.createPlaceLoadingState.inLoading()
                                          ? SizedBox(
                                              height: 24.h,
                                              width: 24.h,
                                              child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                            )
                                          : Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.check_circle_outline_rounded,
                                                  color: Colors.white,
                                                  size: 20.sp,
                                                ),
                                                SizedBox(width: 8.w),
                                                Text(
                                                  (translation(context)?.confirmLocation ?? "Confirm Location").toUpperCase(),
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16.sp,
                                                    
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    )
                  ]
              )
          );
        });
  }

  Future<String?> _showTextInputDialog(BuildContext context) async {
    return showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text(translation(context)?.savePlace ?? 'Save Place'),
            content: TextField(
              controller: _nameTextFieldController,
              autofocus: true,
              decoration: InputDecoration(hintText: translation(context)?.newPlace ?? "New Place"),
            ),
            actions: <Widget>[
              ElevatedButton(
                child: Text(translation(context)?.cancel ?? "CANCEL"),
                onPressed: () => Navigator.pop(context),
              ),
              ElevatedButton(
                child: Text(translation(context)?.save ?? 'SAVE'),
                onPressed: () =>
                    Navigator.pop(context, _nameTextFieldController.text),
              ),
            ],
          );
        });
  }

  void showToast(LocationServicesStatus value) {
    String text = "";
    if(value == LocationServicesStatus.disabled) {
      text = "Location service is disabled";
    }
    else if (value == LocationServicesStatus.denied) {
      text = "Location permission is denied";
    }
    else if (value == LocationServicesStatus.deniedForever) {
      text = "Location permission is permanently denied";
    }
    else if (value == LocationServicesStatus.disabled) {
      text = "Location service is disabled";
    }
    else {
      return;
    }
    InAppBanner.show(title: text, type: InAppBannerType.info);
  }
}

class PlaceSearchDelegate extends SearchDelegate<Prediction?> {
  final LatLng? currentLatLng;
  final String apiKey;

  PlaceSearchDelegate({this.currentLatLng, required this.apiKey}) : super(
    searchFieldLabel: "Search address...",
  );

  @override
  ThemeData appBarTheme(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.copyWith(
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: Colors.white,
        iconTheme: theme.iconTheme.copyWith(color: AppTheme.primary),
      ),
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        hintStyle: const TextStyle(color: AppTheme.normalGrey),
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear, color: AppTheme.primary),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back, color: AppTheme.primary),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildSearchResults(context);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildSearchResults(context);
  }

  Widget _buildSearchResults(BuildContext context) {
    if (query.isEmpty) {
      return Center(
        child: Text(
          "Search for places in Egypt",
          style: TextStyle(color: AppTheme.normalGrey, fontSize: 14.sp),
        ),
      );
    }

    if (query.length < 3) {
      return Center(
        child: Text(
          "Type at least 3 characters",
          style: TextStyle(color: AppTheme.normalGrey, fontSize: 14.sp),
        ),
      );
    }

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _searchAndSortPlaces(query),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}", style: const TextStyle(color: Colors.red)));
        }
        final results = snapshot.data ?? [];
        if (results.isEmpty) {
          return Center(
            child: Text(
              "No results found in Egypt",
              style: TextStyle(color: AppTheme.normalGrey, fontSize: 14.sp),
            ),
          );
        }
        return ListView.builder(
          itemCount: results.length,
          itemBuilder: (context, index) {
            final item = results[index];
            final Prediction prediction = item['prediction'];
            final double? distance = item['distance'];
            final String distanceText = distance != null
                ? (distance >= 1000
                    ? "${(distance / 1000).toStringAsFixed(1)} km"
                    : "${distance.toStringAsFixed(0)} m")
                : "";

            return ListTile(
              leading: const Icon(Icons.location_on, color: AppTheme.colorSecondary),
              title: Text(
                prediction.structuredFormatting?.mainText ?? prediction.description ?? "",
                style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                prediction.structuredFormatting?.secondaryText ?? "",
                style: const TextStyle(color: AppTheme.normalGrey),
              ),
              trailing: distanceText.isNotEmpty
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          distanceText,
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.sp,
                          ),
                        ),
                        Text(
                          "away",
                          style: TextStyle(
                            color: AppTheme.normalGrey,
                            fontSize: 10.sp,
                          ),
                        ),
                      ],
                    )
                  : null,
              onTap: () {
                close(context, prediction);
              },
            );
          },
        );
      },
    );
  }

  Future<List<Map<String, dynamic>>> _searchAndSortPlaces(String input) async {
    try {
      final plist = GoogleMapsPlaces(
        apiKey: apiKey,
        apiHeaders: await const GoogleApiHeaders().getHeaders(),
      );

      final LatLng referenceLatLng = currentLatLng ?? const LatLng(30.0444, 31.2357);
      final locationParam = Location(lat: referenceLatLng.latitude, lng: referenceLatLng.longitude);

      final response = await plist.autocomplete(
        input,
        components: [Component(Component.country, "eg")],
        location: locationParam,
        radius: 50000, // 50km bias around location
      );

      if (response.status != "OK" || response.predictions.isEmpty) {
        return [];
      }

      final List<Map<String, dynamic>> placesWithDetails = [];
      final predictions = response.predictions.take(5).toList();

      final detailsFutures = predictions.map((pred) => plist.getDetailsByPlaceId(pred.placeId!));
      final detailsResults = await Future.wait(detailsFutures);

      for (int i = 0; i < predictions.length; i++) {
        final pred = predictions[i];
        final detail = detailsResults[i];

        if (detail.status == "OK" && detail.result.geometry != null) {
          final lat = detail.result.geometry!.location.lat;
          final lng = detail.result.geometry!.location.lng;

          final double distance = Geolocator.distanceBetween(
            referenceLatLng.latitude,
            referenceLatLng.longitude,
            lat,
            lng,
          );

          placesWithDetails.add({
            'prediction': pred,
            'lat': lat,
            'lng': lng,
            'distance': distance,
          });
        } else {
          placesWithDetails.add({
            'prediction': pred,
            'lat': null,
            'lng': null,
            'distance': null,
          });
        }
      }

      placesWithDetails.sort((a, b) {
        if (a['distance'] == null && b['distance'] == null) return 0;
        if (a['distance'] == null) return 1;
        if (b['distance'] == null) return -1;
        return (a['distance'] as double).compareTo(b['distance'] as double);
      });

      return placesWithDetails;
    } catch (e) {
      if (kDebugMode) {
        print("Error in search autocomplete: $e");
      }
      return [];
    }
  }
}