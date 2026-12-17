import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:unicons/unicons.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/config.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/gui/screens/notifications_screen.dart';
import 'package:beepgo_customer/gui/screens/my_profile_screen.dart';
import 'package:beepgo_customer/main.dart';
import 'package:beepgo_customer/widgets.dart';

class BeepGoAppHeader extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final bool showGreeting;
  final bool showBackButton;
  final Widget? trailing;

  const BeepGoAppHeader({
    Key? key,
    this.title,
    this.showGreeting = false,
    this.showBackButton = false,
    this.trailing,
  }) : super(key: key);

  @override
  // padding 16.h + logo 50.h, plus room for the greeting line at larger text sizes
  Size get preferredSize => Size.fromHeight(showGreeting ? 124.h : 70.h);

  @override
  Widget build(BuildContext context) {
    final thisApplicationViewModel = serviceLocator<ThisApplicationViewModel>();
    final userName = thisApplicationViewModel.currentUser?.name;
    final userAvatar = thisApplicationViewModel.currentUser?.avatar;
    // inner pages (back + title): the title replaces the logo and gets the whole free width
    final bool hasTitle = title != null && title!.trim().isNotEmpty && !showGreeting;
    final bool showLogo = !(hasTitle && showBackButton);

    return Container(
      color: AppTheme.backgroundColor,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (showBackButton) ...[
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: EdgeInsets.all(8.r),
                        margin: EdgeInsets.only(right: 8.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.primary, size: 16.sp),
                      ),
                    ),
                  ],
                  // Logo
                  if (showLogo) GestureDetector(
                    onTap: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => MyHomePage()),
                        (route) => false,
                      );
                    },
                    child: Image.asset(
                      'assets/images/beepgo_logo.png',
                      height: 50.h,
                      fit: BoxFit.contain,
                    ),
                  ),
                  if (hasTitle) ...[
                    SizedBox(width: showLogo ? 12.w : 4.w),
                    Expanded(
                      child: Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                  ] else
                    const Spacer(),
                   // Actions: Notification + Profile or custom trailing
                  trailing ?? Row(
                    children: [
                      // Notification Icon
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                          );
                        },
                        child: Container(
                          padding: EdgeInsets.all(8.r),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            UniconsLine.bell,
                            size: 18.sp,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      // Profile Icon
                      GestureDetector(
                        onTap: () {
                          if (thisApplicationViewModel.isLoggedIn == true) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const MyProfileScreen()),
                            );
                          } else {
                            showLoginDialog(context, const MyProfileScreen());
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.w),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: userAvatar != null && userAvatar.isNotEmpty
                              ? ClipOval(
                                  child: CachedNetworkImage(
                                    imageUrl: Config.buildAvatarUrl(userAvatar),
                                    width: 30.r,
                                    height: 30.r,
                                    fit: BoxFit.cover,
                                    errorWidget: (context, url, error) => _initialsAvatar(userName),
                                  ),
                                )
                              : _initialsAvatar(userName),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (showGreeting) ...[
                SizedBox(height: 10.h),
                Builder(
                  builder: (context) {
                    final isRtl = Directionality.of(context) == TextDirection.rtl;
                    final hasName = userName != null && userName.trim().isNotEmpty;
                    final firstName = hasName ? userName.trim().split(' ').first : '';

                    String greetingText;
                    if (isRtl) {
                      greetingText = hasName ? 'مرحباً $firstName 👋' : 'مرحباً 👋';
                    } else {
                      greetingText = hasName ? 'Hello, $firstName 👋' : 'Hello 👋';
                    }

                    return Text(
                      greetingText,
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// No photo: navy circle with the first letter of the name (the grey placeholder looked broken).
  Widget _initialsAvatar(String? name) {
    final trimmed = name?.trim() ?? '';
    return Container(
      width: 30.r,
      height: 30.r,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
      child: trimmed.isEmpty
          ? Icon(Icons.person_rounded, color: AppTheme.gold, size: 18.sp)
          : Text(
              trimmed.characters.first.toUpperCase(),
              style: TextStyle(color: AppTheme.gold, fontSize: 14.sp, fontWeight: FontWeight.w800, height: 1),
            ),
    );
  }
}
