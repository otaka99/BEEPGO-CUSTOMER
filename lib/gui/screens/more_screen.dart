
import 'package:beepgo_customer/gui/widgets/in_app_banner.dart';
import 'package:beepgo_customer/utils/push_preference.dart';
import 'dart:io';
import 'package:beepgo_customer/gui/screens/sign_in_screen.dart';
import 'package:beepgo_customer/gui/screens/wallet_screen.dart';
import 'package:unicons/unicons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/connection/utils.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../utils/config.dart';
import '../../utils/area_suggestion.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';
import 'about_screen.dart';
import 'change_language_screen.dart';
import 'terms_conditions_screen.dart';
import 'devices_screen.dart';
import 'favorite_places_screen.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'my_profile_screen.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'regular_subscription_my_subscriptions_screen.dart';
import 'refund_requests_list_screen.dart';
import 'support/support_home_screen.dart';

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

    String cow = await createFolder('profile_photos');
    File file = File(pickedFile.path);
    String fileName = p.basename(file.path);
    File newImage = await file.copy('$cow/$fileName');
    return newImage.path;
  }

  // app-specific folder: needs no storage permission
  Future<String> createFolder(String cow) async {
    final dir = Directory('${(Platform.isAndroid
        ? await getExternalStorageDirectory()
        : await getApplicationSupportDirectory()
    )!
        .path}/$cow');
    if (!(await dir.exists())) {
      await dir.create(recursive: true);
    }
    return dir.path;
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
                                child: CachedNetworkImage(
                                  imageUrl: Config.buildAvatarUrl(thisApplicationViewModel.currentUser?.avatar),
                                  width: 72.w,
                                  height: 72.w,
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, error) {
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
                        translation(context)?.edit ?? (isRtl ? "تعديل" : "Edit"),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Account Section (profile is edited from the card above; past trips live in the "My Trips" tab)
            _buildSectionCard(
              isRtl ? "الحساب" : "Account",
              [
                _buildMenuItem(
                  icon: Icons.card_membership_rounded,
                  title: translation(context)?.mySubscriptions ?? 'My Subscriptions',
                  onTap: () {
                    goToScreen(context, thisAppModel, const RegularSubscriptionMySubscriptionsScreen());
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
              isRtl ? "الإعدادات" : "Settings",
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
                  icon: Icons.notifications_none_rounded,
                  title: translation(context)?.notifications ?? "Notifications",
                  trailing: Switch(
                    value: _notificationsEnabled,
                    // on = navy track (selected states are navy, not gold)
                    activeColor: Colors.white,
                    activeTrackColor: AppTheme.primary,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: const Color(0xFFCBD5E1),
                    onChanged: _setNotifications,
                  ),
                  // the whole row toggles, not only the switch
                  onTap: () => _setNotifications(!_notificationsEnabled),
                ),
              ],
            ),

            // Support Section (the support hub holds "my tickets" and "new ticket")
            _buildSectionCard(
              isRtl ? "الدعم والمساعدة" : "Support & Help",
              [
                _buildMenuItem(
                  icon: Icons.add_location_alt_outlined,
                  title: isRtl ? "اقترح منطقة أو محطة" : "Suggest an area or stop",
                  onTap: () => openAreaSuggestionForm(context),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.headset_mic_outlined,
                  title: isRtl ? "الدعم والشكاوى" : "Support & Complaints",
                  onTap: () {
                    goToScreen(context, thisAppModel, const SupportHomeScreen());
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.description_outlined,
                  title: translation(context)?.termsAndConditions ?? "Terms & Conditions",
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
                          : Colors.white,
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

  Future<void> _setNotifications(bool val) async {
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
  }

  Widget _buildSectionCard(String displayTitle, List<Widget> children) {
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
    ).then((confirmed) async {
      if (confirmed != true) return;
      // deletion is scheduled (permanent within 3 days); the account is signed out after it
      final ok = await thisApplicationViewModel.submitDeleteAccountRequest();
      if (!mounted) return;
      InAppBanner.show(
        title: ok
            ? (translation(context)?.deleteAccountRequestSuccess ?? 'Account deletion scheduled.')
            : (thisApplicationViewModel.requestDeleteAccountLoadingState.error ?? translation(context)?.error ?? 'Error'),
        type: ok ? InAppBannerType.success : InAppBannerType.error,
        duration: const Duration(seconds: 6),
      );
      if (ok) {
        await thisApplicationViewModel.signOut();
      }
    });
  }

}


