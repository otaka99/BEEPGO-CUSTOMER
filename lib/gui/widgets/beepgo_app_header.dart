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
import 'package:beepgo_customer/gui/widgets/auto_scrolling_header_title.dart';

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
  Size get preferredSize => Size.fromHeight(showGreeting ? 115.h : 65.h);

  @override
  Widget build(BuildContext context) {
    final thisApplicationViewModel = serviceLocator<ThisApplicationViewModel>();
    final userName = thisApplicationViewModel.currentUser?.name;
    final userAvatar = thisApplicationViewModel.currentUser?.avatar;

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
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => MyHomePage()),
                        (route) => false,
                      );
                    },
                    child: Image.asset(
                      'assets/images/beepgo_logo.png',
                      height: 36.h,
                      fit: BoxFit.contain,
                    ),
                  ),
                  if (title != null && !showGreeting) ...[
                    SizedBox(width: 12.w),
                    Expanded(
                      child: AutoScrollingHeaderTitle(
                        text: title!,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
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
                                    errorWidget: (context, url, error) {
                                      return Image.asset(
                                        "assets/images/avatar.png",
                                        width: 30.r,
                                        height: 30.r,
                                        fit: BoxFit.cover,
                                      );
                                    },
                                  ),
                                )
                              : ClipOval(
                                  child: Image.asset(
                                    "assets/images/avatar.png",
                                    width: 30.r,
                                    height: 30.r,
                                    fit: BoxFit.cover,
                                  ),
                                ),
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
}
