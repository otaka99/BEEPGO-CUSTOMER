import 'dart:math';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/gui/screens/round_trip_checkout_screen.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/model/trip_occurrence_item.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_departure_screen_widgets.dart';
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
  LatLng? _currentGpsLocation;

  Map<String, dynamic>? _selectedStartStop;
  Map<String, dynamic>? _selectedEndStop;
  Map<String, dynamic>? _recommendedStartStop;
  Map<String, dynamic>? _resolvedReturnStops;
  bool _isLoadingRoundTripStops = false;
  String? _roundTripStopError;
  // Return departures the server accepts for the chosen stops (see the same
  // logic in ShuttleStopSelectionScreen).
  List<TripOccurrenceItem> _compatibleReturns = const [];
  TripOccurrenceItem? _returnOverride;
  bool _returnAutoChanged = false;

  TripOccurrenceItem? get _effectiveReturn =>
      _returnOverride ?? widget.returnOccurrence;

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

  // "HH:mm" / "HH:mm:ss" -> minutes since midnight
  int? _toMinutes(String? time) {
    if (time == null) return null;
    // also accepts "yyyy-MM-dd HH:mm[:ss]"
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(time);
    if (m == null) return null;
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  String _fromMinutes(int minutes) {
    final wrapped = ((minutes % 1440) + 1440) % 1440;
    return '${(wrapped ~/ 60).toString().padLeft(2, '0')}:${(wrapped % 60).toString().padLeft(2, '0')}';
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

    // Stop times can belong to another departure (the route template, or timings the
    // server copied from it): anchor them on the chosen departure. The first stop must
    // match the departure time; every stop moves by the same difference.
    int shiftMinutes = 0;
    if (widget.state.selectedOccurrence != null && routeStops.isNotEmpty) {
      final occStart = _toMinutes(widget.state.selectedOccurrence!.startTime);
      final firstStop = routeStops.first;
      final firstStopTime = stopTimesMap[firstStop.id ?? ''] ??
          firstStop.plannedTime ??
          (firstStop.timeOffset.isNotEmpty ? firstStop.timeOffset : null);
      final firstStart = _toMinutes(firstStopTime);
      if (occStart != null && firstStart != null) {
        shiftMinutes = occStart - firstStart;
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

      final String? rawTime = stopTimesMap[stopIdStr] ??
          subStop.plannedTime ??
          (subStop.timeOffset.isNotEmpty ? subStop.timeOffset : null);
      final rawMinutes = _toMinutes(rawTime);
      final String? estTime = (rawMinutes != null && shiftMinutes != 0)
          ? _fromMinutes(rawMinutes + shiftMinutes)
          : rawTime;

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

  TripOccurrenceItem _closestReturn(
    List<TripOccurrenceItem> options,
    TripOccurrenceItem original,
  ) {
    int minutes(TripOccurrenceItem o) {
      final date = DateTime.tryParse(o.plannedDate) ?? DateTime(2000);
      final parts = o.departureTime.split(':');
      final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
      final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
      return date.difference(DateTime(2000)).inMinutes + h * 60 + m;
    }
    final target = minutes(original);
    return options.reduce(
      (a, b) => (minutes(a) - target).abs() <= (minutes(b) - target).abs() ? a : b,
    );
  }

  Future<void> _validateRoundTripStops() async {
    if (widget.returnOccurrence == null) return;
    if (_selectedStartStop == null || _selectedEndStop == null) {
      setState(() {
        _resolvedReturnStops = null;
        _roundTripStopError = null;
        _isLoadingRoundTripStops = false;
        _compatibleReturns = const [];
        _returnOverride = null;
        _returnAutoChanged = false;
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
      final original = widget.returnOccurrence!;
      final sortedReturns = avail.trips.toList()
        ..sort((a, b) => ('${a.plannedDate} ${a.departureTime}')
            .compareTo('${b.plannedDate} ${b.departureTime}'));
      //one chip per departure time: several vehicles can share a time, keep the chosen one
      final returnsByTime = <String, TripOccurrenceItem>{};
      for (final t in sortedReturns) {
        final key = '${t.plannedDate} ${t.departureTime}';
        if (!returnsByTime.containsKey(key) || t.plannedTripId == original.plannedTripId) {
          returnsByTime[key] = t;
        }
      }
      final compatible = returnsByTime.values.toList();
      final returnStillValid = compatible.any(
        (t) => t.plannedTripId == original.plannedTripId,
      );
      setState(() {
        _isLoadingRoundTripStops = false;
        _compatibleReturns = compatible;
        _returnOverride = null;
        _returnAutoChanged = false;
        if (compatible.isEmpty) {
          _roundTripStopError =
              'مفيش رحلة عودة بتخدم المحطات دي. اختار محطة ركوب أو نزول تانية.';
        } else {
          if (!returnStillValid) {
            _returnOverride = _closestReturn(compatible, original);
            _returnAutoChanged = true;
          }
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
      InAppBanner.show(title: 'تم اختيار محطة الركوب الأقرب: ${_recommendedStartStop!['name']}', type: InAppBannerType.success);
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
      InAppBanner.show(title: 'يرجى اختيار محطة الركوب (من) أولاً', type: InAppBannerType.warning);
      return;
    }

    final downstreamStops = _validDownstreamStops;
    if (downstreamStops.isEmpty) {
      InAppBanner.show(title: 'لا توجد محطات تالية متوفرة على هذا المسار', type: InAppBannerType.warning);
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

      InAppBanner.show(title: 'تم تحديد محطة الركوب: ${nearest['name']}', type: InAppBannerType.success);
    }
  }

  void _proceedToDetails() {
    if (_selectedStartStop == null || _selectedEndStop == null) {
      InAppBanner.show(title: 'يرجى تحديد محطتي الركوب والنزول للمتابعة', type: InAppBannerType.warning);
      return;
    }

    final selectedReturn = _effectiveReturn;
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

    // Selected trip date & departure time
    final occurrence = widget.state.selectedOccurrence;
    String formattedTripDate = occurrence?.plannedDate ?? '';
    try {
      final parsedDate = DateTime.parse(formattedTripDate.trim().split(' ').first);
      formattedTripDate = Tools.getFormattedDateOnly(parsedDate.millisecondsSinceEpoch, Localizations.localeOf(context));
    } catch (_) {}
    final formattedDepartureTime = Tools.formatEstimatedTime(occurrence?.startTime ?? widget.state.selectedTime);
    final startStopTime = _selectedStartStop?['estimated_time'];
    final endStopTime = _selectedEndStop?['estimated_time'];

    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          BeepGoDepartureHeader(
            title: isRtl ? 'اختر محطتي الصعود والنزول' : 'Choose boarding & drop-off stops',
            subtitle: isRtl
                ? 'حدد محطة الصعود ومحطة النزول من قائمة محطات الرحلة'
                : 'Pick your boarding and drop-off stops from the trip stops',
            currentStep: 3,
            totalSteps: 4,
            roundTrip: widget.returnOccurrence != null,
            roundTripSupported: false,
            onModeChanged: (_) {},
            showModeSelector: false,
          ),

          // Main Selection Area
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Selected Trip Summary Card
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(color: _navy.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44.r,
                          height: 44.r,
                          decoration: BoxDecoration(
                            color: AppTheme.primary,
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(Icons.directions_bus_rounded, color: AppTheme.gold, size: 22.sp),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isRtl ? 'رحلتك المحددة' : 'Your selected trip',
                                style: TextStyle(fontSize: 10.5.sp, color: _neutral),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                routeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: _txtPrimary,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Row(
                                children: [
                                  Icon(Icons.calendar_today_rounded, size: 12.sp, color: _neutral),
                                  SizedBox(width: 4.w),
                                  Flexible(
                                    child: Text(
                                      '$formattedTripDate - $formattedDepartureTime',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11.sp, color: _neutral, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),

                  // Boarding & Drop-off Pickers
                  Row(
                    children: [
                      Expanded(
                        child: _buildStopPickerBox(
                          label: isRtl ? 'نقطة الصعود' : 'Boarding Point',
                          value: _selectedStartStop?['name'],
                          time: (startStopTime != null && startStopTime.toString().isNotEmpty)
                              ? Tools.formatEstimatedTime(startStopTime)
                              : null,
                          hint: isRtl ? 'اختر محطة' : 'Select stop',
                          pinColor: const Color(0xFF16A34A),
                          fieldColor: const Color(0xFFECFDF5),
                          fieldBorder: const Color(0xFFBBF7D0),
                          onTap: _openBoardingStopSelector,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: _buildStopPickerBox(
                          label: isRtl ? 'نقطة النزول' : 'Drop-off Point',
                          value: _selectedEndStop?['name'],
                          time: (endStopTime != null && endStopTime.toString().isNotEmpty)
                              ? Tools.formatEstimatedTime(endStopTime)
                              : null,
                          hint: isRtl ? 'اختر محطة' : 'Select stop',
                          pinColor: Colors.redAccent,
                          fieldColor: const Color(0xFFEFF6FF),
                          fieldBorder: const Color(0xFFDBEAFE),
                          onTap: () {
                            if (_selectedStartStop == null) {
                              InAppBanner.show(title: 'يرجى اختيار محطة الركوب (من) أولاً', type: InAppBannerType.warning);
                              return;
                            }
                            _openDestinationStopSelector();
                          },
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),

                  if (widget.returnOccurrence != null &&
                      _selectedStartStop != null &&
                      _selectedEndStop != null) ...[
                    _buildReturnStopsPreviewCard(),
                    SizedBox(height: 12.h),
                  ],

                  // Trip Stops Timeline
                  Container(
                    padding: EdgeInsets.all(14.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.map_outlined, color: _navy, size: 18.sp),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                isRtl ? 'محطات الرحلة' : 'Trip Stops',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
                              ),
                            ),
                            GestureDetector(
                              onTap: _applyUseMyLocation,
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.my_location_rounded, color: _navy, size: 12.sp),
                                    SizedBox(width: 4.w),
                                    Text(
                                      isRtl ? 'الأقرب لموقعي' : 'Nearest to me',
                                      style: TextStyle(fontSize: 10.sp, color: _navy, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          _selectedStartStop == null
                              ? (isRtl ? 'اضغط على محطة الركوب' : 'Tap your boarding stop')
                              : _selectedEndStop == null
                                  ? (isRtl ? 'اضغط على محطة النزول' : 'Tap your drop-off stop')
                                  : (isRtl ? 'اضغط على أي محطة لتغيير اختيارك' : 'Tap any stop to change your choice'),
                          style: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 8.h),
                        ..._allStops.asMap().entries.map((entry) {
                          final index = entry.key;
                          final stop = entry.value;
                          final isBoarding = _selectedStartStop != null && _selectedStartStop!['id'] == stop['id'];
                          final isDropoff = _selectedEndStop != null && _selectedEndStop!['id'] == stop['id'];
                          final estTime = stop['estimated_time'];
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _onTimelineStopTap(stop),
                            child: _buildTimelineStopRow(
                            name: stop['name'] ?? '',
                            time: (estTime != null && estTime.toString().isNotEmpty)
                                ? Tools.formatEstimatedTime(estTime)
                                : null,
                            isBoarding: isBoarding,
                            isDropoff: isDropoff,
                            isFirst: index == 0,
                            isLast: index == _allStops.length - 1,
                            isRtl: isRtl,
                            isPassThrough: _isBetweenSelectedStops(index),
                          ),
                          );
                        }),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),

                  // Approximate Times Note
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_rounded, color: const Color(0xFF082C69), size: 18.sp),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isRtl ? 'ملاحظة' : 'Note',
                                style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                isRtl
                                    ? 'المواعيد تقريبية وقد تتغير حسب حركة المرور. يرجى التواجد في المحطة قبل الموعد بـ 10 دقائق، وتنتظر المركبة 3 دقائق بعد الموعد كحد أقصى.'
                                    : 'Times are approximate and may change with traffic. Please be at the stop 10 minutes early; the vehicle waits up to 3 minutes after the scheduled time.',
                                style: TextStyle(fontSize: 10.5.sp, color: _neutral, height: 1.45),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Action Bar with Next Button
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h + MediaQuery.of(context).padding.bottom),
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
                  backgroundColor: _gold,
                  disabledBackgroundColor: Colors.grey.shade300,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                ),
                child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isRtl ? 'التالي' : 'Next',
                            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          SizedBox(width: 8.w),
                          Icon(
                            isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 18.sp,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStopPickerBox({
    required String label,
    required String? value,
    String? time,
    required String hint,
    required Color pinColor,
    required Color fieldColor,
    required Color fieldBorder,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.location_on_rounded, color: pinColor, size: 16.sp),
              SizedBox(width: 4.w),
              Flexible(child: Text(
                label,
                style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w800, color: _txtPrimary),
              )),
            ],
          ),
          SizedBox(height: 8.h),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: fieldColor,
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: fieldBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value ?? hint,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        fontWeight: value != null ? FontWeight.w800 : FontWeight.normal,
                        color: value != null ? _txtPrimary : _neutral,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, color: _neutral, size: 18.sp),
                ],
              ),
            ),
          ),
          if (time != null) ...[
            SizedBox(height: 6.h),
            Text(
              '${Directionality.of(context) == TextDirection.rtl ? 'الساعة' : 'At'} $time',
              style: TextStyle(fontSize: 10.5.sp, color: _neutral),
            ),
          ],
        ],
      ),
    );
  }

  /// Timeline taps: first the boarding stop, then a later stop as drop-off.
  /// Tapping an earlier stop (or after both are set) starts again from boarding.
  void _onTimelineStopTap(Map<String, dynamic> stop) {
    final isLastStop = _allStops.isNotEmpty && _allStops.last['id'] == stop['id'];
    setState(() {
      final downstream = _validDownstreamStops;
      final canBeDropoff = _selectedStartStop != null &&
          _selectedEndStop == null &&
          downstream.any((s) => s['id'] == stop['id']);
      if (canBeDropoff) {
        _selectedEndStop = stop;
      } else if (!isLastStop) {
        _selectedStartStop = stop;
        _selectedEndStop = null;
      }
    });
    _validateRoundTripStops();
  }

  Widget _buildTimelineStopRow({
    required String name,
    required String? time,
    required bool isBoarding,
    required bool isDropoff,
    required bool isFirst,
    required bool isLast,
    required bool isRtl,
    bool isPassThrough = false,
  }) {
    const boardingGreen = Color(0xFFF5A114); // boarding marker: gold
    const dropoffBlue = Color(0xFF082C69);
    final highlighted = isBoarding || isDropoff;

    return Container(
      margin: EdgeInsets.symmetric(vertical: 2.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w),
      decoration: BoxDecoration(
        color: isBoarding
            ? const Color(0xFFFFF6E5)
            : isDropoff
                ? const Color(0xFFEEF2FA)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // Stop Type Icon
            SizedBox(
              width: 22.w,
              child: isBoarding
                  ? Icon(Icons.directions_bus_rounded, color: _navy, size: 18.sp)
                  : isDropoff
                      ? Icon(Icons.location_on_rounded, color: _navy, size: 18.sp)
                      : null,
            ),
            SizedBox(width: 6.w),
            // Timeline Line & Dot
            SizedBox(
              width: 16.w,
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: isFirst ? Colors.transparent : const Color(0xFFCBD5E1),
                    ),
                  ),
                  Container(
                    width: 14.r,
                    height: 14.r,
                    decoration: BoxDecoration(
                      color: isDropoff ? dropoffBlue : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isBoarding
                            ? boardingGreen
                            : isDropoff
                                ? dropoffBlue.withOpacity(0.35)
                                : const Color(0xFF94A3B8),
                        width: isBoarding ? 3.5 : 2,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: isLast ? Colors.transparent : const Color(0xFFCBD5E1),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10.w),
            // Stop Name & Caption
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 10.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
                        color: highlighted ? _navy : _txtPrimary,
                      ),
                    ),
                    if (highlighted)
                      Text(
                        isBoarding
                            ? (isRtl ? 'محطة الصعود الخاصة بك' : 'Your boarding stop')
                            : (isRtl ? 'محطة النزول الخاصة بك' : 'Your drop-off stop'),
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          color: _navy,
                        ),
                      )
                    else if (isPassThrough)
                      Text(
                        isRtl ? 'محطة مرور' : 'Pass-through stop',
                        style: TextStyle(fontSize: 10.5.sp, color: _neutral),
                      ),
                  ],
                ),
              ),
            ),
            // Estimated Stop Time
            if (time != null)
              Text(
                time,
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  color: highlighted ? _navy : _neutral,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Stops between the chosen boarding and drop-off stops
  bool _isBetweenSelectedStops(int index) {
    if (_selectedStartStop == null || _selectedEndStop == null) return false;
    final startIdx = _allStops.indexWhere((s) => s['id'] == _selectedStartStop!['id']);
    final endIdx = _allStops.indexWhere((s) => s['id'] == _selectedEndStop!['id']);
    return startIdx >= 0 && endIdx > startIdx && index > startIdx && index < endIdx;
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
          if (_compatibleReturns.isNotEmpty) ...[
            SizedBox(height: 12.h),
            Text(
              _returnAutoChanged
                  ? 'ميعاد العودة اللي اخترته مش بيخدم المحطات دي، فاخترنا أقرب ميعاد متاح. تقدر تغيّره:'
                  : 'موعد العودة',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: _returnAutoChanged ? const Color(0xFFB45309) : const Color(0xFF14532D),
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: _compatibleReturns.map((o) {
                final selected = o.plannedTripId == _effectiveReturn?.plannedTripId;
                return ChoiceChip(
                  label: Text(o.formattedDepartureTime),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: AppTheme.primary,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: selected ? AppTheme.primary : const Color(0xFFBBF7D0)),
                  labelStyle: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : _txtPrimary,
                  ),
                  onSelected: (_) => setState(() {
                    _returnOverride = o.plannedTripId == widget.returnOccurrence?.plannedTripId ? null : o;
                    _returnAutoChanged = false;
                  }),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
