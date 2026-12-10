import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';

import '../../services/service_locator.dart';
import '../../view_models/this_application_view_model.dart';
import '../../connection/utils.dart';

class GoogleMapWithIcon extends StatefulWidget {

  final LatLng? currentLatLng;
  final String? currentAddress;
  final double bottomPadding;

  const GoogleMapWithIcon({
    Key? key,
    this.currentLatLng,
    this.currentAddress,
    this.bottomPadding = 240.0,
  }) : super(key: key);

  @override
  GoogleMapWithIconState createState() => GoogleMapWithIconState();

}

class GoogleMapWithIconState extends State<GoogleMapWithIcon> {

  CameraPosition? cameraPosition;

  ThisApplicationViewModel? appModel = serviceLocator<ThisApplicationViewModel>();

  LatLng _initialTarget = const LatLng(30.0444, 31.2357); // Cairo fallback
  double _initialZoom = 12.0;
  bool _hasLocationPermission = false;
  Set<Marker> _markers = {};

  final GlobalKey _mapKey = GlobalKey();
  final GlobalKey _pinKey = GlobalKey();

  Future<LatLng?> getPinLatLng() async {
    if (appModel?.mapController == null) return null;
    try {
      final RenderBox? mapRenderBox = _mapKey.currentContext?.findRenderObject() as RenderBox?;
      final RenderBox? pinRenderBox = _pinKey.currentContext?.findRenderObject() as RenderBox?;
      
      if (mapRenderBox != null && pinRenderBox != null) {
        final Offset pinGlobalOffset = pinRenderBox.localToGlobal(Offset.zero);
        final double pinTipX = pinRenderBox.size.width / 2;
        final double pinTipY = pinRenderBox.size.height;
        final Offset pinTipGlobalOffset = pinGlobalOffset + Offset(pinTipX, pinTipY);
        final Offset pinTipLocalOffset = mapRenderBox.globalToLocal(pinTipGlobalOffset);
        
        final ScreenCoordinate screenCoordinate = ScreenCoordinate(
          x: pinTipLocalOffset.dx.round(),
          y: pinTipLocalOffset.dy.round(),
        );
        
        final LatLng latLng = await appModel!.mapController!.getLatLng(screenCoordinate);
        return latLng;
      }
    } catch (e) {
      if (kDebugMode) {
        print("Error getting pin LatLng: $e");
      }
    }
    return cameraPosition?.target ?? appModel?.mapData?.currentLatLng;
  }

  @override
  void initState() {
    appModel?.mapData = MapData();
    appModel?.mapData?.currentLatLng = widget.currentLatLng;
    appModel?.mapData?.currentAddress = widget.currentAddress;
    super.initState();
    _initializeLocation();
  }

  Future<void> _initializeLocation() async {
    if (appModel?.mapData?.currentLatLng != null) {
      if (!mounted) return;
      safeSetState(() {
        _initialTarget = appModel!.mapData!.currentLatLng!;
        _initialZoom = 15.0;
      });
      _updateMarker();
      _requestPermissionOnly();
      return;
    }

    try {
      final status = await checkLocationService(context);
      if (!mounted) return;
      if (status == LocationServicesStatus.enabled) {
        final position = await getLocation();
        if (!mounted) return;
        final currentLatLng = LatLng(position.latitude, position.longitude);
        // outside Egypt (e.g. travelling, emulators): the map is limited to Egypt, so
        // start from Cairo instead of a clamped border point
        final inEgypt = position.latitude >= 21.7 && position.latitude <= 31.7 &&
            position.longitude >= 24.7 && position.longitude <= 36.9;
        if (!inEgypt) {
          _setFallbackLocation();
          return;
        }
        safeSetState(() {
          _hasLocationPermission = true;
          _initialTarget = currentLatLng;
          _initialZoom = 15.0;
          appModel?.mapData?.currentLatLng = currentLatLng;
          appModel?.mapData?.currentAddress = "Current Location";
        });
        _updateMarker();
        if (appModel?.mapController != null) {
          appModel?.mapController?.moveCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(target: _initialTarget, zoom: 15.0),
            ),
          );
        }
      } else {
        _setFallbackLocation();
      }
    } catch (_) {
      _setFallbackLocation();
    }
  }

  void _setFallbackLocation() {
    if (!mounted) return;
    final fallbackLatLng = const LatLng(30.0444, 31.2357);
    safeSetState(() {
      _hasLocationPermission = false;
      _initialTarget = fallbackLatLng;
      _initialZoom = 12.0;
      appModel?.mapData?.currentLatLng = fallbackLatLng;
      appModel?.mapData?.currentAddress = (Directionality.of(context) == TextDirection.rtl ? "القاهرة، مصر" : "Cairo, Egypt");
    });
    _updateMarker();
  }

  Future<void> _requestPermissionOnly() async {
    try {
      final status = await checkLocationService(context);
      if (!mounted) return;
      if (status == LocationServicesStatus.enabled) {
        safeSetState(() {
          _hasLocationPermission = true;
        });
      }
    } catch (_) {}
  }

  void _updateMarker() {
    if (appModel?.mapData?.currentLatLng != null) {
      safeSetState(() {
        _markers = {
          Marker(
            markerId: const MarkerId('selected_place'),
            position: appModel!.mapData!.currentLatLng!,
            infoWindow: InfoWindow(
              title: appModel!.mapData!.currentAddress ?? 'Selected Location',
            ),
          ),
        };
      });
    }
  }

  void safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  @override
  void dispose() {
    appModel?.mapData?.clear();
    super.dispose();
  }

  //create getter for map
  Widget getMap() {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              GoogleMap( //Map widget from google_maps_flutter package
                key: _mapKey,
                zoomGesturesEnabled: true,
                scrollGesturesEnabled: true,
                rotateGesturesEnabled: true,
                tiltGesturesEnabled: true,
                padding: EdgeInsets.only(bottom: widget.bottomPadding),
                //enable Zoom in, out on map
                initialCameraPosition: CameraPosition( //initial position in map
                  target: _initialTarget,
                  zoom: _initialZoom, //initial zoom level
                ),
                mapType: MapType.normal,
                //map type
                myLocationEnabled: _hasLocationPermission,
                myLocationButtonEnabled: _hasLocationPermission,
                cameraTargetBounds: CameraTargetBounds(
                  LatLngBounds(
                    southwest: const LatLng(21.7, 24.7),
                    northeast: const LatLng(31.7, 36.9),
                  ),
                ),
                markers: _markers,
                onMapCreated: (controller) { //method called when map is created
                  safeSetState(() {
                    appModel?.mapController = controller;
                  });
                },
                onCameraMove: (CameraPosition _cameraPosition) {
                  safeSetState(() {
                    cameraPosition = _cameraPosition;
                  });
                },
                onCameraIdle: () async {
                  if (cameraPosition == null) return;
                  try {
                    List<Placemark> placeMarks = await placemarkFromCoordinates(
                        cameraPosition!.target.latitude,
                        cameraPosition!.target.longitude);

                    if (!mounted) return;

                    final resolvedName = SelectedPlaceDisplayNameResolver.resolve(placeMarks.first);
                    appModel?.setCurrentMapDisplayName(resolvedName);

                    appModel?.setCurrentMapAddress(
                        getAddressFromPlaceMark(placeMarks.first));

                    if (kDebugMode) {
                      print(appModel?.mapData?.currentAddress);
                    }

                    appModel?.setCurrentMapLatLng(
                        LatLng(cameraPosition!.target.latitude,
                            cameraPosition!.target.longitude));

                    _updateMarker();
                  } catch (_) {}
                },
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: widget.bottomPadding,
                child: Center(
                  child: appModel?.mapData?.currentAddress != null || appModel?.mapData?.currentLatLng != null
                      ? Padding(
                          key: _pinKey,
                          padding: const EdgeInsets.only(bottom: 35),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.25),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                ),
                                padding: const EdgeInsets.all(8),
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  color: AppTheme.colorSecondary,
                                  size: 28,
                                ),
                              ),
                              Container(
                                width: 3,
                                height: 8,
                                color: AppTheme.primary,
                              ),
                            ],
                          ),
                        )
                      : const SizedBox(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return getMap();
  }

  String? getAddressFromPlaceMark(Placemark first) {
    if (kDebugMode) {
      print(' ${first.locality}, ${first.administrativeArea},${first.subLocality}, ${first.subAdministrativeArea},${first.thoroughfare}, ${first.subThoroughfare}');
    }

    return "${first.administrativeArea}, ${first.street!}, ${first.country!}";
  }
}
