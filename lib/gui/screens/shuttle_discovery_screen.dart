import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/shuttle_date_time_selection_screen.dart';
import 'package:beepgo_customer/gui/widgets/discovery_route_preview_card.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/service_locator.dart';

const _navy = AppTheme.primary;          // #082C69
const _gold = AppTheme.colorSecondary;   // #F5A114
const _bg = AppTheme.backgroundColor;   // #F7F8FC
const _txtPrimary = AppTheme.darkGrey;  // #081A38
const _neutral = AppTheme.normalGrey;    // #64748B

class ShuttleDiscoveryScreen extends StatefulWidget {
  final String? areaFilter;
  final String? areaTitle;

  const ShuttleDiscoveryScreen({
    Key? key,
    this.areaFilter,
    this.areaTitle,
  }) : super(key: key);

  @override
  State<ShuttleDiscoveryScreen> createState() => _ShuttleDiscoveryScreenState();
}

class _ShuttleDiscoveryScreenState extends State<ShuttleDiscoveryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final AllApis _api = AllApis();
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  Timer? _debounce;
  bool _isLoading = true;
  String _errorMessage = '';
  List<Map<String, dynamic>> _tripsList = [];
  Set<int> _roundTripEligibleRouteIds = <int>{};
  LatLng? _userLocation;
  String? _activeAreaFilter;
  String? _activeAreaTitle;

  @override
  void initState() {
    super.initState();
    _activeAreaFilter = widget.areaFilter;
    _activeAreaTitle = widget.areaTitle;
    _initUserLocation();
    _fetchDiscoveryTrips();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _initUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 4),
          );
          if (mounted) {
            setState(() {
              _userLocation = LatLng(position.latitude, position.longitude);
            });
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchDiscoveryTrips([String? query]) async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final token = thisAppModel.apiToken;
      final params = <String, String>{
        'discover': '1',
      };
      if (_activeAreaFilter != null && _activeAreaFilter!.trim().isNotEmpty) {
        params['area'] = _activeAreaFilter!.trim();
      }
      if (query != null && query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }
      if (_userLocation != null) {
        params['place_lat'] = _userLocation!.latitude.toString();
        params['place_lng'] = _userLocation!.longitude.toString();
      }

      final res = await _api.getTripSearchResultsV2(
        token,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        extraParams: params,
      );
      if (!mounted) return;

      if (res.trips != null) {
        final rawTrips = List<Map<String, dynamic>>.from(res.trips!);
        final Map<int, Map<String, dynamic>> groupedByRoute = {};

        for (var trip in rawTrips) {
          final rId = int.tryParse(trip['route_id']?.toString() ?? '');
          if (rId == null) {
            // If route_id is missing, fallback to unique negative ID or trip_id to prevent data loss
            final fallbackKey = -(trip['trip_id'] != null ? int.parse(trip['trip_id'].toString()) : groupedByRoute.length + 1);
            groupedByRoute[fallbackKey] = Map<String, dynamic>.from(trip);
            continue;
          }

          if (!groupedByRoute.containsKey(rId)) {
            final routeEntry = Map<String, dynamic>.from(trip);
            routeEntry['occurrences'] = <Map<String, dynamic>>[];
            groupedByRoute[rId] = routeEntry;
          } else if (trip['is_round_trip'] == true ||
              trip['trip_type']?.toString() == 'round_trip') {
            groupedByRoute[rId]!['is_round_trip'] = true;
          }

          final existingOccurrences = groupedByRoute[rId]!['occurrences'] as List<Map<String, dynamic>>;
          final newOccurrences = List<Map<String, dynamic>>.from(trip['occurrences'] ?? []);

          for (var occ in newOccurrences) {
            final ptId = int.tryParse(occ['planned_trip_id']?.toString() ?? occ['id']?.toString() ?? '');
            final bool alreadyExists = existingOccurrences.any((e) {
              final ePtId = int.tryParse(e['planned_trip_id']?.toString() ?? e['id']?.toString() ?? '');
              return ePtId != null && ptId != null && ePtId == ptId;
            });
            if (!alreadyExists) {
              existingOccurrences.add({...occ, 'trip_id': occ['trip_id'] ?? trip['trip_id']});
            }
          }

          // Sort merged occurrences chronologically by planned_date, start_time
          existingOccurrences.sort((a, b) {
            final dComp = (a['planned_date'] ?? '').toString().compareTo((b['planned_date'] ?? '').toString());
            if (dComp != 0) return dComp;
            final tA = (a['start_time'] ?? a['first_stop_time'] ?? '').toString();
            final tB = (b['start_time'] ?? b['first_stop_time'] ?? '').toString();
            return tA.compareTo(tB);
          });
        }

        setState(() {
          _tripsList = groupedByRoute.values.toList();
          _isLoading = false;
        });
        _probeRoundTripRoutes(groupedByRoute.keys.where((k) => k > 0).toList());
      } else {
        setState(() {
          _tripsList = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _probeRoundTripRoutes(List<int> routeIds) async {
    final token = thisAppModel.apiToken;
    if (token == null || token.isEmpty || routeIds.isEmpty) return;
    final api = RoundTripApi(token);
    final eligibleRoutes = <int>{..._roundTripEligibleRouteIds};
    await Future.wait(
      routeIds.map((rId) async {
        try {
          final parents = await api.eligibleShuttleParents(rId);
          if (parents.isNotEmpty) {
            eligibleRoutes.add(rId);
          }
        } catch (_) {}
      }),
    );
    if (!mounted) return;
    setState(() {
      _roundTripEligibleRouteIds = eligibleRoutes;
    });
  }

  void _onSearchChanged(String val) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _fetchDiscoveryTrips(val);
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _fetchDiscoveryTrips();
  }

  @override
  Widget build(BuildContext context) {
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
          translation(context)?.shuttleTrips ?? 'رحلات شاتل',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Hero Header + Search Bar
            Container(
              decoration: const BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 24.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    translation(context)?.searchAreaOrStop ?? 'اختر رحلتك أو ابحث عن منطقة قريبة منك',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  // Search Bar Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      style: TextStyle(fontSize: 15.sp, color: _txtPrimary),
                      decoration: InputDecoration(
                        hintText: translation(context)?.searchAreaPlaceholder ?? 'ابحث عن منطقة أو محطة...',
                        hintStyle: TextStyle(color: _neutral.withOpacity(0.7), fontSize: 14.sp),
                        prefixIcon: const Icon(Icons.search_rounded, color: _navy),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, color: _neutral),
                                onPressed: _clearSearch,
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_activeAreaFilter != null && _activeAreaFilter!.isNotEmpty)
              Container(
                margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: _navy.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: _gold.withOpacity(0.8), width: 1.2),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: _gold, size: 18.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        Directionality.of(context) == TextDirection.rtl
                            ? 'رحلات داخل نطاق ${_activeAreaTitle ?? _activeAreaFilter}'
                            : 'Trips in ${_activeAreaTitle ?? _activeAreaFilter} area',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _activeAreaFilter = null;
                          _activeAreaTitle = null;
                        });
                        _fetchDiscoveryTrips(_searchController.text);
                      },
                      child: Container(
                        padding: EdgeInsets.all(4.r),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            )
                          ],
                        ),
                        child: Icon(Icons.close_rounded, size: 14.sp, color: _navy),
                      ),
                    ),
                  ],
                ),
              ),

            SizedBox(height: 14.h),

            // Content List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _navy))
                  : _errorMessage.isNotEmpty
                      ? _buildErrorView()
                      : _tripsList.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              color: _navy,
                              onRefresh: () => _fetchDiscoveryTrips(_searchController.text),
                              child: ListView.builder(
                                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                                itemCount: _tripsList.length,
                                itemBuilder: (context, index) {
                                  final tripData = _tripsList[index];
                                  return _buildTripCard(tripData);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.directions_bus_rounded, size: 72.r, color: _neutral.withOpacity(0.4)),
            SizedBox(height: 16.h),
            Text(
              _searchController.text.isNotEmpty
                  ? (translation(context)?.noNearbyTrips ?? 'لا توجد رحلات تمر بالقرب من هذا المكان')
                  : (translation(context)?.noAvailableTrips ?? 'لا توجد رحلات متاحة حالياً'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: _txtPrimary),
            ),
            SizedBox(height: 20.h),
            if (_searchController.text.isNotEmpty)
              ElevatedButton.icon(
                onPressed: _clearSearch,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(translation(context)?.browseAllTrips ?? 'عرض كل الرحلات المتاحة'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _navy,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline_rounded, size: 48.r, color: Colors.redAccent),
          SizedBox(height: 12.h),
          Text(_errorMessage, style: TextStyle(color: Colors.redAccent, fontSize: 14.sp)),
          SizedBox(height: 16.h),
          ElevatedButton(
            onPressed: () => _fetchDiscoveryTrips(_searchController.text),
            style: ElevatedButton.styleFrom(backgroundColor: _navy),
            child: Text(translation(context)?.retry ?? 'إعادة المحاولة', style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  List<String> _getPreviewDates(List<Map<String, dynamic>> occurrences) {
    if (occurrences.isEmpty) return [];

    final now = DateTime.now();
    final todayStr = intl.DateFormat('yyyy-MM-dd').format(now);
    final currentTimeStr = intl.DateFormat('HH:mm:ss').format(now);

    final validDates = <String>{};
    for (var occ in occurrences) {
      final rawDate = (occ['planned_date'] ?? '').toString().trim();
      if (rawDate.isEmpty) continue;
      final dateStr = rawDate.split(' ').first;

      // Skip past calendar days
      if (dateStr.compareTo(todayStr) < 0) continue;

      // On today, check if at least one occurrence hasn't passed
      if (dateStr == todayStr) {
        final t = (occ['start_time'] ?? occ['first_stop_time'] ?? '').toString().trim();
        if (t.isNotEmpty) {
          final comparableTime = t.length == 5 ? '$t:00' : t;
          final comparableCurrent = currentTimeStr.length == 5 ? '$currentTimeStr:00' : currentTimeStr;
          if (comparableTime.compareTo(comparableCurrent) <= 0) {
            continue;
          }
        }
      }
      validDates.add(dateStr);
    }

    final sortedDates = validDates.toList()..sort();
    return sortedDates.take(4).toList();
  }

  Widget _buildTripCard(Map<String, dynamic> tripData) {
    final routeName = tripData['route_name'] ?? tripData['trip_title'] ?? '';
    final occurrences = List<Map<String, dynamic>>.from(tripData['occurrences'] ?? []);
    final stops = List<Map<String, dynamic>>.from(tripData['stops'] ?? []);
    final matchedStop = tripData['matched_stop'];
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    String firstStopName = stops.isNotEmpty ? stops.first['name'] ?? '' : '';
    String lastStopName = stops.isNotEmpty ? stops.last['name'] ?? '' : '';
    String? subtitle = (firstStopName.isNotEmpty && lastStopName.isNotEmpty)
        ? (isRtl ? '$firstStopName ← $lastStopName' : '$firstStopName → $lastStopName')
        : null;

    final previewDates = _getPreviewDates(occurrences);

    Widget? proximityBadge;
    if (matchedStop != null && matchedStop['stop_name'] != null) {
      proximityBadge = Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.near_me_rounded, size: 13.sp, color: const Color(0xFFD97706)),
            SizedBox(width: 6.w),
            Flexible(
              child: Text(
                matchedStop['distance_meters'] != null
                    ? (isRtl
                        ? 'أقرب محطة: ${matchedStop['stop_name']} — ${matchedStop['distance_meters']} م'
                        : 'Nearest stop: ${matchedStop['stop_name']} — ${matchedStop['distance_meters']} m')
                    : (isRtl
                        ? 'رحلات تمر بالمحطة: ${matchedStop['stop_name']}'
                        : 'Passes by: ${matchedStop['stop_name']}'),
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFB45309),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    final rId = int.tryParse(tripData['route_id']?.toString() ?? '');
    final supportsRoundTrip = tripData['is_round_trip'] == true ||
        tripData['trip_type']?.toString() == 'round_trip' ||
        (rId != null && _roundTripEligibleRouteIds.contains(rId)) ||
        occurrences.any(
          (o) =>
              o['is_round_trip'] == true ||
              o['trip_type']?.toString() == 'round_trip',
        );

    return DiscoveryRoutePreviewCard(
      routeTitle: routeName,
      routeSubtitle: subtitle,
      previewDates: previewDates,
      badge: proximityBadge,
      supportsRoundTrip: supportsRoundTrip,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ShuttleDateTimeSelectionScreen(
              tripData: supportsRoundTrip
                  ? {...tripData, 'is_round_trip': true}
                  : tripData,
              userLocation: _userLocation,
            ),
          ),
        );
      },
      onDateTap: (date) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ShuttleDateTimeSelectionScreen(
              tripData: supportsRoundTrip
                  ? {...tripData, 'is_round_trip': true}
                  : tripData,
              userLocation: _userLocation,
              initialDate: date,
            ),
          ),
        );
      },
    );
  }
}
