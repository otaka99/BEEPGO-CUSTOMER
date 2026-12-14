import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/private_car_type.dart';
import 'package:beepgo_customer/model/private_car.dart';
import 'package:beepgo_customer/widgets.dart';
import 'package:beepgo_customer/gui/screens/sign_in_screen.dart';
import 'package:beepgo_customer/gui/screens/private_car_placeholder_screens.dart';
import 'package:beepgo_customer/gui/screens/private_trip_request_screen.dart';
import 'package:beepgo_customer/gui/screens/car_contract_request_screen.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/model/loading_state.dart';

class CarBookingEntryScreen extends StatefulWidget {
  const CarBookingEntryScreen({Key? key}) : super(key: key);

  @override
  State<CarBookingEntryScreen> createState() => _CarBookingEntryScreenState();
}

class _CarBookingEntryScreenState extends State<CarBookingEntryScreen> {
  int? _selectedTypeId;
  PrivateCar? _selectedCar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  void _loadData() {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    if (vm.isLoggedIn == true) {
      vm.fetchPrivateCarTypes().then((_) {
        if (vm.privateCarTypes.isNotEmpty) {
          final firstType = vm.privateCarTypes.first;
          setState(() {
            _selectedTypeId = firstType.id;
          });
          vm.fetchPrivateCarsByType(firstType.id);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        if (vm.isLoggedIn != true) {
          return Scaffold(
            backgroundColor: AppTheme.backgroundColor,
            appBar: BeepGoAppHeader(
              title: translation(context)?.carBooking ?? 'Car Booking',
              showBackButton: false,
            ),
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24.w),
                child: Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 64.sp,
                        color: AppTheme.gold,
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        translation(context)?.warning ?? "Warning",
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        translation(context)?.youNeedToLoginToContinue ??
                            "You need to login to continue.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: AppTheme.normalGrey,
                        ),
                      ),
                      SizedBox(height: 24.h),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => SignInScreen(widget),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          minimumSize: Size(double.infinity, 50.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15.r),
                          ),
                        ),
                        child: Text(
                          translation(context)?.login ?? "Login",
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final showTypesLoading = vm.privateCarTypesLoadingState.inLoading();
        final showTypesError = vm.privateCarTypesLoadingState.loadError == 1;

        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: BeepGoAppHeader(
            title: translation(context)?.carBooking ?? 'Car Booking',
            showBackButton: false,
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              _loadData();
            },
            color: AppTheme.primary,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Selected Car Preview Card
                  if (_selectedCar != null) ...[
                    _buildSelectedCarPreviewCard(_selectedCar!),
                    SizedBox(height: 16.h),
                  ],

                  // 2. Action Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionCard(
                          icon: Icons.local_taxi_rounded,
                          title: translation(context)?.privateTrip ?? 'Private Trip',
                          subtitle: isRtl ? "احجز رحلتك الخاصة" : "Book your private trip",
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => PrivateTripRequestScreen(
                                  initialCarTypeId: _selectedTypeId,
                                  initialCarId: _selectedCar?.id,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: _buildActionCard(
                          icon: Icons.assignment_rounded,
                          title: translation(context)?.carContract ?? 'Car Contract',
                          subtitle: isRtl ? "تعاقد لسيارة خاصة" : "Contract a private car",
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => CarContractRequestScreen(
                                  initialCarTypeId: _selectedTypeId,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),

                  // 3. My Car Requests Shortcut
                  _buildShortcutCard(
                    icon: Icons.history_rounded,
                    title: translation(context)?.carRequests ?? 'Car Requests',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MyCarRequestsPlaceholderScreen(),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: 24.h),

                  // 4. Car Types Section
                  Text(
                    translation(context)?.carTypes ?? 'Car Types',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                  SizedBox(height: 10.h),

                  if (showTypesLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (showTypesError)
                    _buildErrorWidget(vm.privateCarTypesLoadingState.error ?? '', _loadData)
                  else if (vm.privateCarTypes.isEmpty)
                    Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.h),
                        child: Text(
                          translation(context)?.noCarsAvailable ?? "No cars available",
                          style: TextStyle(color: AppTheme.normalGrey, fontSize: 14.sp),
                        ),
                      ),
                    )
                  else
                    _buildCarTypesList(vm),

                  SizedBox(height: 24.h),

                  // 5. Cars List Section
                  Text(
                    translation(context)?.chooseCar ?? 'Choose Car',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                  SizedBox(height: 10.h),

                  _buildCarsSection(vm),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: AppTheme.lightGrey, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(10.r),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, size: 24.sp, color: AppTheme.gold),
            ),
            SizedBox(height: 16.h),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.sp,
                color: AppTheme.normalGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutCard({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: AppTheme.lightGrey, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.r),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Icon(icon, size: 20.sp, color: AppTheme.primary),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
            ),
            Icon(
              isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              color: AppTheme.normalGrey,
              size: 22.sp,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCarTypesList(ThisApplicationViewModel vm) {
    return SizedBox(
      height: 48.h,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: vm.privateCarTypes.length,
        itemBuilder: (context, index) {
          final type = vm.privateCarTypes[index];
          final isSelected = _selectedTypeId == type.id;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedTypeId = type.id;
                _selectedCar = null; // Clear selected preview on type change
              });
              vm.fetchPrivateCarsByType(type.id);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: EdgeInsets.only(right: 8.w, left: index == 0 ? 0 : 4.w),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.primary : Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
                border: Border.all(
                  color: isSelected ? AppTheme.primary : AppTheme.lightGrey,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.directions_car_rounded,
                    color: isSelected ? AppTheme.gold : AppTheme.primary,
                    size: 18.sp,
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    type.getLocalizedName(context),
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.sp,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCarsSection(ThisApplicationViewModel vm) {
    final showCarsLoading = vm.privateCarsLoadingState.inLoading();
    final showCarsError = vm.privateCarsLoadingState.loadError == 1;

    if (showCarsLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (showCarsError) {
      return _buildErrorWidget(
        vm.privateCarsLoadingState.error ?? '',
        () {
          if (_selectedTypeId != null) {
            vm.fetchPrivateCarsByType(_selectedTypeId!);
          }
        },
      );
    }

    if (vm.privateCars.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32.h),
          child: Column(
            children: [
              Icon(Icons.directions_car_outlined, size: 48.sp, color: AppTheme.normalGrey.withOpacity(0.4)),
              SizedBox(height: 12.h),
              Text(
                translation(context)?.noCarsAvailable ?? "No cars available",
                style: TextStyle(color: AppTheme.normalGrey, fontSize: 14.sp),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: vm.privateCars.length,
      itemBuilder: (context, index) {
        final car = vm.privateCars[index];
        final isSelected = _selectedCar?.id == car.id;

        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedCar = car;
            });
          },
          child: Container(
            margin: EdgeInsets.only(bottom: 12.h),
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: isSelected ? AppTheme.gold : AppTheme.lightGrey,
                width: isSelected ? 1.5 : 0.5,
              ),
            ),
            child: Row(
              children: [
                // Car thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: SizedBox(
                    width: 90.w,
                    height: 60.h,
                    child: _buildCarThumbnail(car),
                  ),
                ),
                SizedBox(width: 16.w),
                // Car Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        car.getLocalizedName(context),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                      if (car.getSubtitle(context).isNotEmpty)
                        Text(
                          car.getSubtitle(context),
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppTheme.normalGrey,
                          ),
                        ),
                      if (car.capacity != null) ...[
                        SizedBox(height: 2.h),
                        Row(
                          children: [
                            Icon(Icons.people_outline_rounded, size: 12.sp, color: AppTheme.normalGrey),
                            SizedBox(width: 4.w),
                            Text(
                              "${Tools.formatNumber(car.capacity, context)} ${Directionality.of(context) == TextDirection.rtl ? 'مقاعد' : 'seats'}",
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: AppTheme.normalGrey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Selection indicator
                Icon(
                  isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: isSelected ? AppTheme.gold : AppTheme.lightGrey,
                  size: 20.sp,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelectedCarPreviewCard(PrivateCar car) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppTheme.darkPrimary, // Dark primary background #061B40
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkPrimary.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Rotating & floating image preview
              Expanded(
                flex: 4,
                child: Center(
                  child: AnimatedCarPreviewImage(imageUrl: car.resolvedImageUrl),
                ),
              ),
              SizedBox(width: 16.w),
              // Car details
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      car.getLocalizedName(context),
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    if (car.getSubtitle(context).isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Text(
                          car.getSubtitle(context),
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.lightColorSecondary,
                          ),
                        ),
                      ),
                    if (car.capacity != null) ...[
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          Icon(Icons.people_outline_rounded, size: 14.sp, color: Colors.white70),
                          SizedBox(width: 6.w),
                          Text(
                            "${Tools.formatNumber(car.capacity, context)} ${Directionality.of(context) == TextDirection.rtl ? 'مقاعد' : 'seats'}",
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (car.status != null && car.status!.isNotEmpty) ...[
                      SizedBox(height: 4.h),
                      Row(
                        children: [
                          Container(
                            width: 6.w,
                            height: 6.w,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            car.status!,
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          // Close button to deselect car
          Positioned(
            top: 0,
            right: Directionality.of(context) == TextDirection.rtl ? null : 0,
            left: Directionality.of(context) == TextDirection.rtl ? 0 : null,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedCar = null;
                });
              },
              child: Container(
                padding: EdgeInsets.all(4.r),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close_rounded, size: 16.sp, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCarThumbnail(PrivateCar car) {
    final url = car.resolvedImageUrl;
    if (url.isEmpty) {
      return _buildCarThumbnailPlaceholder();
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      errorWidget: (context, url, error) {
        debugPrint('FAILED TO LOAD CAR THUMBNAIL: URL=$url, ERROR=$error');
        return Container(
          color: AppTheme.veryLightGrey,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.directions_car_rounded,
                size: 32.sp,
                color: AppTheme.normalGrey.withOpacity(0.5),
              ),
              Positioned(
                bottom: 2,
                right: 2,
                child: Icon(Icons.warning_amber_rounded, size: 14.sp, color: Colors.red),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCarThumbnailPlaceholder() {
    return Container(
      color: AppTheme.veryLightGrey,
      child: Center(
        child: Icon(
          Icons.directions_car_rounded,
          size: 32.sp,
          color: AppTheme.normalGrey.withOpacity(0.5),
        ),
      ),
    );
  }

  Widget _buildErrorWidget(String error, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 24.h),
        child: Column(
          children: [
            Icon(Icons.error_outline_rounded, size: 36.sp, color: AppTheme.error),
            SizedBox(height: 12.h),
            Text(
              translation(context)?.errorOccurred ?? "Something went wrong, please try again",
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.normalGrey, fontSize: 13.sp),
            ),
            SizedBox(height: 12.h),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
              ),
              child: Text(Directionality.of(context) == TextDirection.rtl ? "إعادة المحاولة" : "Retry"),
            ),
          ],
        ),
      ),
    );
  }
}

class AnimatedCarPreviewImage extends StatefulWidget {
  final String imageUrl;
  const AnimatedCarPreviewImage({Key? key, required this.imageUrl}) : super(key: key);

  @override
  State<AnimatedCarPreviewImage> createState() => _AnimatedCarPreviewImageState();
}

class _AnimatedCarPreviewImageState extends State<AnimatedCarPreviewImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _tiltAnimation;
  late final Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    _tiltAnimation = Tween<double>(begin: -0.04, end: 0.04).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _floatAnimation = Tween<double>(begin: -6.0, end: 6.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _floatAnimation.value),
          child: Transform.rotate(
            angle: _tiltAnimation.value,
            child: child,
          ),
        );
      },
      child: widget.imageUrl.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: widget.imageUrl,
              height: 90.h,
              fit: BoxFit.contain,
              errorWidget: (context, url, error) {
                debugPrint('FAILED TO LOAD CAR PREVIEW: URL=${widget.imageUrl}, ERROR=$error');
                return Container(
                  height: 90.h,
                  width: 140.w,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.directions_car_rounded,
                        size: 48.sp,
                        color: Colors.white30,
                      ),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Icon(Icons.warning_amber_rounded, size: 16.sp, color: Colors.red),
                      ),
                    ],
                  ),
                );
              },
            )
          : _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      height: 90.h,
      width: 140.w,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Center(
        child: Icon(
          Icons.directions_car_rounded,
          size: 48.sp,
          color: Colors.white30,
        ),
      ),
    );
  }
}
