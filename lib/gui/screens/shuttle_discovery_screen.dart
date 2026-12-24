import 'dart:async';
import 'package:beepgo_customer/utils/saved_location.dart';
import 'package:beepgo_customer/gui/widgets/trip_type_filter.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/area_suggestion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' as intl;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:beepgo_customer/connection/all_apis.dart';
import 'package:beepgo_customer/connection/round_trip_api.dart';
import 'package:beepgo_customer/connection/response/trip_search_v2_response.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/screens/shuttle_date_time_selection_screen.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:beepgo_customer/model/place.dart';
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

  /// Opened from the home search bar: focus the search field right away.
  final bool focusSearch;

  /// Opened from "your seat is waiting": go straight to this route's booking on this day.
  final int? openRouteId;
  final String? openDate;

  const ShuttleDiscoveryScreen({
    Key? key,
    this.areaFilter,
    this.areaTitle,
    this.focusSearch = false,
    this.openRouteId,
    this.openDate,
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
  // last search that already showed the questionnaire prompt (once per query)
  String? _suggestionPromptedFor;
  TripTypeFilterValue _tripType = TripTypeFilterValue.all;
  Set<int> _roundTripEligibleRouteIds = <int>{};
  // false while the per-route round-trip check is still running (labels/filter wait for it)
  bool _roundTripChecked = false;
  LatLng? _userLocation;
  String? _activeAreaFilter;
  String? _activeAreaTitle;
  String? _userAreaName;
  int _sortTab = 0; // 0: nearest, 1: all routes, 2: next departure

  @override
  void initState() {
    super.initState();
    _activeAreaFilter = widget.areaFilter;
    _activeAreaTitle = widget.areaTitle;
    // location first (saved choice, else GPS), then the routes, so "Nearest" uses it
    _initUserLocation().whenComplete(() {
      if (mounted) _fetchDiscoveryTrips();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _initUserLocation() async {
    final saved = await SavedLocation.load();
    if (saved != null) {
      if (!mounted) return;
      setState(() {
        _userLocation = LatLng(saved.latitude, saved.longitude);
        _userAreaName = saved.label;
      });
      if (saved.label == null) _resolveUserAreaName();
      return;
    }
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
            _resolveUserAreaName();
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _resolveUserAreaName() async {
    if (_userLocation == null) return;
    try {
      final placeMarks = await placemarkFromCoordinates(
          _userLocation!.latitude, _userLocation!.longitude);
      if (!mounted || placeMarks.isEmpty) return;
      final p = placeMarks.first;
      final name = [p.subLocality, p.locality, p.subAdministrativeArea]
          .firstWhere((s) => s != null && s.trim().isNotEmpty, orElse: () => null);
      if (name != null) {
        setState(() {
          _userAreaName = name;
        });
      }
    } catch (_) {}
  }

  Future<void> _changeLocation() async {
    Place? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SetLocationOnMapScreen(action: "SetAddress"),
      ),
    );
    if (result == null || result.latitude == null || result.longitude == null || !mounted) return;
    setState(() {
      _userLocation = LatLng(result.latitude!, result.longitude!);
      _userAreaName = result.address;
      _sortTab = 0;
    });
    // remembered for next time (both route lists)
    SavedLocation.save(result.latitude!, result.longitude!, result.address);
    _fetchDiscoveryTrips(_searchController.text);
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

      // The server returns 4 days per request (the given date + 3), so ask for
      // more windows (today, +4, +8, +12) to cover the next 7 days each route
      // runs, even when they span two weeks. Later windows are best effort: if
      // one fails we still show the rest.
      Future<TripSearchV2Response?> window(int offsetDays) {
        final extra = offsetDays == 0
            ? params
            : {
                ...params,
                'date': intl.DateFormat('yyyy-MM-dd')
                    .format(DateTime.now().add(Duration(days: offsetDays))),
              };
        final call = _api.getTripSearchResultsV2(
          token,
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          extraParams: extra,
        );
        if (offsetDays == 0) return call.then<TripSearchV2Response?>((r) => r);
        return call
            .then<TripSearchV2Response?>((r) => r)
            .catchError((_) => null);
      }

      final results = await Future.wait([window(0), window(4), window(8), window(12)]);
      final res = results[0]!;
      if (!mounted) return;

      if (res.trips != null) {
        final rawTrips = <Map<String, dynamic>>[
          for (final r in results)
            ...List<Map<String, dynamic>>.from(r?.trips ?? const []),
        ];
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

          // Union of the operating weekdays of every trip on this route
          final weekdays = <int>{
            ...((groupedByRoute[rId]!['operating_weekdays_set'] as Set<int>?) ?? const <int>{}),
            ...((trip['operating_weekdays'] as List?) ?? const [])
                .map((d) => int.tryParse(d.toString()))
                .whereType<int>(),
          };
          groupedByRoute[rId]!['operating_weekdays_set'] = weekdays;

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
          _roundTripChecked = false;
        });
        _probeRoundTripRoutes(groupedByRoute.keys.where((k) => k > 0).toList());
        _openRequestedRoute(groupedByRoute);
        _maybeAskForSuggestion(query);
      } else {
        setState(() {
          _tripsList = [];
          _isLoading = false;
        });
        _maybeAskForSuggestion(query);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = Tools.friendlyError(e);
      });
    }
  }

  bool _openedRequestedRoute = false;

  // "your seat is waiting": open the held departure's route on its day, once
  void _openRequestedRoute(Map<int, Map<String, dynamic>> groupedByRoute) {
    final routeId = widget.openRouteId;
    if (_openedRequestedRoute || routeId == null) return;
    _openedRequestedRoute = true;
    final tripData = groupedByRoute[routeId];
    if (tripData == null || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShuttleDateTimeSelectionScreen(
          tripData: tripData,
          userLocation: _userLocation,
          initialDate: widget.openDate,
        ),
      ),
    );
  }

  Future<void> _probeRoundTripRoutes(List<int> routeIds) async {
    final token = thisAppModel.apiToken;
    if (token == null || token.isEmpty || routeIds.isEmpty) {
      if (mounted) setState(() => _roundTripChecked = true);
      return;
    }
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
      _roundTripChecked = true;
    });
  }

  // nothing found for a typed search: offer the "suggest an area / stop" questionnaire
  void _maybeAskForSuggestion(String? query) {
    final q = query?.trim() ?? '';
    if (q.isEmpty || !mounted || _getSortedTrips().isNotEmpty) return;
    if (_suggestionPromptedFor == q || q != _searchController.text.trim()) return;
    _suggestionPromptedFor = q;
    FocusScope.of(context).unfocus();
    showAreaSuggestionPrompt(context);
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
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final areaName = _activeAreaTitle ?? _activeAreaFilter;
    final hasArea = areaName != null && areaName.isNotEmpty;
    final sortedTrips = _getSortedTrips();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Hero Header + Search Bar
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF082C69), // Navy primary
                    Color(0xFF061B40), // Dark navy
                  ],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(28.r),
                  bottomRight: Radius.circular(28.r),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                  16.w, MediaQuery.of(context).padding.top + 10.h, 16.w, 20.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Back Button & Logo
                  Row(
                    children: [
                      // back on the leading side (right in Arabic), logo at the end
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: EdgeInsets.all(7.r),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withOpacity(0.5)),
                          ),
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 17.sp,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Image.asset(
                        'assets/images/beepgo_logo.png',
                        height: 46.h,
                        fit: BoxFit.contain,
                        color: Colors.white,
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  // Row 2: Title & Subtitle
                  Text(
                    hasArea
                        ? (isRtl ? 'خطوط $areaName' : '$areaName Routes')
                        : (translation(context)?.shuttleTrips ?? 'رحلات شاتل'),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    hasArea
                        ? (isRtl
                            ? 'اعرض الخطوط المتاحة داخل $areaName وابحث عن الأقرب إليك'
                            : 'View available routes in $areaName and find the nearest to you')
                        : (translation(context)?.searchAreaOrStop ?? 'اختر رحلتك أو ابحث عن منطقة قريبة منك'),
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 12.sp,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  // Search Bar Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: TextField(
                      controller: _searchController,
                      autofocus: widget.focusSearch,
                      onChanged: _onSearchChanged,
                      style: TextStyle(fontSize: 14.sp, color: _txtPrimary),
                      decoration: InputDecoration(
                        hintText: isRtl ? 'ابحث عن خط أو منطقة' : 'Search for a route or area',
                        hintStyle: TextStyle(color: _neutral.withOpacity(0.7), fontSize: 13.sp),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, color: _neutral),
                                onPressed: _clearSearch,
                              )
                            : const Icon(Icons.search_rounded, color: _txtPrimary),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 13.h),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Current Location Row
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(5.r),
                    decoration: BoxDecoration(
                      color: _navy.withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.location_on_rounded, color: _navy, size: 15.sp),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: isRtl ? 'موقعك الحالي: ' : 'Your location: ',
                        style: TextStyle(fontSize: 12.5.sp, color: _neutral),
                        children: [
                          TextSpan(
                            text: Tools.cleanAddress(_userAreaName) ?? (isRtl ? 'غير محدد' : 'Not set'),
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w800,
                              color: _txtPrimary,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GestureDetector(
                    onTap: _changeLocation,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: _gold),
                      ),
                      child: Text(
                        isRtl ? 'تغيير' : 'Change',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Sort Tabs: Nearest / All Routes / Most Frequent
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
              child: Row(
                children: [
                  _buildSortTab(0, Icons.location_on_rounded, isRtl ? 'الأقرب إليك' : 'Nearest'),
                  SizedBox(width: 8.w),
                  _buildSortTab(1, Icons.directions_bus_rounded, isRtl ? 'كل الخطوط' : 'All Routes'),
                  SizedBox(width: 8.w),
                  _buildSortTab(2, Icons.schedule_rounded, isRtl ? 'أقرب موعد' : 'Next departure'),
                ],
              ),
            ),
            // One way / round trip filter
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 2.h),
              child: TripTypeFilter(
                value: _tripType,
                onChanged: (v) => setState(() => _tripType = v),
              ),
            ),

            // Content List
            Expanded(
              child: (_isLoading || (!_roundTripChecked && _tripType != TripTypeFilterValue.all))
                  ? const Center(child: CircularProgressIndicator(color: _navy))
                  : _errorMessage.isNotEmpty
                      ? _buildErrorView()
                      : sortedTrips.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              color: _navy,
                              onRefresh: () => _fetchDiscoveryTrips(_searchController.text),
                              child: ListView.builder(
                                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w,
                                    16.h + MediaQuery.of(context).padding.bottom),
                                itemCount: sortedTrips.length,
                                itemBuilder: (context, index) {
                                  final tripData = sortedTrips[index];
                                  return _buildTripCard(tripData,
                                      isNearest: _sortTab == 0 && index == 0 && tripData['matched_stop'] != null);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortTab(int tab, IconData icon, String label) {
    final isSelected = _sortTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _sortTab = tab;
          });
        },
        child: Container(
          height: 38.h,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: isSelected ? _navy : const Color(0xFFE2E8F0), width: isSelected ? 1.6 : 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15.sp, color: _navy),
              SizedBox(width: 4.w),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                    color: isSelected ? _navy : _txtPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildEmptyState() {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: 32.h),
      child: Center(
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
                    backgroundColor: AppTheme.gold,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: 32.h),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 48.r, color: Colors.redAccent),
            SizedBox(height: 12.h),
            Text(_errorMessage, style: TextStyle(color: Colors.redAccent, fontSize: 14.sp)),
            SizedBox(height: 16.h),
            ElevatedButton(
              onPressed: () => _fetchDiscoveryTrips(_searchController.text),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white),
              child: Text(translation(context)?.retry ?? 'إعادة المحاولة', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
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

  // Earliest departure that hasn't left yet, as a comparable "yyyy-MM-dd HH:mm" key
  String? _nextDepartureKey(List<Map<String, dynamic>> occurrences) {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final nowKey = '${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}:${two(now.minute)}';
    String? best;
    for (var occ in occurrences) {
      final day = (occ['planned_date'] ?? '').toString().trim().split(' ').first;
      final t = (occ['start_time'] ?? occ['first_stop_time'] ?? '').toString().trim();
      if (day.isEmpty || t.length < 5) continue;
      final key = '$day ${t.substring(0, 5)}';
      if (key.compareTo(nowKey) <= 0) continue;
      if (best == null || key.compareTo(best) < 0) best = key;
    }
    return best;
  }

  // Operating days derived from the weekdays of the upcoming occurrences
  /// Whether a route offers round trips (route flag, eligible-route list or any occurrence).
  bool _routeSupportsRoundTrip(Map<String, dynamic> tripData) {
    final occurrences = List<Map<String, dynamic>>.from(tripData['occurrences'] ?? []);
    final rId = int.tryParse(tripData['route_id']?.toString() ?? '');
    return tripData['is_round_trip'] == true ||
        tripData['trip_type']?.toString() == 'round_trip' ||
        (rId != null && _roundTripEligibleRouteIds.contains(rId)) ||
        occurrences.any(
          (o) =>
              o['is_round_trip'] == true ||
              o['trip_type']?.toString() == 'round_trip',
        );
  }

  List<Map<String, dynamic>> _getSortedTrips() {
    final trips = _tripsList.where((t) => _tripType.accepts(_routeSupportsRoundTrip(t))).toList();
    if (_sortTab == 0) {
      // Nearest: by matched stop distance (routes without a match go last)
      trips.sort((a, b) {
        final dA = double.tryParse(a['matched_stop']?['distance_meters']?.toString() ?? '');
        final dB = double.tryParse(b['matched_stop']?['distance_meters']?.toString() ?? '');
        if (dA == null && dB == null) return 0;
        if (dA == null) return 1;
        if (dB == null) return -1;
        return dA.compareTo(dB);
      });
    } else if (_sortTab == 2) {
      // Next departure: the route leaving soonest first, routes with nothing upcoming last
      trips.sort((a, b) {
        final kA = _nextDepartureKey(List<Map<String, dynamic>>.from(a['occurrences'] ?? []));
        final kB = _nextDepartureKey(List<Map<String, dynamic>>.from(b['occurrences'] ?? []));
        if (kA == null && kB == null) return 0;
        if (kA == null) return 1;
        if (kB == null) return -1;
        return kA.compareTo(kB);
      });
    }
    return trips;
  }

  Widget _buildTripCard(Map<String, dynamic> tripData, {bool isNearest = false}) {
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

    // Nearest pickup: matched stop when location is known, otherwise the route's first stop
    final String? nearestStop = (matchedStop != null && matchedStop['stop_name'] != null)
        ? matchedStop['stop_name'].toString()
        : null;

    final supportsRoundTrip = _routeSupportsRoundTrip(tripData);

    return DiscoveryRoutePreviewCard(
      routeTitle: routeName,
      routeSubtitle: subtitle,
      previewDates: previewDates,
      supportsRoundTrip: supportsRoundTrip,
      tripTypeKnown: supportsRoundTrip || _roundTripChecked,
      nearestStop: nearestStop,
      operatingWeekdays: tripData['operating_weekdays_set'] as Set<int>?,
      nextDeparture: _nextDepartureKey(occurrences),
      originName: firstStopName,
      destinationName: lastStopName,
      isNearest: isNearest,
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
    );
  }
}
