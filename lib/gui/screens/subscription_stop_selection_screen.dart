import 'dart:math';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/screens/round_trip_checkout_screen.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:beepgo_customer/gui/screens/regular_subscription_details_screen.dart';
import 'package:beepgo_customer/gui/screens/subscription_selection.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/model/place.dart';
import 'package:beepgo_customer/model/subscription_pass.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

class SubscriptionStopSelectionScreen extends StatefulWidget {
  final SubscriptionSelectionState state;
  final SubscriptionRoute route;
  final LatLng? userLocation;
  final TripOccurrenceItem? returnOccurrence;
  final RoundTripApi? roundTripApiOverride;

  const SubscriptionStopSelectionScreen({
    Key? key,
    required this.state,
    required this.route,
    this.userLocation,
    this.returnOccurrence,
    this.roundTripApiOverride,
  }) : super(key: key);

  @override
  State<SubscriptionStopSelectionScreen> createState() => _SubscriptionStopSelectionScreenState();
}

class _SubscriptionStopSelectionScreenState extends State<SubscriptionStopSelectionScreen> {
  bool _isMapMode = false;
  LatLng? _currentGpsLocation;

  Map<String, dynamic>? _selectedStartStop;
  Map<String, dynamic>? _selectedEndStop;
  Map<String, dynamic>? _recommendedStartStop;
  double? _recommendedDistanceMeters;
  Map<String, dynamic>? _resolvedReturnStops;
  bool _isLoadingRoundTripStops = false;
  String? _roundTripStopError;

  RoundTripApi? _resolveRoundTripApi(BuildContext ctx) {
    if (widget.roundTripApiOverride != null) return widget.roundTripApiOverride;
    try {
      final token = ctx.read<ThisApplicationViewModel>().apiToken;
      return (token == null || token.isEmpty) ? null : RoundTripApi(token);
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _allStops = [];

  List<Map<String, dynamic>> get _validDownstreamStops {
    if (_selectedStartStop == null) return [];
    final startIndex = _allStops.indexWhere((s) => s['id'] == _selectedStartStop!['id']);
    if (startIndex < 0 || startIndex >= _allStops.length - 1) return [];
    return _allStops.sublist(startIndex + 1);
  }

  @override
  void initState() {
    super.initState();
    _currentGpsLocation = widget.userLocation;
    _initStops();
    if (_currentGpsLocation == null) {
      _fetchGpsLocation();
    } else {
      _calculateNearestBoardingStop(_currentGpsLocation!);
    }
  }

  void _initStops() {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final routeStops = widget.route.stops;

    // Check if selectedOccurrence has stop timings
    Map<String, String> stopTimesMap = {};
    if (widget.state.selectedOccurrence != null) {
      for (var t in widget.state.selectedOccurrence!.stopTimings) {
        final sId = t['stop_id']?.toString();
        final pTime = t['planned_time']?.toString() ?? t['time_offset']?.toString();
        if (sId != null && pTime != null && pTime.isNotEmpty) {
          stopTimesMap[sId] = pTime;
        }
      }
    }

    _allStops = [];
    for (int i = 0; i < routeStops.length; i++) {
      final subStop = routeStops[i];
      final stopIdStr = subStop.id ?? '';
      
      // Resolve lat/lng from subStop directly or vm.stops
      double lat = subStop.lat ?? 0.0;
      double lng = subStop.lng ?? 0.0;
      if ((lat == 0.0 || lng == 0.0) && vm.stops.isNotEmpty) {
        try {
          final matched = vm.stops.firstWhere((s) => s.id.toString() == stopIdStr || s.name == subStop.name);
          lat = double.tryParse(matched.lat ?? '') ?? 0.0;
          lng = double.tryParse(matched.lng ?? '') ?? 0.0;
        } catch (_) {}
      }

      String? estTime = stopTimesMap[stopIdStr];
      estTime ??= subStop.plannedTime ?? (subStop.timeOffset.isNotEmpty ? subStop.timeOffset : null);

      _allStops.add({
        'id': stopIdStr.isNotEmpty ? stopIdStr : (i + 1).toString(),
        'name': subStop.name,
        'lat': lat,
        'lng': lng,
        'order': i + 1,
        'route_order': i + 1,
        'description': subStop.description,
        'estimated_time': estTime,
      });
    }

    // Pre-select if state already has start/end stops
    if (widget.state.startStopId != null) {
      try {
        _selectedStartStop = _allStops.firstWhere((s) => s['id'].toString() == widget.state.startStopId.toString());
      } catch (_) {}
    }
    if (_selectedStartStop != null && _selectedEndStop != null && widget.returnOccurrence != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _validateRoundTripStops();
      });
    }
  }

  Future<void> _validateRoundTripStops() async {
    if (widget.returnOccurrence == null) return;
    if (_selectedStartStop == null || _selectedEndStop == null) {
      setState(() {
        _resolvedReturnStops = null;
        _roundTripStopError = null;
        _isLoadingRoundTripStops = false;
      });
      return;
    }
    final api = _resolveRoundTripApi(context);
    final outboundId = widget.state.selectedOccurrence?.plannedTripId;
    final startId = int.tryParse(_selectedStartStop!['id']?.toString() ?? '');
    final endId = int.tryParse(_selectedEndStop!['id']?.toString() ?? '');
    if (api == null || outboundId == null || startId == null || endId == null) return;

    setState(() {
      _isLoadingRoundTripStops = true;
      _roundTripStopError = null;
      _resolvedReturnStops = null;
    });
    try {
      final avail = await api.availability(
        outboundId: outboundId,
        seats: 1,
        subscription: true,
        pickupId: startId,
        dropoffId: endId,
      );
      if (!mounted) return;
      final selectedReturnId = widget.returnOccurrence!.plannedTripId;
      final returnStillValid = avail.trips.any(
        (t) => t.plannedTripId == selectedReturnId,
      );
      setState(() {
        _isLoadingRoundTripStops = false;
        if (!returnStillValid) {
          _roundTripStopError =
              'ميعاد العودة المختار مش متاح للمحطات دي. ارجع واختار ميعاد تاني أو محطات متوافقة.';
        } else {
          _resolvedReturnStops = avail.stops;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingRoundTripStops = false;
        _roundTripStopError = e is RoundTripApiError
            ? e.message
            : 'تعذر التحقق من محطات رحلة العودة المتوافقة.';
      });
    }
  }

  Future<void> _fetchGpsLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
          Position pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 4),
          );
          if (mounted) {
            final loc = LatLng(pos.latitude, pos.longitude);
            setState(() {
              _currentGpsLocation = loc;
            });
            _calculateNearestBoardingStop(loc);
          }
        }
      }
    } catch (_) {}
  }

  void _calculateNearestBoardingStop(LatLng loc) {
    if (_allStops.isEmpty) return;

    double minDist = double.infinity;
    Map<String, dynamic>? nearest;

    // Evaluate only eligible pickup stops (all except terminal dropoff stop)
    final eligibleStops = _allStops.length > 1 ? _allStops.sublist(0, _allStops.length - 1) : _allStops;

    for (var stop in eligibleStops) {
      final sLat = double.tryParse(stop['lat'].toString()) ?? 0.0;
      final sLng = double.tryParse(stop['lng'].toString()) ?? 0.0;
      if (sLat == 0.0 || sLng == 0.0) continue;

      final distM = _distanceInMeters(loc.latitude, loc.longitude, sLat, sLng);
      if (distM < minDist) {
        minDist = distM;
        nearest = stop;
      }
    }

    if (nearest != null && mounted) {
      setState(() {
        _recommendedStartStop = nearest;
        _recommendedDistanceMeters = minDist;
      });
    }
  }

  double _distanceInMeters(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295;
    final a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742000 * asin(sqrt(a));
  }

  void _applyUseMyLocation() {
    if (_currentGpsLocation == null) {
      _fetchGpsLocation();
      return;
    }
    _calculateNearestBoardingStop(_currentGpsLocation!);

    if (_recommendedStartStop != null) {
      setState(() {
        _selectedStartStop = _recommendedStartStop;
        // Reset downstream destination if no longer valid
        if (_selectedEndStop != null) {
          final downstream = _validDownstreamStops;
          final stillValid = downstream.any((s) => s['id'] == _selectedEndStop!['id']);
          if (!stillValid) {
            _selectedEndStop = null;
          }
        }
      });
      _validateRoundTripStops();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم اختيار محطة الركوب الأقرب: ${_recommendedStartStop!['name']}'),
          backgroundColor: _navy,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openBoardingStopSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            // Keep stops in strict canonical route order
            final filteredStops = _allStops.where((s) {
              final name = (s['name'] ?? '').toString().toLowerCase();
              return searchQuery.isEmpty || name.contains(searchQuery.toLowerCase());
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    translation(context)?.chooseBoardingStop ?? 'اختر محطة الركوب (من)',
                    style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (val) => setModalState(() => searchQuery = val),
                          decoration: InputDecoration(
                            hintText: 'ابحث عن محطة...',
                            prefixIcon: const Icon(Icons.search_rounded, color: _navy),
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        decoration: BoxDecoration(
                          color: _navy.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: IconButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _pickBoardingStopOnMap();
                          },
                          icon: const Icon(Icons.map_outlined, color: _navy),
                          tooltip: 'تحديد من الخريطة',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  Expanded(
                    child: ListView.separated(
                      itemCount: filteredStops.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final stop = filteredStops[idx];
                        final isRecommended = _recommendedStartStop != null && _recommendedStartStop!['id'] == stop['id'];
                        final isSelected = _selectedStartStop != null && _selectedStartStop!['id'] == stop['id'];
                        final stopOrder = stop['order'] ?? (_allStops.indexOf(stop) + 1);
                        final estTime = stop['estimated_time'];

                        return ListTile(
                          onTap: () {
                            setState(() {
                              _selectedStartStop = stop;
                              // Clear drop-off if no longer downstream
                              if (_selectedEndStop != null) {
                                final downstream = _validDownstreamStops;
                                final stillValid = downstream.any((s) => s['id'] == _selectedEndStop!['id']);
                                if (!stillValid) {
                                  _selectedEndStop = null;
                                }
                              }
                            });
                            _validateRoundTripStops();
                            Navigator.pop(ctx);
                          },
                          leading: CircleAvatar(
                            backgroundColor: isSelected ? _navy : Colors.grey.shade100,
                            child: Text(
                              '$stopOrder',
                              style: TextStyle(
                                color: isSelected ? Colors.white : _navy,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            stop['name'] ?? '',
                            style: TextStyle(
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: _txtPrimary,
                            ),
                          ),
                          subtitle: estTime != null && estTime.toString().isNotEmpty
                              ? Text(
                                  'الموعد المتوقع: ${Tools.formatEstimatedTime(estTime)}',
                                  style: TextStyle(fontSize: 12.sp, color: _navy, fontWeight: FontWeight.w600),
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (estTime != null && estTime.toString().isNotEmpty)
                                Container(
                                  margin: EdgeInsets.only(left: isRecommended ? 6.w : 0, right: isRecommended ? 0 : 6.w),
                                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                  decoration: BoxDecoration(
                                    color: _navy.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(6.r),
                                  ),
                                  child: Text(
                                    Tools.formatEstimatedTime(estTime),
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.bold,
                                      color: _navy,
                                    ),
                                  ),
                                ),
                              if (isRecommended)
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                                  decoration: BoxDecoration(
                                    color: _gold.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Text(
                                    translation(context)?.nearestToYou ?? 'الأقرب إليك',
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openDestinationStopSelector() {
    if (_selectedStartStop == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار محطة الركوب (من) أولاً'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final downstreamStops = _validDownstreamStops;
    if (downstreamStops.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد محطات تالية متوفرة على هذا المسار'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredStops = downstreamStops.where((s) {
              final name = (s['name'] ?? '').toString().toLowerCase();
              return searchQuery.isEmpty || name.contains(searchQuery.toLowerCase());
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    translation(context)?.chooseDestinationStop ?? 'اختر محطة النزول (إلى)',
                    style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (val) => setModalState(() => searchQuery = val),
                          decoration: InputDecoration(
                            hintText: 'ابحث عن محطة...',
                            prefixIcon: const Icon(Icons.search_rounded, color: _navy),
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        decoration: BoxDecoration(
                          color: _navy.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: IconButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _pickBoardingStopOnMap();
                          },
                          icon: const Icon(Icons.map_outlined, color: _navy),
                          tooltip: 'تحديد من الخريطة',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  Expanded(
                    child: filteredStops.isEmpty
                        ? const Center(child: Text('لا توجد محطات تالية متوفرة على هذا المسار'))
                        : ListView.separated(
                            itemCount: filteredStops.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, idx) {
                              final stop = filteredStops[idx];
                              final isSelected = _selectedEndStop != null && _selectedEndStop!['id'] == stop['id'];
                              final stopOrder = stop['order'] ?? (_allStops.indexOf(stop) + 1);

                              final estTime = stop['estimated_time'];

                              return ListTile(
                                onTap: () {
                                  setState(() {
                                    _selectedEndStop = stop;
                                  });
                                  _validateRoundTripStops();
                                  Navigator.pop(ctx);
                                },
                                leading: CircleAvatar(
                                  backgroundColor: isSelected ? _navy : Colors.grey.shade100,
                                  child: Text(
                                    '$stopOrder',
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : _navy,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  stop['name'] ?? '',
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    color: _txtPrimary,
                                  ),
                                ),
                                subtitle: estTime != null && estTime.toString().isNotEmpty
                                    ? Text(
                                        'الموعد المتوقع: ${Tools.formatEstimatedTime(estTime)}',
                                        style: TextStyle(fontSize: 12.sp, color: _navy, fontWeight: FontWeight.w600),
                                      )
                                    : null,
                                trailing: (estTime != null && estTime.toString().isNotEmpty)
                                    ? Container(
                                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                        decoration: BoxDecoration(
                                          color: _navy.withOpacity(0.08),
                                          borderRadius: BorderRadius.circular(6.r),
                                        ),
                                        child: Text(
                                          Tools.formatEstimatedTime(estTime),
                                          style: TextStyle(
                                            fontSize: 11.sp,
                                            fontWeight: FontWeight.bold,
                                            color: _navy,
                                          ),
                                        ),
                                      )
                                    : null,
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _pickBoardingStopOnMap() async {
    if (_allStops.isEmpty) return;

    final Place? place = await Navigator.push<Place>(
      context,
      MaterialPageRoute(
        builder: (_) => const SetLocationOnMapScreen(action: "SetAddress"),
      ),
    );

    if (place == null || place.latitude == null || place.longitude == null) return;

    final loc = LatLng(place.latitude!, place.longitude!);
    Map<String, dynamic>? nearest;
    double minDist = double.infinity;

    for (var stop in _allStops) {
      final sLat = double.tryParse(stop['lat'].toString()) ?? 0.0;
      final sLng = double.tryParse(stop['lng'].toString()) ?? 0.0;
      if (sLat == 0.0 || sLng == 0.0) continue;

      final d = _distanceInMeters(loc.latitude, loc.longitude, sLat, sLng);
      if (d < minDist) {
        minDist = d;
        nearest = stop;
      }
    }

    if (nearest != null && mounted) {
      setState(() {
        _selectedStartStop = nearest;
        // Reset downstream if no longer valid
        if (_selectedEndStop != null) {
          final downstream = _validDownstreamStops;
          final stillValid = downstream.any((s) => s['id'] == _selectedEndStop!['id']);
          if (!stillValid) {
            _selectedEndStop = null;
          }
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تحديد محطة الركوب: ${nearest['name']}'),
          backgroundColor: _navy,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pickDestinationStopOnMap() async {
    if (_selectedStartStop == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار محطة الركوب (من) أولاً'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final downstreamStops = _validDownstreamStops;
    if (downstreamStops.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد محطات تالية متوفرة على هذا المسار'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final Place? place = await Navigator.push<Place>(
      context,
      MaterialPageRoute(
        builder: (_) => const SetLocationOnMapScreen(action: "SetAddress"),
      ),
    );

    if (place == null || place.latitude == null || place.longitude == null) return;

    final loc = LatLng(place.latitude!, place.longitude!);
    Map<String, dynamic>? nearest;
    double minDist = double.infinity;

    for (var stop in downstreamStops) {
      final sLat = double.tryParse(stop['lat'].toString()) ?? 0.0;
      final sLng = double.tryParse(stop['lng'].toString()) ?? 0.0;
      if (sLat == 0.0 || sLng == 0.0) continue;

      final d = _distanceInMeters(loc.latitude, loc.longitude, sLat, sLng);
      if (d < minDist) {
        minDist = d;
        nearest = stop;
      }
    }

    if (nearest != null && mounted) {
      setState(() {
        _selectedEndStop = nearest;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تحديد محطة النزول: ${nearest['name']}'),
          backgroundColor: _navy,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _proceedToDetails() {
    if (_selectedStartStop == null || _selectedEndStop == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى تحديد محطتي الركوب والنزول للمتابعة'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final selectedReturn = widget.returnOccurrence;
    if (selectedReturn != null) {
      final api = _resolveRoundTripApi(context);
      final pickupId = int.tryParse(_selectedStartStop!['id'].toString());
      final dropoffId = int.tryParse(_selectedEndStop!['id'].toString());
      final outboundId = widget.state.selectedOccurrence?.plannedTripId;
      if (api == null || pickupId == null || dropoffId == null || outboundId == null) return;
      if (_roundTripStopError != null) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => RoundTripCheckoutScreen(
        api: api,
        outboundId: outboundId,
        returnId: selectedReturn.plannedTripId,
        pickupId: pickupId,
        dropoffId: dropoffId,
        pickupName: _selectedStartStop!['name'].toString(),
        dropoffName: _selectedEndStop!['name'].toString(),
        plannedDate: widget.state.selectedOccurrence!.plannedDate,
        outboundPickupTime: widget.state.selectedOccurrence!.getPickupTimeForStop('$pickupId') ??
            widget.state.selectedOccurrence!.startTime,
        routeName: widget.route.primaryRouteTitle().isNotEmpty
            ? widget.route.primaryRouteTitle()
            : null,
        seats: 1,
        subscription: true,
      )));
      return;
    }

    widget.state.startStopId = _selectedStartStop!['id'].toString();
    widget.state.endStopId = _selectedEndStop!['id'].toString();
    
    // Update pickup departure time if occurrence is selected
    String? pickupTime;
    if (widget.state.selectedOccurrence != null) {
      pickupTime = widget.state.selectedOccurrence!.getPickupTimeForStop(widget.state.startStopId) ??
          widget.state.selectedOccurrence!.startTime;
      widget.state.selectedTime = pickupTime;
    }

    final updatedRoute = widget.route.copyWith(
      from: _selectedStartStop!['name'] ?? widget.route.from,
      to: _selectedEndStop!['name'] ?? widget.route.to,
      departureTime: pickupTime ?? widget.route.departureTime,
    );

    widget.state.selectedRoute = updatedRoute;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegularSubscriptionDetailsScreen(
          state: widget.state,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final configuredRouteTitle = widget.route.primaryRouteTitle();
    final routeName = configuredRouteTitle.isNotEmpty
        ? getLocalizedValue(context, configuredRouteTitle)
        : (widget.route.from.isNotEmpty && widget.route.to.isNotEmpty
            ? '${widget.route.from} ${isRtl ? '←' : '→'} ${widget.route.to}'
            : 'خط الاشتراك');

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _navy,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          routeName,
          style: TextStyle(color: Colors.white, fontSize: 18.sp, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Main Selection Area
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(20.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Selected Occurrence Reminder Banner
                    if (widget.state.selectedOccurrence != null) ...[
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                        margin: EdgeInsets.only(bottom: 16.h),
                        decoration: BoxDecoration(
                          color: _gold.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(color: _gold.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.schedule_rounded, color: _navy, size: 22.r),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'الرحلة: ${widget.state.selectedOccurrence!.plannedDate}',
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.bold,
                                      color: _navy,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    'موعد انطلاق الرحلة: ${Tools.formatEstimatedTime(widget.state.selectedOccurrence!.startTime)}',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                      color: _txtPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: _navy,
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Text(
                                'محددة',
                                style: TextStyle(fontSize: 11.sp, color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Use My Location Action
                    GestureDetector(
                      onTap: _applyUseMyLocation,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                        decoration: BoxDecoration(
                          color: _navy.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(color: _navy.withOpacity(0.15)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.my_location_rounded, color: _navy),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                translation(context)?.useMyLocation ?? 'استخدم موقعي الحالي',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: _navy),
                              ),
                            ),
                            if (_recommendedStartStop != null)
                              Text(
                                _recommendedDistanceMeters != null
                                    ? '${_recommendedStartStop!['name']} (${(_recommendedDistanceMeters! / 1000).toStringAsFixed(1)} كم)'
                                    : '${_recommendedStartStop!['name']}',
                                style: TextStyle(fontSize: 12.sp, color: _neutral),
                              ),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(height: 24.h),

                    // Boarding Stop Field (من)
                    Text(
                      translation(context)?.chooseBoardingStop ?? 'اختر محطة الركوب (من)',
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
                    ),
                    SizedBox(height: 8.h),
                    GestureDetector(
                      onTap: _openBoardingStopSelector,
                      child: Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_rounded, color: Colors.green),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Text(
                                _selectedStartStop != null
                                    ? _selectedStartStop!['name']
                                    : (translation(context)?.chooseBoardingStop ?? 'انقر لاختيار محطة الركوب'),
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: _selectedStartStop != null ? FontWeight.bold : FontWeight.normal,
                                  color: _selectedStartStop != null ? _txtPrimary : _neutral,
                                ),
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down_rounded, color: _neutral),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(height: 20.h),

                    // Drop-off Stop Field (إلى)
                    Text(
                      translation(context)?.chooseDestinationStop ?? 'اختر محطة النزول (إلى)',
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
                    ),
                    SizedBox(height: 8.h),
                    GestureDetector(
                      onTap: () {
                        if (_selectedStartStop == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('يرجى اختيار محطة الركوب (من) أولاً'),
                              backgroundColor: Colors.orange,
                            ),
                          );
                          return;
                        }
                        _openDestinationStopSelector();
                      },
                      child: Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_rounded, color: Colors.redAccent),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Text(
                                _selectedEndStop != null
                                    ? _selectedEndStop!['name']
                                    : (translation(context)?.chooseDestinationStop ?? 'انقر لاختيار محطة النزول'),
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: _selectedEndStop != null ? FontWeight.bold : FontWeight.normal,
                                  color: _selectedEndStop != null ? _txtPrimary : _neutral,
                                ),
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down_rounded, color: _neutral),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(height: 20.h),

                    if (widget.returnOccurrence != null &&
                        _selectedStartStop != null &&
                        _selectedEndStop != null) ...[
                      _buildReturnStopsPreviewCard(),
                      SizedBox(height: 20.h),
                    ],

                    // Ordered Route Timeline Preview
                    Text(
                      'مسار الرحلة الكامل',
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
                    ),
                    SizedBox(height: 12.h),
                    Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: _allStops.map((stop) {
                          final isBoarding = _selectedStartStop != null && _selectedStartStop!['id'] == stop['id'];
                          final isDropoff = _selectedEndStop != null && _selectedEndStop!['id'] == stop['id'];
                          final stopOrder = stop['order'] ?? (_allStops.indexOf(stop) + 1);

                          final estTime = stop['estimated_time'];

                          return Padding(
                            padding: EdgeInsets.symmetric(vertical: 6.h),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 12.r,
                                  backgroundColor: isBoarding
                                      ? Colors.green
                                      : isDropoff
                                          ? Colors.redAccent
                                          : Colors.grey.shade300,
                                  child: Text(
                                    '$stopOrder',
                                    style: TextStyle(fontSize: 11.sp, color: (isBoarding || isDropoff) ? Colors.white : _txtPrimary),
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Text(
                                    stop['name'] ?? '',
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: (isBoarding || isDropoff) ? FontWeight.bold : FontWeight.normal,
                                      color: (isBoarding || isDropoff) ? _navy : _txtPrimary,
                                    ),
                                  ),
                                ),
                                if (estTime != null && estTime.toString().isNotEmpty)
                                  Container(
                                    margin: EdgeInsets.symmetric(horizontal: 6.w),
                                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                    decoration: BoxDecoration(
                                      color: (isBoarding || isDropoff) ? _navy.withOpacity(0.1) : Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(6.r),
                                    ),
                                    child: Text(
                                      Tools.formatEstimatedTime(estTime),
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.bold,
                                        color: (isBoarding || isDropoff) ? _navy : _neutral,
                                      ),
                                    ),
                                  ),
                                if (isBoarding)
                                  Text('(الركوب)', style: TextStyle(fontSize: 12.sp, color: Colors.green, fontWeight: FontWeight.bold)),
                                if (isDropoff)
                                  Text('(النزول)', style: TextStyle(fontSize: 12.sp, color: Colors.redAccent, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Continue Bar
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, -4)),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52.h,
                child: ElevatedButton(
                  onPressed: (_selectedStartStop != null &&
                          _selectedEndStop != null &&
                          !_isLoadingRoundTripStops &&
                          (widget.returnOccurrence == null ||
                              _roundTripStopError == null))
                      ? _proceedToDetails
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _navy,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                  ),
                  child: Text(
                    'متابعة الباقات',
                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReturnStopsPreviewCard() {
    if (_isLoadingRoundTripStops) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                'جاري التحقق من محطات رحلة العودة المتوافقة...',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: _txtPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_roundTripStopError != null) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 20.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    _roundTripStopError!,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade800,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: _validateRoundTripStops,
                icon: Icon(Icons.refresh_rounded, size: 15.sp),
                label: const Text('إعادة التحقق'),
              ),
            ),
          ],
        ),
      );
    }

    final stops = _resolvedReturnStops;
    if (stops == null || stops.isEmpty) return const SizedBox.shrink();

    final retPickup = stops['pickup_stop_name']?.toString() ?? '—';
    final retDropoff = stops['dropoff_stop_name']?.toString() ?? '—';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: const Color(0xFF15803D), size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'محطات رحلة العودة المتوافقة تلقائياً',
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF14532D),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            'الركوب في العودة: $retPickup',
            style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: _txtPrimary),
          ),
          SizedBox(height: 4.h),
          Text(
            'النزول في العودة: $retDropoff',
            style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: _txtPrimary),
          ),
        ],
      ),
    );
  }
}
