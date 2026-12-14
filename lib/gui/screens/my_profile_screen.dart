
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/gui/widgets/form_error.dart';
import 'package:beepgo_customer/model/loading_state.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/keyboard.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../utils/config.dart';
import '../languages/language_constants.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({Key? key}) : super(key: key);

  @override
  MyProfileScreenState createState() => MyProfileScreenState();
}

class MyProfileScreenState extends State<MyProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  bool buttonPressed = true;

  String errorMessage = '';
  List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  String? phoneNumberStr, addressStr;

  @override
  void initState(){
    super.initState();
    errorMessage = '';
    if (thisAppModel.currentUser != null) {
      setState(() {
        phoneNumberStr = thisAppModel.currentUser!.telNumber ?? '';
        addressStr = thisAppModel.currentUser!.address ?? '';
      });
    }
  }

  void changeProfilePicture(BuildContext context, ThisApplicationViewModel thisAppViewModel) {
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
                    thisAppViewModel.uploadAvatarEndpoint(fileName);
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
                    thisAppViewModel.uploadAvatarEndpoint(fileName);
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

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisAppModel, child) {
        if(thisAppModel.updateProfileLoadingState.error != null) {
          errors.clear();
          errors.add(thisAppModel.updateProfileLoadingState.error!);
        }
        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: BeepGoAppHeader(
            title: translation(context)?.myProfile ?? 'Edit Profile',
            showBackButton: true,
          ),
          body: SafeArea(child: _drawField(thisAppModel)),
        );
      }
    );
  }

  Widget _drawField(ThisApplicationViewModel thisAppModel) {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Profile image with edit camera badge
            Center(
              child: Stack(
                children: [
                  thisAppModel.isLoggedIn == true && thisAppModel.currentUser?.avatar != null
                      ? ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: Config.buildAvatarUrl(thisAppModel.currentUser?.avatar),
                            width: 108.w,
                            height: 108.w,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) {
                              return Image.asset(
                                "assets/images/avatar.png",
                                width: 108.w,
                                height: 108.w,
                                fit: BoxFit.cover,
                              );
                            },
                          ),
                        )
                      : ClipOval(
                          child: Image.asset(
                            "assets/images/avatar.png",
                            width: 108.w,
                            height: 108.w,
                            fit: BoxFit.cover,
                          ),
                        ),
                  Positioned(
                    bottom: 0,
                    right: 4.w,
                    child: InkWell(
                      onTap: () => changeProfilePicture(context, thisAppModel),
                      child: Container(
                        padding: EdgeInsets.all(8.r),
                        decoration: const BoxDecoration(
                          color: AppTheme.gold,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.camera_alt,
                          size: 18.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 24.h),

            // Profile info card (Name, Email, Phone, Address)
            _buildSectionContainer(
              title: translation(context)?.basicInformation ?? "Personal Information",
              children: [
                _buildReadOnlyField(
                  icon: Icons.person_outline_rounded,
                  label: translation(context)?.profileUsername ?? "Username",
                  value: thisAppModel.currentUser?.name ?? "Guest User",
                ),
                SizedBox(height: 16.h),
                _buildReadOnlyField(
                  icon: Icons.email_outlined,
                  label: translation(context)?.emailAddress ?? "Email Address",
                  value: thisAppModel.currentUser?.email ?? "",
                ),
                SizedBox(height: 16.h),
                // Editable Phone
                TextFormField(
                  initialValue: phoneNumberStr,
                  keyboardType: TextInputType.phone,
                  maxLength: 20,
                  onChanged: (value) => phoneNumberStr = value,
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
                  decoration: _inputDecoration(
                    icon: Icons.phone_outlined,
                    label: translation(context)?.phoneNumber ?? 'Phone number',
                  ),
                  validator: (value) {
                    if (value!.isEmpty) {
                      return translation(context)?.pleaseEnterPhoneNumber ?? 'Please enter your phone number';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16.h),
                // Editable Address
                TextFormField(
                  initialValue: addressStr,
                  keyboardType: TextInputType.streetAddress,
                  maxLength: 100,
                  onChanged: (value) => addressStr = value,
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
                  decoration: _inputDecoration(
                    icon: Icons.location_on_outlined,
                    label: translation(context)?.address ?? 'Address',
                  ),
                  validator: (value) {
                    if (value!.isEmpty) {
                      return translation(context)?.pleaseEnterAddress ?? 'Please enter your address';
                    }
                    return null;
                  },
                ),
              ],
            ),
            SizedBox(height: 16.h),

            // Change Password Card
            _buildSectionContainer(
              title: translation(context)?.changePassword ?? "Change Password",
              children: [
                TextFormField(
                  obscureText: true,
                  style: TextStyle(fontSize: 15.sp),
                  decoration: _inputDecoration(
                    icon: Icons.lock_outline_rounded,
                    label: translation(context)?.currentPassword ?? "Current Password",
                  ),
                ),
                SizedBox(height: 16.h),
                TextFormField(
                  obscureText: true,
                  style: TextStyle(fontSize: 15.sp),
                  decoration: _inputDecoration(
                    icon: Icons.shield_outlined,
                    label: translation(context)?.newPassword ?? "New Password",
                  ),
                ),
                SizedBox(height: 16.h),
                TextFormField(
                  obscureText: true,
                  style: TextStyle(fontSize: 15.sp),
                  decoration: _inputDecoration(
                    icon: Icons.lock_clock_outlined,
                    label: translation(context)?.confirmPassword ?? "Confirm Password",
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),

            // Delete Account Warning Card
            Container(
              padding: EdgeInsets.all(16.r),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: Colors.red.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(10.r),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.delete_forever_rounded, color: Colors.red, size: 24.sp),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          translation(context)?.deleteAccount ?? "Delete Account",
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade900,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          translation(context)?.deleteAccountWarning ?? "Your data will be permanently removed.",
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _showDeleteDialog(thisAppModel);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                    ),
                    child: Text(translation(context)?.delete ?? "Delete", style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            SizedBox(height: 24.h),

            FormError(errors: errors),
            if (errorMessage.isNotEmpty)
              Padding(
                padding: EdgeInsets.all(8.r),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: AppTheme.colorSecondary),
                    SizedBox(width: 10.w),
                    Flexible(
                      child: Text(
                        errorMessage,
                        style: AppTheme.subCaptionSecondary,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),

            // Action Buttons (Save Changes & Cancel)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, 50.h),
                      side: const BorderSide(color: AppTheme.primary, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                    ),
                    child: Text(
                      translation(context)?.cancel ?? "Cancel",
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate() &&
                          !thisAppModel.updateProfileLoadingState.inLoading()) {
                        _formKey.currentState!.save();
                        KeyboardUtil.hideKeyboard(context);
                        thisAppModel.updateProfileEndpoint(
                            context, phoneNumberStr, addressStr);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      minimumSize: Size(0, 50.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      elevation: 0,
                    ),
                    child: thisAppModel.updateProfileLoadingState.inLoading()
                        ? SizedBox(
                            width: 20.r,
                            height: 20.r,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            translation(context)?.save ?? 'Save',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 30.h),
          ],
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.normalGrey, size: 20.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppTheme.normalGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.primary.withOpacity(0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.lock_outline_rounded, color: AppTheme.normalGrey.withOpacity(0.4), size: 16.sp),
        ],
      ),
    );
  }

  Widget _buildSectionContainer({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: const Color(0xFFEFF2F6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.primary,
            ),
          ),
          SizedBox(height: 16.h),
          ...children,
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required IconData icon,
    required String label,
  }) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: AppTheme.primary, size: 20.sp),
      labelText: label,
      labelStyle: TextStyle(color: AppTheme.normalGrey, fontSize: 13.sp),
      counterText: "",
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: AppTheme.lightGrey),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: AppTheme.gold, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: AppTheme.lightGrey),
      ),
    );
  }

  void _showDeleteDialog(ThisApplicationViewModel thisApplicationViewModel) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Text(translation(context)?.deleteAccount ?? "Delete Account"),
          content: Text(translation(context)?.deleteAccountConfirmMessage ?? "Are you sure you want to delete your account? This action cannot be undone."),
          actions: <Widget>[
            TextButton(
              child: Text(translation(context)?.cancel ?? "Cancel"),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: Text(translation(context)?.delete ?? "Delete", style: const TextStyle(color: Colors.red)),
              onPressed: () {
                thisApplicationViewModel.requestDeleteAccountEndpoint();
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    thisAppModel.updateProfileLoadingState = LoadingState();
    super.dispose();
  }
}