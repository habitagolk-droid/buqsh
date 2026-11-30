import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:six_cash/features/auth/controllers/auth_controller.dart';
import 'package:six_cash/features/onboarding/controllers/on_boarding_controller.dart';
import 'package:six_cash/features/pos/auth/cashier_auth_controller.dart';
import 'package:six_cash/features/pos/auth/cashier_session_info.dart';
import 'package:six_cash/features/splash/controllers/splash_controller.dart';
import 'package:six_cash/features/setting/controllers/theme_controller.dart';
import 'package:six_cash/data/api/api_checker.dart';
import 'package:six_cash/data/local/offline_snapshot_store.dart';
import 'package:six_cash/features/auth/domain/models/user_short_data_model.dart';
import 'package:six_cash/features/setting/domain/models/profile_model.dart';
import 'package:six_cash/features/setting/domain/reposotories/profile_repo.dart';
import 'package:six_cash/helper/dialog_helper.dart';
import 'package:six_cash/helper/route_helper.dart';
import 'package:six_cash/common/widgets/custom_country_code_widget.dart';
import 'package:six_cash/helper/custom_snackbar_helper.dart';
import 'package:six_cash/common/widgets/custom_dialog_widget.dart';
import 'package:six_cash/util/app_constants.dart';
import 'package:six_cash/services/token_storage.dart';

import '../../transaction_money/controllers/bootom_slider_controller.dart';

class ProfileController extends GetxController implements GetxService {
  final ProfileRepo profileRepo;
  final OfflineSnapshotStore? offlineSnapshotStore;
  ProfileController({required this.profileRepo, this.offlineSnapshotStore});
  final BottomSliderController bottomSliderController =
      Get.find<BottomSliderController>();
  ProfileModel? _userInfo;
  CashierSessionInfo? _cashierSessionInfo;
  bool _isLoading = false;
  DateTime? _snapshotSyncedAtUtc;
  bool _isShowingOfflineSnapshot = false;

  ProfileModel? get userInfo => _userInfo;
  CashierSessionInfo? get cashierSessionInfo => _cashierSessionInfo;
  bool get isLoading => _isLoading;
  DateTime? get snapshotSyncedAtUtc => _snapshotSyncedAtUtc;
  bool get isShowingOfflineSnapshot => _isShowingOfflineSnapshot;
  String _gender = 'Male';
  String get gender => _gender;
  // String _occupation = occupationData[1]['title'];
  // String get occupation => _occupation;
  int select = 0;

  set setUserInfo(ProfileModel value) {
    _userInfo = value;
  }

  Future<void> getProfileData({
    bool reload = false,
    bool isUpdate = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(AppConstants.activeRoleKey) == 'cashier') {
      _userInfo = null;
      _cashierSessionInfo = Get.isRegistered<CashierAuthController>()
          ? Get.find<CashierAuthController>().sessionInfo
          : null;
      _isLoading = false;
      update();
      return;
    }

    _cashierSessionInfo = null;
    if (reload || _userInfo == null) {
      _userInfo = null;
      _isLoading = true;
      _snapshotSyncedAtUtc = null;
      _isShowingOfflineSnapshot = false;
      if (isUpdate) {
        update();
      }
    }

    if (_userInfo == null) {
      try {
        Response response = await profileRepo.getProfileDataApi();
        if (response.statusCode == 200 && response.body is Map) {
          final model = ProfileModel.fromJson(
            Map<String, dynamic>.from(response.body as Map),
          );
          _userInfo = model;
          final snapshotUserId = await _reconcileSnapshotUserId(model);
          if (snapshotUserId != null) {
            try {
              await offlineSnapshotStore?.saveSnapshot(
                userId: snapshotUserId,
                role: _activeSnapshotRole.name,
                snapshotKey: 'profile',
                payload: model.toOfflineSnapshotJson(),
              );
              _snapshotSyncedAtUtc = DateTime.now().toUtc();
            } catch (e) {
              debugPrint('Could not save offline profile snapshot: $e');
            }
          }
          _isShowingOfflineSnapshot = false;
          await _syncAuthUserData(model);
        } else if (_isOfflineOrNetworkFailure(response.statusCode)) {
          final restored = await _restoreProfileSnapshot();
          if (!restored) ApiChecker.checkApi(response);
        } else {
          ApiChecker.checkApi(response);
        }
      } catch (e) {
        debugPrint('Profile request failed: $e');
        await _restoreProfileSnapshot();
      } finally {
        _isLoading = false;
        update();
      }
    }
  }

  UserRole get _activeSnapshotRole {
    final roleName = profileRepo.apiClient.sharedPreferences.getString(
      AppConstants.activeRoleKey,
    );
    return UserRole.values.firstWhere(
      (role) => role.name == roleName,
      orElse: () => UserRole.customer,
    );
  }

  bool _isOfflineOrNetworkFailure(int? statusCode) =>
      profileRepo.apiClient.isOfflineSession ||
      statusCode == 423 ||
      statusCode == 1 ||
      statusCode == 0;

  Future<int?> _reconcileSnapshotUserId(ProfileModel model) async {
    final role = _activeSnapshotRole;
    final storedId = await TokenStorage.getUserId(role);
    final responseId = model.id;
    if (responseId == null || responseId <= 0) return storedId;

    if (storedId != null && storedId != responseId) {
      try {
        await offlineSnapshotStore?.clearUserSnapshots(
          userId: storedId,
          role: role.name,
        );
      } catch (e) {
        debugPrint('Could not clear previous profile snapshot: $e');
      }
    }
    await TokenStorage.saveUserId(role, responseId);
    return responseId;
  }

  Future<bool> _restoreProfileSnapshot() async {
    final store = offlineSnapshotStore;
    if (store == null) return false;
    try {
      final role = _activeSnapshotRole;
      final userId = await TokenStorage.getUserId(role);
      if (userId == null) return false;
      final snapshot = await store.readSnapshot(
        userId: userId,
        role: role.name,
        snapshotKey: 'profile',
      );
      if (snapshot == null) return false;
      final model = ProfileModel.fromJson(snapshot.payload);
      if (model.id != null && model.id != userId) return false;

      _userInfo = model;
      _snapshotSyncedAtUtc = snapshot.syncedAtUtc;
      _isShowingOfflineSnapshot = true;
      await _syncAuthUserData(model);
      return true;
    } catch (e) {
      debugPrint('Could not read offline profile snapshot: $e');
      return false;
    }
  }

  Future<void> _syncAuthUserData(ProfileModel model) async {
    if (!Get.isRegistered<AuthController>()) return;
    final phone = model.phone;
    await Get.find<AuthController>().setUserData(
      UserShortDataModel(
        name: '${model.fName ?? ''} ${model.lName ?? ''}'.trim(),
        phone: phone?.replaceAll(
          '${CustomCountryCodeWidget.getCountryCode(phone)}',
          '',
        ),
        countryCode: CustomCountryCodeWidget.getCountryCode(phone),
        qrCode: model.qrCode,
      ),
    );
  }

  Future<void> changePin({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if ((oldPassword.length < 4) ||
        (newPassword.length < 4) ||
        (confirmPassword.length < 4)) {
      showCustomSnackBarHelper('please_input_4_digit_pin'.tr);
    } else if (newPassword != confirmPassword) {
      showCustomSnackBarHelper('pin_not_matched'.tr);
    } else {
      _isLoading = true;
      update();
      Response response = await profileRepo.changePinApi(
        oldPin: oldPassword,
        newPin: newPassword,
        confirmPin: confirmPassword,
      );

      if (response.statusCode == 200) {
        final authController = Get.find<AuthController>();
        await authController.updatePin(newPassword);
        if (authController.authRepo.sharedPreferences.getString(
              AppConstants.activeRoleKey,
            ) ==
            'customer') {
          await authController.authRepo.writeSecureData(
            AppConstants.offlineLoginPin,
            newPassword,
          );
          await authController.authRepo.sharedPreferences.setInt(
            AppConstants.offlineLoginVerifiedAt,
            DateTime.now().millisecondsSinceEpoch,
          );
          await authController.authRepo.sharedPreferences.remove(
            AppConstants.offlineLoginAttempts,
          );
          await authController.authRepo.sharedPreferences.remove(
            AppConstants.offlineLoginLockedUntil,
          );
        }
        UserShortDataModel? userData = Get.find<AuthController>().getUserData();

        Get.offAllNamed(
          RouteHelper.getLoginRoute(
            countryCode: userData?.countryCode,
            phoneNumber: userData?.phone,
          ),
        );
      } else {
        ApiChecker.checkApi(response);
      }
      _isLoading = false;
      update();
    }
  }

  Future<Response> pinVerify({
    required String? getPin,
    bool isUpdateTwoFactor = true,
  }) async {
    if (getPin == null || getPin.trim().isEmpty) {
      showCustomSnackBarHelper('please_enter_your_valid_pin'.tr, isError: true);
      return const Response(statusCode: 400, statusText: 'PIN cannot be empty');
    }
    bottomSliderController.setIsLoading = true;
    final Response response = await profileRepo.pinVerifyApi(pin: getPin);

    if (response.statusCode == 200) {
      bottomSliderController.isPinVerified = true;
      bottomSliderController.setIsLoading = false;
      if (isUpdateTwoFactor) {
        updateTwoFactor();
      }
      bottomSliderController.resetPinField();
    } else {
      bottomSliderController.isPinVerified = false;
      bottomSliderController.setIsLoading = false;
      bottomSliderController.resetPinField();
      Get.back();
      ApiChecker.checkApi(response);
    }
    update();
    return response;
  }

  Future<void> updateTwoFactor() async {
    _isLoading = true;
    update();
    Response response = await profileRepo.updateTwoFactorApi();
    await getProfileData(reload: true);
    if (response.statusCode == 200) {
      showCustomSnackBarHelper(response.body['message'], isError: false);
      _isLoading = false;
    } else {
      ApiChecker.checkApi(response);
      _isLoading = false;
    }
    update();
  }

  void routeToTwoFactorAuthScreen(String getPin) {
    pinVerify(getPin: getPin);
  }

  Future twoFactorOnTap() async {
    await pinVerify(getPin: bottomSliderController.pin);
  }

  void twoFactorOnChange() async {
    await updateTwoFactor();
    await getProfileData(reload: true);
  }

  ///Change theme..
  bool _isSwitched = Get.find<ThemeController>().darkTheme;
  var textValue = 'Switch is OFF';

  bool get isSwitched => _isSwitched;

  void onChangeTheme() {
    if (_isSwitched == false) {
      _isSwitched = true;
      textValue = 'Switch Button is ON';
      Get.find<ThemeController>().toggleTheme();
      update();
    } else {
      _isSwitched = false;
      textValue = 'Switch Button is OFF';
      Get.find<ThemeController>().toggleTheme();
      update();
    }
  }

  void logOut(BuildContext context) {
    DialogHelper.showAnimatedDialog(
      context,
      CustomDialogWidget(
        icon: Icons.logout,
        title: 'logout'.tr,
        description: 'are_you_sure_you_want_to_logout'.tr,
        onTapFalseText: 'clear_logout'.tr,
        onTapTrueText: 'logout'.tr,
        isFailed: true,
        onTapFalse: () {
          Get.find<AuthController>().removeBiometricPin().then((value) {
            Get.find<OnBoardingController>().updatePageIndex(0);
            Get.find<AuthController>().logout();
            Get.find<SplashController>().removeSharedData();
            Navigator.pop(context);
          });
        },
        onTapTrue: () {
          Get.find<AuthController>().logout();
          Navigator.of(context).pop(true);
        },
      ),
      dismissible: false,
      isFlip: true,
    );
  }

  setGender(String select) {
    _gender = select;
    update();
  }
  // setSelect(int index, String occupation){
  //   select = index;
  //   _occupation = occupation;
  //   update();
  // }
}
