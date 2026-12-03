import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/languages/language_constants.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/model/private_car_type.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'private_car_placeholder_screens.dart';

class CarContractRequestScreen extends StatefulWidget {
  final int? initialCarTypeId;

  const CarContractRequestScreen({
    Key? key,
    this.initialCarTypeId,
  }) : super(key: key);

  @override
  State<CarContractRequestScreen> createState() => _CarContractRequestScreenState();
}

class _CarContractRequestScreenState extends State<CarContractRequestScreen> {
  int? selectedCarTypeId;

  final TextEditingController durationController = TextEditingController();
  final TextEditingController companyNameController = TextEditingController();
  final TextEditingController contactPersonController = TextEditingController();
  final TextEditingController contactPhoneController = TextEditingController();
  final TextEditingController carsCountController = TextEditingController(text: "1");
  final TextEditingController serviceAreaController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  DateTime? contractStartDate;
  bool isLoading = false;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    selectedCarTypeId = widget.initialCarTypeId;
  }

  @override
  void dispose() {
    durationController.dispose();
    companyNameController.dispose();
    contactPersonController.dispose();
    contactPhoneController.dispose();
    carsCountController.dispose();
    serviceAreaController.dispose();
    notesController.dispose();
    super.dispose();
  }

  Future<void> _selectStartDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: contractStartDate ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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
    if (picked != null && picked != contractStartDate) {
      setState(() {
        contractStartDate = picked;
      });
    }
  }

  Future<void> _submitForm() async {
    final l10n = translation(context);

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final carsCount = int.tryParse(carsCountController.text.trim()) ?? 0;
    if (carsCount < 1) {
      Fluttertoast.showToast(msg: l10n?.fillRequiredFields ?? "Please enter all required fields");
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);

      final payload = {
        "private_car_type_id": selectedCarTypeId,
        "contract_duration": durationController.text.trim(),
        "company_name": companyNameController.text.trim(),
        "contact_person_name": contactPersonController.text.trim(),
        "contact_phone": contactPhoneController.text.trim(),
        "cars_count": carsCount,
        "service_area": serviceAreaController.text.trim().isEmpty ? null : serviceAreaController.text.trim(),
        "contract_start_date": contractStartDate != null ? DateFormat('yyyy-MM-dd').format(contractStartDate!) : null,
        "contract_notes": notesController.text.trim().isEmpty ? null : notesController.text.trim(),
      };

      final success = await vm.submitPrivateCarContract(payload);

      if (success) {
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
      debugPrint("Contract request submission error: $e");
      String errorMsg = l10n?.errorOccurred ?? "Something went wrong, please try again";
      if (e.toString().contains("unauthenticated")) {
        errorMsg = Directionality.of(context) == TextDirection.rtl 
            ? "جلسة العمل انتهت، يرجى إعادة تسجيل الدخول" 
            : "Session expired. Please log in again.";
      } else if (e.toString().isNotEmpty) {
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

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: l10n?.carContractRequest ?? "Car Contract Request",
        showBackButton: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            // 1. Car Type Dropdown (Optional but helpful)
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
                          });
                        },
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 2. Contract Duration
            Text(
              l10n?.contractDuration ?? "Contract Duration",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: durationController,
              enabled: !isLoading,
              style: TextStyle(fontSize: 13.sp),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n?.fillRequiredFields ?? "Please enter all required fields";
                }
                return null;
              },
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
                hintText: isRtl ? "مثال: سنة واحدة، ٦ أشهر" : "e.g. 1 year, 6 months",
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
            SizedBox(height: 16.h),

            // 3. Company Name
            Text(
              l10n?.companyName ?? "Company Name",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: companyNameController,
              enabled: !isLoading,
              style: TextStyle(fontSize: 13.sp),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n?.fillRequiredFields ?? "Please enter all required fields";
                }
                return null;
              },
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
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
            SizedBox(height: 16.h),

            // 4. Contact Person Name
            Text(
              l10n?.contactPersonName ?? "Contact Person Name",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: contactPersonController,
              enabled: !isLoading,
              style: TextStyle(fontSize: 13.sp),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n?.fillRequiredFields ?? "Please enter all required fields";
                }
                return null;
              },
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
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
            SizedBox(height: 16.h),

            // 5. Contact Phone
            Text(
              l10n?.contactPhone ?? "Contact Phone",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: contactPhoneController,
              enabled: !isLoading,
              keyboardType: TextInputType.phone,
              style: TextStyle(fontSize: 13.sp),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n?.fillRequiredFields ?? "Please enter all required fields";
                }
                return null;
              },
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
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
            SizedBox(height: 16.h),

            // 6. Cars Count
            Text(
              l10n?.carsCount ?? "Cars Count",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: carsCountController,
              enabled: !isLoading,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(fontSize: 13.sp),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n?.fillRequiredFields ?? "Please enter all required fields";
                }
                final num = int.tryParse(val);
                if (num == null || num < 1) {
                  return isRtl ? "يجب أن يكون العدد ١ على الأقل" : "Count must be at least 1";
                }
                return null;
              },
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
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
            SizedBox(height: 16.h),

            // 7. Service Area
            Text(
              l10n?.serviceArea ?? "Service Area",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            TextFormField(
              controller: serviceAreaController,
              enabled: !isLoading,
              style: TextStyle(fontSize: 13.sp),
              decoration: InputDecoration(
                fillColor: Colors.white,
                filled: true,
                hintText: isRtl ? "مثال: القاهرة الكبرى" : "e.g. Greater Cairo",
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
            SizedBox(height: 16.h),

            // 8. Contract Start Date
            Text(
              l10n?.contractStartDate ?? "Contract Start Date",
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
            SizedBox(height: 6.h),
            InkWell(
              onTap: isLoading ? null : () => _selectStartDate(context),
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
                      contractStartDate != null
                          ? DateFormat('yyyy-MM-DD').format(contractStartDate!)
                          : (isRtl ? "اختر تاريخ البدء" : "Select Start Date"),
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: contractStartDate != null ? AppTheme.darkGrey : AppTheme.normalGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            // 9. Contract Notes
            Text(
              l10n?.contractNotes ?? "Contract Notes",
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
                hintText: isRtl ? "أضف أي تفاصيل أو ملاحظات إضافية..." : "Add any details or extra notes...",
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
