import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/constant.dart';
import 'package:beepgo_customer/model/device.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/tools.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({Key? key}) : super(key: key);

  @override
  DevicesScreenState createState() => DevicesScreenState();
}

class DevicesScreenState extends State<DevicesScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  final List<String> errors = [];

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
        thisAppModel.getDevicesEndpoint();
      });
    });
  }

  Widget displayAllDevices() {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: translation(context)?.linkedDevices ?? 'Connected Devices',
        showBackButton: true,
      ),
      body: SafeArea(
        child: Consumer<ThisApplicationViewModel>(
          builder: (context, thisApplicationViewModel, child) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: displayDevices(context) ?? Container(),
            );
          },
        ),
      ),
    );
  }

  Widget? displayDevices(BuildContext context) {
    if (thisAppModel.devicesLoadingState.inLoading()) {
      return loadingDevices();
    } else if (thisAppModel.devicesLoadingState.loadingFinished()) {
      if (kDebugMode) {
        print("network call finished");
      }
      if (thisAppModel.devicesLoadingState.loadError != null) {
        return failedScreen(context, thisAppModel.devicesLoadingState.failState!);
      } else {
        return Consumer<ThisApplicationViewModel>(
          builder: (context, thisApplicationViewModel, child) {
            List<Device> allDevices = thisAppModel.devices;
            if (allDevices.isEmpty) {
              return emptyScreen();
            } else {
              if (thisApplicationViewModel.deviceDeletingState.loadError == 1) {
                errors.clear();
                errors.add(thisApplicationViewModel.deviceDeletingState.error!);
              }

              // Separate current device and other devices
              String currentModel = thisAppModel.deviceData["model"] ?? "";
              Device? currentDevice;
              List<Device> otherDevices = [];

              for (var dev in allDevices) {
                if (dev.name.toLowerCase() == currentModel.toLowerCase()) {
                  currentDevice = dev;
                } else {
                  otherDevices.add(dev);
                }
              }

              // If current device wasn't matched by name exact logic, default to first or mock
              if (currentDevice == null && allDevices.isNotEmpty) {
                currentDevice = allDevices.first;
                otherDevices = allDevices.sublist(1);
              }

              return ListView(
                physics: const BouncingScrollPhysics(),
                children: [
                  SizedBox(height: 12.h),
                  // Form error indicator
                  FormError(errors: errors),
                  if (errors.isNotEmpty) SizedBox(height: 12.h),

                  // Account Security Blue Warning Banner
                  Container(
                    padding: EdgeInsets.all(16.r),
                    decoration: BoxDecoration(
                      color: AppTheme.primary,
                      borderRadius: BorderRadius.circular(16.r),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withOpacity(0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          color: AppTheme.colorSecondary,
                          size: 24.sp,
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                translation(context)?.secureYourAccount ?? "Account Security",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                translation(context)?.secureYourAccountDesc ?? "Secure your account: You can remove any device you don't recognize to protect your account from unauthorized access.",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 12.sp,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // Current Device Section
                  if (currentDevice != null) ...[
                    _buildSectionHeader(translation(context)?.currentDevice ?? "Current Device"),
                    SizedBox(height: 8.h),
                    _buildDeviceCard(currentDevice, isCurrent: true),
                    SizedBox(height: 24.h),
                  ],

                  // Other Devices Section
                  if (otherDevices.isNotEmpty) ...[
                    _buildSectionHeader(translation(context)?.otherDevices ?? "Other Devices"),
                    SizedBox(height: 8.h),
                    ...List.generate(otherDevices.length, (index) {
                      return Padding(
                        padding: EdgeInsets.only(bottom: 12.h),
                        child: _buildDeviceCard(
                          otherDevices[index],
                          isCurrent: false,
                          index: index,
                        ),
                      );
                    }),
                    SizedBox(height: 16.h),
                  ],

                  // Noticed suspicious activity contact technical support link
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.h),
                      child: Column(
                        children: [
                          Text(
                            translation(context)?.suspiciousActivity ?? "Noticed suspicious activity?",
                            style: TextStyle(
                              color: AppTheme.normalGrey,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          GestureDetector(
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(translation(context)?.contactingSupport ?? "Contacting BeepGo Support..."),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Text(
                              translation(context)?.contactSupportImmediately ?? "Contact support immediately",
                              style: TextStyle(
                                color: AppTheme.colorSecondary,
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Icon(
          title == "Current Device" ? Icons.phonelink_setup_rounded : Icons.devices_other_rounded,
          color: AppTheme.primary,
          size: 20.sp,
        ),
        SizedBox(width: 8.w),
        Text(
          title,
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 15.sp,
            fontWeight: FontWeight.w800,
            
          ),
        ),
      ],
    );
  }

  Widget _buildDeviceCard(Device device, {required bool isCurrent, int index = 0}) {
    IconData deviceIcon = Icons.smartphone_rounded;
    String nameLower = device.name.toLowerCase();

    if (nameLower.contains('macbook') || nameLower.contains('laptop') || nameLower.contains('pc') || nameLower.contains('windows') || nameLower.contains('desktop')) {
      deviceIcon = Icons.laptop_mac_rounded;
    } else if (nameLower.contains('ipad') || nameLower.contains('tab') || nameLower.contains('tablet')) {
      deviceIcon = Icons.tablet_android_rounded;
    }

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isCurrent ? AppTheme.colorSecondary.withOpacity(0.5) : const Color(0xFFEFF2F6),
          width: isCurrent ? 1.8.w : 1.2.w,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FB),
              shape: BoxShape.circle,
            ),
            child: Icon(
              deviceIcon,
              color: AppTheme.primary,
              size: 24.sp,
            ),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isCurrent ? (translation(context)?.activeNowCurrentSession ?? "Active now • Current Session") : (translation(context)?.activePrefix ?? "Active: ") + (device.lastUsedAt ?? ""),
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 12.sp,
                  ),
                ),
                if (!isCurrent) ...[
                  SizedBox(height: 12.h),
                  GestureDetector(
                    onTap: () {
                      showAlertDialog(context, thisAppModel, index, device.id, device.name);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          color: Colors.redAccent,
                          size: 14.sp,
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          translation(context)?.logoutOfDevice ?? "Log out of device",
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isCurrent) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: AppTheme.colorSecondary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6.r),
              ),
              child: Text(
                translation(context)?.current ?? "Current",
                style: TextStyle(
                  color: AppTheme.colorSecondary,
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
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
            "assets/images/img_no_connected_dev.png",
            height: 150.h,
          ),
          SizedBox(height: 24.h),
          Text(
            translation(context)?.noConnectedDevices ?? "No connected devices found",
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            translation(context)?.loginSessionsList ?? "Your login sessions will list here.",
            style: TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 13.sp,
            ),
          ),
        ],
      ),
    );
  }

  showAlertDialog(
      BuildContext context,
      ThisApplicationViewModel thisApplicationViewModel,
      int i,
      int id,
      String name) {
    Widget cancelButton = TextButton(
      child: Text(
        translation(context)?.cancel ?? "Cancel",
        style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600),
      ),
      onPressed: () {
        Navigator.of(context, rootNavigator: true).pop();
      },
    );
    Widget continueButton = TextButton(
      child: Text(
        translation(context)?.logout ?? "Log Out",
        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700),
      ),
      onPressed: () {
        Navigator.of(context, rootNavigator: true).pop();
        removeAllErrors();
        thisApplicationViewModel.deleteDeviceEndpoint(i, id);
      },
    );

    AlertDialog alert = AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Text(
        translation(context)?.warning ?? "Warning",
        style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
      ),
      content: Text(
        (translation(context)?.logoutDeviceConfirm ?? "Are you sure you want to log out of device: ") + name + "?",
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
    return displayAllDevices();
  }

  Widget loadingDevices() {
    return Center(
      child: SizedBox(
        width: 32.w,
        height: 32.h,
        child: const CircularProgressIndicator(
          backgroundColor: Colors.transparent,
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
        ),
      ),
    );
  }
}
