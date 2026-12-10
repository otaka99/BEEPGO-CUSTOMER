
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/utils/push_preference.dart';
import 'dart:io';
import 'package:beepgo_customer/gui/screens/sign_in_screen.dart';
import 'package:beepgo_customer/gui/screens/wallet_screen.dart';
import 'package:unicons/unicons.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/connection/utils.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../utils/config.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import 'about_screen.dart';
import 'change_language_screen.dart';
import 'terms_conditions_screen.dart';
import 'devices_screen.dart';
import 'favorite_places_screen.dart';
import 'reservations_screen.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'my_profile_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'regular_subscription_my_subscriptions_screen.dart';
import 'refund_requests_list_screen.dart';
import 'support/support_home_screen.dart';
import 'support/my_tickets_screen.dart';
import 'support/create_ticket_screen.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({Key? key}): super(key: key);
  @override
  ProfileScreen createState() => ProfileScreen();
}

class ProfileScreen extends State<MoreScreen> {
  bool isLoading = true;
  bool _notificationsEnabled = true;
  final ImagePicker _picker = ImagePicker();
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  @override
  void initState() {
    super.initState();
    PushPreference.isEnabled().then((v) {
      if (mounted) setState(() => _notificationsEnabled = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        if (isLoading) {
          thisApplicationViewModel.isUserLoggedIn().then((_) {
            setState(() {
              isLoading = false;
            });
          });
          return const Center(
              child: CircularProgressIndicator()
          );
        }
        else {
          return allProfileEntries(thisApplicationViewModel);
        }
      },
    );
  }

  void changeProfilePicture(BuildContext context, ThisApplicationViewModel thisApplicationViewModel) {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        return Container(
          padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                translation(context)?.updateProfilePhoto ?? "Update Profile Photo",
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              SizedBox(height: 16.h),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: AppTheme.primary),
                title: Text(translation(context)?.camera ?? 'Camera'),
                onTap: () async {
                  Navigator.pop(context);
                  String? fileName = await pickProfileImage(ImageSource.camera);
                  if(fileName != null){
                    thisApplicationViewModel.uploadAvatarEndpoint(fileName);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: AppTheme.primary),
                title: Text(translation(context)?.gallery ?? 'Gallery'),
                onTap: () async {
                  Navigator.pop(context);
                  String? fileName = await pickProfileImage(ImageSource.gallery);
                  if(fileName != null){
                    thisApplicationViewModel.uploadAvatarEndpoint(fileName);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<String?> pickProfileImage(ImageSource source) async {
    final pickedFile = await _picker.pickImage(
      source: source,
      imageQuality: 50,
    );
    if (pickedFile == null) return null;

    String cow = await createFolder('driver_documents');
    File file = File(pickedFile.path);
    String fileName = p.basename(file.path);
    File newImage = await file.copy('$cow/$fileName');
    return newImage.path;
  }

  Future<String> createFolder(String cow) async {
    final dir = Directory('${(Platform.isAndroid
        ? await getExternalStorageDirectory()
        : await getApplicationSupportDirectory()
    )!
        .path}/$cow');
    var status = await Permission.storage.status;
    if (!status.isGranted) {
      await Permission.storage.request();
    }
    if ((await dir.exists())) {
      return dir.path;
    } else {
      dir.create();
      return dir.path;
    }
  }

  Widget allProfileEntries(ThisApplicationViewModel thisApplicationViewModel) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Scaffold(
      appBar: BeepGoAppHeader(
        title: translation(context)?.more ?? "More",
      ),
      backgroundColor: AppTheme.backgroundColor,
      body: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(height: 20.h),
            // Premium Profile Card
            Container(
              margin: EdgeInsets.all(16.w),
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: thisApplicationViewModel.isLoggedIn == true
                        ? () => changeProfilePicture(context, thisApplicationViewModel)
                        : null,
                    child: Stack(
                      children: [
                        thisApplicationViewModel.isLoggedIn == true && thisApplicationViewModel.currentUser?.avatar != null
                            ? ClipOval(
                                child: Image.network(
                                  Config.buildAvatarUrl(thisApplicationViewModel.currentUser?.avatar),
                                  width: 72.w,
                                  height: 72.w,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Image.asset(
                                      "assets/images/avatar.png",
                                      width: 72.w,
                                      height: 72.w,
                                      fit: BoxFit.cover,
                                    );
                                  },
                                ),
                              )
                            : ClipOval(
                                child: Image.asset(
                                  "assets/images/avatar.png",
                                  width: 72.w,
                                  height: 72.w,
                                  fit: BoxFit.cover,
                                ),
                              ),
                        if (thisApplicationViewModel.isLoggedIn == true)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: EdgeInsets.all(4.r),
                              decoration: const BoxDecoration(
                                color: AppTheme.gold,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          thisApplicationViewModel.isLoggedIn == true
                              ? thisApplicationViewModel.currentUser?.name ?? (isRtl ? "مستخدم زائر" : "Guest User")
                              : (isRtl ? "مستخدم زائر" : "Guest User"),
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                          ),
                        ),
                        // signed in: the name alone (no membership tier); guests get the sign-in hint
                        if (thisApplicationViewModel.isLoggedIn != true) ...[
                          SizedBox(height: 4.h),
                          Text(
                            isRtl ? "سجل الدخول للوصول لجميع الميزات" : "Log in to access all features",
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppTheme.normalGrey,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (thisApplicationViewModel.isLoggedIn == true)
                    TextButton(
                      onPressed: () {
                        goToScreen(context, thisAppModel, const MyProfileScreen());
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: AppTheme.gold,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15.r),
                        ),
                        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      ),
                      child: Text(
                        isRtl ? "تعديل" : (translation(context)?.myProfile ?? "Edit"),
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Account Section
            _buildSectionCard(
              context,
              "Account",
              [
                _buildMenuItem(
                  icon: Icons.person_outline_rounded,
                  title: translation(context)?.myProfile ?? 'My Profile',
                  onTap: () {
                    goToScreen(context, thisAppModel, const MyProfileScreen());
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.card_membership_rounded,
                  title: translation(context)?.mySubscriptions ?? 'My Subscriptions',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const RegularSubscriptionMySubscriptionsScreen(),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.history_rounded,
                  title: translation(context)?.tripHistory ?? 'Trip History',
                  onTap: () {
                    goToScreen(context, thisAppModel, const ReservationsScreen());
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.assignment_return_outlined,
                  title: translation(context)?.refundRequests ?? 'طلبات الاسترداد',
                  onTap: () {
                    goToScreen(context, thisAppModel, const RefundRequestsListScreen());
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.devices_rounded,
                  title: translation(context)?.linkedDevices ?? "Connected Devices",
                  onTap: () {
                    thisAppModel.getDevicesEndpoint();
                    goToScreen(context, thisAppModel, const DevicesScreen());
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.favorite_border_rounded,
                  title: translation(context)?.favoritePlaces ?? "Favorite Places",
                  onTap: () {
                    goToScreen(context, thisAppModel, const FavoritePlacesScreen());
                  },
                ),
              ],
            ),

            // Settings Section
            _buildSectionCard(
              context,
              "Settings",
              [
                _buildMenuItem(
                  icon: Icons.language_rounded,
                  title: translation(context)?.changeLanguage ?? 'Language',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ChangeLanguageScreen(),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: UniconsLine.wallet,
                  title: translation(context)?.wallet ?? 'Wallet',
                  onTap: () {
                    goToScreen(context, thisAppModel, const WalletScreen());
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.notifications_none_rounded,
                  title: translation(context)?.notifications ?? "Notifications",
                  trailing: Switch(
                    value: _notificationsEnabled,
                    // on = gold track (clearly different from the grey "off" state)
                    activeColor: Colors.white,
                    activeTrackColor: AppTheme.gold,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: const Color(0xFFCBD5E1),
                    onChanged: (val) async {
                      setState(() {
                        _notificationsEnabled = val;
                      });
                      final isRtl = Directionality.of(context) == TextDirection.rtl;
                      final ok = await PushPreference.setEnabled(val, thisAppModel.apiToken);
                      InAppBanner.show(
                        title: ok
                            ? (val
                                ? (isRtl ? 'تم تفعيل الإشعارات' : 'Notifications turned on')
                                : (isRtl ? 'تم إيقاف الإشعارات' : 'Notifications turned off'))
                            : (isRtl
                                ? 'تم حفظ اختيارك على هذا الجهاز، وتعذّر تحديثه على الخادم الآن.'
                                : 'Saved on this device; the server could not be updated right now.'),
                        type: ok ? InAppBannerType.success : InAppBannerType.info,
                      );
                    },
                  ),
                  onTap: () {},
                ),
              ],
            ),

            // Support Section
            _buildSectionCard(
              context,
              "Support & Help",
              [
                _buildMenuItem(
                  icon: Icons.headset_mic_outlined,
                  title: isRtl ? "مركز الدعم والشكاوى" : "Support & Complaints",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SupportHomeScreen(),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.confirmation_number_outlined,
                  title: isRtl ? "تذاكري والشكاوى" : "My Tickets",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MyTicketsScreen(),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.add_comment_outlined,
                  title: isRtl ? "إنشاء تذكرة جديدة" : "New Ticket",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CreateTicketScreen(),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.description_outlined,
                  title: translation(context)?.termsConditions ?? "Terms & Conditions",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const TermsConditionsScreen(),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.info_outline_rounded,
                  title: translation(context)?.aboutApp ?? "About App",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AboutScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),

            // Action Buttons (Logout & Delete Account)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
              child: Column(
                children: [
                  ElevatedButton(
                    onPressed: () {
                      if (thisApplicationViewModel.isLoggedIn == true) {
                        showAlertLogoutDialog(context, thisApplicationViewModel);
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SignInScreen(widget),
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: thisApplicationViewModel.isLoggedIn == true
                          ? const Color(0xFFFEE2E2)
                          : AppTheme.gold,
                      foregroundColor: thisApplicationViewModel.isLoggedIn == true
                          ? Colors.red
                          : AppTheme.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      minimumSize: Size(double.infinity, 52.h),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          thisApplicationViewModel.isLoggedIn == true
                              ? Icons.logout_rounded
                              : Icons.login_rounded,
                          size: 20.sp,
                        ),
                        SizedBox(width: 10.w),
                        Text(
                          thisApplicationViewModel.isLoggedIn == true
                              ? (translation(context)?.logout ?? "Logout")
                              : (translation(context)?.login ?? "Login"),
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (thisApplicationViewModel.isLoggedIn == true) ...[
                    SizedBox(height: 12.h),
                    TextButton(
                      onPressed: () {
                        showAlertDeleteDialog(context, thisApplicationViewModel);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                      child: Text(
                        thisApplicationViewModel.requestDeleteAccountLoadingState.inLoading() == true
                            ? (isRtl ? "جاري طلب الحذف..." : "Requesting deletion...")
                            : (translation(context)?.requestDelete ?? "Delete Account"),
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Version number
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              child: Text(
                "${translation(context)?.version ?? (isRtl ? "الإصدار" : "Version")} ${Config.systemVersion}",
                style: TextStyle(
                  fontSize: 12.sp,
                  color: AppTheme.normalGrey,
                ),
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(BuildContext context, String title, List<Widget> children) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    String displayTitle = title;
    if (isRtl) {
      if (title == "Account") displayTitle = "الحساب";
      if (title == "Settings") displayTitle = "الإعدادات";
      if (title == "Support & Help") displayTitle = "الدعم والمساعدة";
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 8.h),
          child: Text(
            displayTitle,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary.withOpacity(0.8),
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 4),
              )
            ]
          ),
          child: Column(
            children: children,
          ),
        ),
        SizedBox(height: 10.h),
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.r),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Icon(
                icon,
                size: 20.sp,
                color: AppTheme.primary,
              ),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.darkNavy,
                ),
              ),
            ),
            trailing ?? Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: AppTheme.normalGrey.withOpacity(0.5),
              size: 22.sp,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 0.5,
      indent: 16.w,
      endIndent: 16.w,
      color: AppTheme.lightGrey,
    );
  }

  void goToScreen(BuildContext context, ThisApplicationViewModel thisAppModel, Widget screen) {
    if(thisAppModel.isLoggedIn == true) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => screen,
        ),
      );
    }
    else
    {
      showLoginDialog(context, widget);
    }
  }

  void showAlertDeleteDialog(BuildContext context, ThisApplicationViewModel thisApplicationViewModel) {
    showBeepGoActionSheet(
      context,
      icon: Icons.delete_forever_rounded,
      title: translation(context)?.deleteAccount ?? "Delete Account",
      message: translation(context)?.deleteAccountConfirmMessage ?? "Are you sure you want to delete your account? This action cannot be undone.",
      confirmText: translation(context)?.delete ?? "Delete",
      cancelText: translation(context)?.cancel ?? "Cancel",
      destructive: true,
    ).then((confirmed) {
      if (confirmed == true) {
        thisApplicationViewModel.requestDeleteAccountEndpoint();
      }
    });
  }

}


