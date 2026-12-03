import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/private_car_type.dart';
import 'package:beepgo_customer/model/private_car.dart';
import 'package:beepgo_customer/model/place.dart';
import 'package:beepgo_customer/gui/screens/set_location_on_map_screen.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'private_car_placeholder_screens.dart';

class PrivateTripRequestScreen extends StatefulWidget {
  final int? initialCarTypeId;
  final int? initialCarId;

  const PrivateTripRequestScreen({
    Key? key,
    this.initialCarTypeId,
    this.initialCarId,
  }) : super(key: key);

  @override
  State<PrivateTripRequestScreen> createState() => _PrivateTripRequestScreenState();
}

class _PrivateTripRequestScreenState extends State<PrivateTripRequestScreen> {
  int? selectedCarTypeId;
  int? selectedCarId;

  Place? pickupPlace;
  Place? dropoffPlace;
  DateTime? selectedDate;
  TimeOfDay? departureTime;
  String tripType = 'one_way'; // 'one_way' or 'round_trip'
  String roundTripSubtype = 'same_day'; // 'same_day' or 'different_days'
  DateTime? returnDate;
  TimeOfDay? returnTime;
  final TextEditingController notesController = TextEditingController();

  bool isLoading = false;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    selectedCarTypeId = widget.initialCarTypeId;
    selectedCarId = widget.initialCarId;

    // Fetch cars if we have a car type selected initially
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      if (selectedCarTypeId != null) {
        vm.fetchPrivateCarsByType(selectedCarTypeId!);
      }
    });
  }

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: AppTheme.darkGrey,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  Future<void> _selectReturnDate(BuildContext context) async {
    final minDate = selectedDate ?? DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: (returnDate != null && !returnDate!.isBefore(minDate)) ? returnDate! : minDate,
      firstDate: minDate,
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: AppTheme.darkGrey,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != returnDate) {
      setState(() {
        returnDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context, bool isDeparture) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: (isDeparture ? departureTime : returnTime) ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: AppTheme.darkGrey,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isDeparture) {
          departureTime = picked;
        } else {
          returnTime = picked;
        }
      });
    }
  }

  Future<void> _pickLocation(bool isPickup) async {
    final Place? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SetLocationOnMapScreen(
          currentPlace: isPickup ? pickupPlace : dropoffPlace,
          action: "SetAddress",
        ),
      ),
    );

    if (result != null) {
      setState(() {
        if (isPickup) {
          pickupPlace = result;
        } else {
          dropoffPlace = result;
        }
      });
    }
  }

  String _formatTimeOfDay(TimeOfDay tod) {
    final hour = tod.hour.toString().padLeft(2, '0');
    final minute = tod.minute.toString().padLeft(2, '0');
    return "$hour:$minute:00";
  }

  Future<void> _submitForm() async {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    if (pickupPlace == null || pickupPlace!.address == null || pickupPlace!.latitude == null || pickupPlace!.longitude == null) {
      Fluttertoast.showToast(msg: l10n?.chooseValidLocation ?? "Please choose a valid location");
      return;
    }
    if (dropoffPlace == null || dropoffPlace!.address == null || dropoffPlace!.latitude == null || dropoffPlace!.longitude == null) {
      Fluttertoast.showToast(msg: l10n?.chooseValidLocation ?? "Please choose a valid location");
      return;
    }
    if (selectedDate == null || departureTime == null) {
      Fluttertoast.showToast(msg: l10n?.fillRequiredFields ?? "Please enter all required fields");
      return;
    }

    if (tripType == 'round_trip') {
      if (returnTime == null) {
        Fluttertoast.showToast(msg: l10n?.fillRequiredFields ?? "Please enter all required fields");
        return;
      }
      if (roundTripSubtype == 'same_day') {
        if (departureTime != null && returnTime != null) {
          final depMins = departureTime!.hour * 60 + departureTime!.minute;
          final retMins = returnTime!.hour * 60 + returnTime!.minute;
          if (retMins <= depMins) {
            Fluttertoast.showToast(
              msg: isRtl ? "وقت العودة يجب أن يكون بعد وقت الذهاب" : "Return time must be after departure time",
            );
            return;
          }
        }
      } else if (roundTripSubtype == 'different_days') {
        if (returnDate == null) {
          Fluttertoast.showToast(
            msg: isRtl ? "يرجى تحديد تاريخ العودة" : "Please select a return date",
          );
          return;
        }
        if (selectedDate != null && returnDate != null) {
          final depDate = DateTime(selectedDate!.year, selectedDate!.month, selectedDate!.day);
          final retDate = DateTime(returnDate!.year, returnDate!.month, returnDate!.day);
          if (!retDate.isAfter(depDate)) {
            Fluttertoast.showToast(
              msg: isRtl ? "تاريخ العودة يجب أن يكون بعد تاريخ الذهاب" : "Return date must be strictly after departure date",
            );
            return;
          }
        }
      }
    }

    setState(() {
      isLoading = true;
    });

    try {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);

      String? notesText = notesController.text.trim().isEmpty ? null : notesController.text.trim();
      String? formattedReturnDate;
      if (tripType == 'round_trip' && roundTripSubtype == 'different_days' && returnDate != null) {
        formattedReturnDate = DateFormat('yyyy-MM-dd').format(returnDate!);
      }

      final payload = {
        "private_car_type_id": selectedCarTypeId,
        "private_car_id": selectedCarId,
        "pickup_address": pickupPlace!.address,
        "pickup_lat": pickupPlace!.latitude,
        "pickup_lng": pickupPlace!.longitude,
        "dropoff_address": dropoffPlace!.address,
        "dropoff_lat": dropoffPlace!.latitude,
        "dropoff_lng": dropoffPlace!.longitude,
        "trip_date": DateFormat('yyyy-MM-dd').format(selectedDate!),
        "trip_type": tripType,
        "departure_time": _formatTimeOfDay(departureTime!),
        "return_date": tripType == 'round_trip' ? formattedReturnDate : null,
        "return_time": tripType == 'round_trip' ? _formatTimeOfDay(returnTime!) : null,
        "customer_notes": notesText,
      };

      final success = await vm.submitPrivateTrip(payload);

      if (success) {
        // Show success alert and navigate back or to requests placeholder
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              title: Icon(Icons.check_circle_rounded, size: 54.sp, color: Colors.green),
              content: Text(
                l10n?.requestSuccessMsg ?? "Request sent successfully. Please wait for the admin offer.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14.sp, color: AppTheme.darkGrey),
              ),
              actions: [
                Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx); // Close dialog
                      Navigator.pop(context); // Go back to Booking Screen
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MyCarRequestsPlaceholderScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                    ),
                    child: Text(
                      l10n?.ok ?? "OK",
                      style: TextStyle(color: Colors.white, fontSize: 13.sp),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      } else {
        throw Exception("Failed to submit request");
      }
    } catch (e) {
      debugPrint("Trip request submission error: $e");
      String errorMsg = l10n?.errorOccurred ?? "Something went wrong, please try again";
      if (e.toString().contains("unauthenticated")) {
        errorMsg = Directionality.of(context) == TextDirection.rtl 
            ? "جلسة العمل انتهت، يرجى إعادة تسجيل الدخول" 
            : "Session expired. Please log in again.";
      } else if (e.toString().isNotEmpty) {
        // Strip Exception prefix if present
        errorMsg = e.toString().replaceAll("Exception: ", "");
      }
      Fluttertoast.showToast(msg: errorMsg);
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = translation(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final vm = Provider.of<ThisApplicationViewModel>(context);

    // List of cars filtered by selected type
    final filteredCars = vm.privateCars.where((c) => c.privateCarTypeId == selectedCarTypeId).toList();

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: l10n?.privateTripRequest ?? "Private Trip Request",
        showBackButton: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            // 1. Car Type Dropdown
            Text(
              l10n?.carType ?? "Car Type",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: AppTheme.veryLightGrey),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: selectedCarTypeId,
                  hint: Text(l10n?.chooseCarType ?? "Choose Car Type", style: TextStyle(fontSize: 13.sp)),
                  isExpanded: true,
                  items: vm.privateCarTypes.map((type) {
                    return DropdownMenuItem<int>(
                      value: type.id,
                      child: Text(type.getLocalizedName(context), style: TextStyle(fontSize: 13.sp)),
                    );
                  }).toList(),
                  onChanged: isLoading
                      ? null
                      : (val) {
                          setState(() {
                            selectedCarTypeId = val;
                            selectedCarId = null; // reset selected car
                          });
                          if (val != null) {
                            vm.fetchPrivateCarsByType(val);
                          }
                        },
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 2. Car Dropdown
            Text(
              l10n?.car ?? "Car",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: AppTheme.veryLightGrey),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: selectedCarId,
                  hint: Text(l10n?.chooseCar ?? "Choose Car", style: TextStyle(fontSize: 13.sp)),
                  isExpanded: true,
                  items: filteredCars.map((car) {
                    return DropdownMenuItem<int>(
                      value: car.id,
                      child: Text(
                        "${car.getLocalizedName(context)} (${car.getSubtitle(context)})",
                        style: TextStyle(fontSize: 13.sp),
                      ),
                    );
                  }).toList(),
                  onChanged: (selectedCarTypeId == null || isLoading)
                      ? null
                      : (val) {
                          setState(() {
                            selectedCarId = val;
                          });
                        },
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 3. Pickup Address
            Text(
              l10n?.pickupAddress ?? "Pickup Address",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            InkWell(
              onTap: isLoading ? null : () => _pickLocation(true),
              child: Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: AppTheme.gold, size: 20.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        pickupPlace?.address ?? l10n?.choosePickupLocation ?? "Choose Pickup Location",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: pickupPlace != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 4. Dropoff Address
            Text(
              l10n?.dropoffAddress ?? "Dropoff Address",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            InkWell(
              onTap: isLoading ? null : () => _pickLocation(false),
              child: Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Row(
                  children: [
                    Icon(Icons.flag_rounded, color: AppTheme.primary, size: 20.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        dropoffPlace?.address ?? l10n?.chooseDropoffLocation ?? "Choose Dropoff Location",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: dropoffPlace != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 5. Trip Date
            Text(
              l10n?.tripDate ?? "Trip Date",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            InkWell(
              onTap: isLoading ? null : () => _selectDate(context),
              child: Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, color: AppTheme.normalGrey, size: 18.sp),
                    SizedBox(width: 8.w),
                    Text(
                      selectedDate != null
                          ? DateFormat('yyyy-MM-DD').format(selectedDate!)
                          : (isRtl ? "اختر التاريخ" : "Select Date"),
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: selectedDate != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 6. Departure Time
            Text(
              l10n?.departureTime ?? "Departure Time",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            InkWell(
              onTap: isLoading ? null : () => _selectTime(context, true),
              child: Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Row(
                  children: [
                    Icon(Icons.access_time_rounded, color: AppTheme.normalGrey, size: 18.sp),
                    SizedBox(width: 8.w),
                    Text(
                      departureTime != null
                          ? departureTime!.format(context)
                          : (isRtl ? "اختر الوقت" : "Select Time"),
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: departureTime != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 7. Trip Type Toggle
            Text(
              l10n?.tripType ?? "Trip Type",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: Center(
                      child: Text(
                        l10n?.oneWay ?? "One Way",
                        style: TextStyle(
                          color: tripType == 'one_way' ? Colors.white : AppTheme.darkGrey,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    selected: tripType == 'one_way',
                    selectedColor: AppTheme.primary,
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      side: BorderSide(color: AppTheme.veryLightGrey),
                    ),
                    onSelected: isLoading
                        ? null
                        : (selected) {
                            if (selected) {
                              setState(() {
                                tripType = 'one_way';
                                returnTime = null;
                                returnDate = null;
                                roundTripSubtype = 'same_day';
                              });
                            }
                          },
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ChoiceChip(
                    label: Center(
                      child: Text(
                        l10n?.roundTrip ?? "Round Trip",
                        style: TextStyle(
                          color: tripType == 'round_trip' ? Colors.white : AppTheme.darkGrey,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    selected: tripType == 'round_trip',
                    selectedColor: AppTheme.primary,
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      side: BorderSide(color: AppTheme.veryLightGrey),
                    ),
                    onSelected: isLoading
                        ? null
                        : (selected) {
                            if (selected) {
                              setState(() {
                                tripType = 'round_trip';
                              });
                            }
                          },
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),

            // 8. Round Trip Subtype & Return Date / Time Options
            if (tripType == 'round_trip') ...[
              // Round Trip Subtype Segmented Control
              Container(
                padding: EdgeInsets.all(4.r),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: AppTheme.veryLightGrey),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: isLoading ? null : () {
                          setState(() {
                            roundTripSubtype = 'same_day';
                            returnDate = null;
                          });
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 8.h),
                          decoration: BoxDecoration(
                            color: roundTripSubtype == 'same_day' ? AppTheme.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isRtl ? "ذهاب وعودة في نفس اليوم" : "Same-day round trip",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: roundTripSubtype == 'same_day' ? Colors.white : AppTheme.darkGrey,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: GestureDetector(
                        onTap: isLoading ? null : () {
                          setState(() {
                            roundTripSubtype = 'different_days';
                            if (returnDate == null || returnDate!.isBefore(selectedDate ?? DateTime.now())) {
                              returnDate = selectedDate ?? DateTime.now().add(const Duration(days: 1));
                            }
                          });
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 8.h),
                          decoration: BoxDecoration(
                            color: roundTripSubtype == 'different_days' ? AppTheme.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isRtl ? "ذهاب وعودة في أيام مختلفة" : "Different days round trip",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: roundTripSubtype == 'different_days' ? Colors.white : AppTheme.darkGrey,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // Return Date Field (Shown when different_days)
              if (roundTripSubtype == 'different_days') ...[
                Text(
                  isRtl ? "تاريخ العودة" : "Return Date",
                  style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
                SizedBox(height: 6.h),
                InkWell(
                  onTap: isLoading ? null : () => _selectReturnDate(context),
                  child: Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(color: AppTheme.veryLightGrey),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.event_repeat_rounded, color: AppTheme.normalGrey, size: 18.sp),
                        SizedBox(width: 8.w),
                        Text(
                          returnDate != null
                              ? DateFormat('yyyy-MM-dd').format(returnDate!)
                              : (isRtl ? "اختر تاريخ العودة" : "Select Return Date"),
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: returnDate != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
              ],

              // Return Time Field
              Text(
                l10n?.returnTime ?? "Return Time",
                style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
              ),
              SizedBox(height: 6.h),
              InkWell(
                onTap: isLoading ? null : () => _selectTime(context, false),
                child: Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: AppTheme.veryLightGrey),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time_rounded, color: AppTheme.normalGrey, size: 18.sp),
                      SizedBox(width: 8.w),
                      Text(
                        returnTime != null
                            ? returnTime!.format(context)
                            : (isRtl ? "اختر وقت العودة" : "Select Return Time"),
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: returnTime != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16.h),
            ],

            // 9. Customer Notes
            Text(
              l10n?.notes ?? "Notes",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: notesController,
              enabled: !isLoading,
              maxLines: 3,
              style: TextStyle(fontSize: 13.sp),
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
                hintText: isRtl ? "أضف أي ملاحظات إضافية هنا..." : "Add any extra notes here...",
                hintStyle: TextStyle(fontSize: 12.sp, color: AppTheme.normalGrey),
                contentPadding: EdgeInsets.all(12.w),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  borderSide: BorderSide(color: AppTheme.veryLightGrey),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  borderSide: BorderSide(color: AppTheme.veryLightGrey),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  borderSide: BorderSide(color: AppTheme.primary),
                ),
              ),
            ),
            SizedBox(height: 24.h),

            // 10. Submit Button
            ElevatedButton(
              onPressed: isLoading ? null : _submitForm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                disabledBackgroundColor: AppTheme.normalGrey,
                minimumSize: Size(double.infinity, 48.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              child: isLoading
                  ? SizedBox(
                      width: 24.r,
                      height: 24.r,
                      child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text(
                      l10n?.submitRequest ?? "Submit Request",
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }
}
