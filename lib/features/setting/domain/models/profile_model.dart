import 'dart:convert';

import 'package:six_cash/features/setting/domain/enums/kyc_verificaiton.dart';

ProfileModel userInfoFromJson(String str) =>
    ProfileModel.fromJson(json.decode(str) as Map<String, dynamic>);

class ProfileModel {
  ProfileModel({
    this.id,
    this.fName,
    this.lName,
    this.phone,
    this.email,
    this.image,
    this.type,
    this.gender,
    this.occupation,
    this.twoFactor,
    this.fcmToken,
    this.balance,
    this.uniqueId,
    this.qrCode,
    this.kycStatus,
    this.pendingBalance,
    this.pendingWithdrawCount,
    this.transactionLimits,
  });

  int? id;
  String? fName;
  String? lName;
  String? phone;
  String? email;
  String? image;
  int? type;
  String? gender;
  String? occupation;
  bool? twoFactor;
  String? fcmToken;
  double? balance;
  String? uniqueId;
  String? qrCode;
  KycVerification? kycStatus;
  double? pendingBalance;
  int? pendingWithdrawCount;
  TransactionLimit? transactionLimits;

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final source = _profilePayload(json);
    return ProfileModel(
      id: _toInt(source['id'] ?? source['user_id'] ?? source['customer_id']),
      fName: _toStringOrNull(source['f_name'] ?? source['first_name']),
      lName: _toStringOrNull(source['l_name'] ?? source['last_name']),
      phone: _toStringOrNull(source['phone']),
      email: _toStringOrNull(source['email']),
      image: _toStringOrNull(source['image']),
      type: _toInt(source['type']),
      gender: _toStringOrNull(source['gender']),
      occupation: _toStringOrNull(source['occupation']),
      twoFactor: _toBool(source['two_factor']),
      fcmToken: _toStringOrNull(source['fcm_token']),
      balance: _toDouble(source['balance']),
      uniqueId: _toStringOrNull(source['unique_id']),
      qrCode: _toStringOrNull(source['qr_code']),
      kycStatus: _parseKycStatus(
        source['is_kyc_verified'] ?? source['kyc_status'],
      ),
      pendingBalance: _toDouble(source['pending_balance']),
      pendingWithdrawCount: _toInt(source['pending_withdraw_count']),
      transactionLimits: source['transaction_limits'] is Map
          ? TransactionLimit.fromJson(
              Map<String, dynamic>.from(source['transaction_limits'] as Map),
            )
          : null,
    );
  }

  /// Complete model serialization for local snapshots. FCM tokens are deliberately
  /// excluded because they are not needed to render a profile offline.
  Map<String, dynamic> toOfflineSnapshotJson() => {
    if (id != null) 'id': id,
    'f_name': fName,
    'l_name': lName,
    'phone': phone,
    'email': email,
    'image': image,
    'type': type,
    'gender': gender,
    'occupation': occupation,
    'two_factor': twoFactor == null ? null : (twoFactor! ? 1 : 0),
    'balance': balance,
    'unique_id': uniqueId,
    'qr_code': qrCode,
    'is_kyc_verified': _kycStatusToApiValue(kycStatus),
    'pending_balance': pendingBalance,
    'pending_withdraw_count': pendingWithdrawCount,
    'transaction_limits': transactionLimits?.toJson(),
  };

  static Map<String, dynamic> _profilePayload(Map<String, dynamic> json) {
    for (final key in const ['data', 'user', 'profile']) {
      final nested = json[key];
      if (nested is Map) return Map<String, dynamic>.from(nested);
    }
    return Map<String, dynamic>.from(json);
  }

  static String? _toStringOrNull(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty || result.toLowerCase() == 'null' ? null : result;
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse(value.toString());
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return value == null ? null : double.tryParse(value.toString());
  }

  static bool? _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    switch (value?.toString().toLowerCase().trim()) {
      case '1':
      case 'true':
      case 'yes':
        return true;
      case '0':
      case 'false':
      case 'no':
        return false;
      default:
        return null;
    }
  }

  static KycVerification _parseKycStatus(dynamic value) {
    switch (value?.toString().toLowerCase().trim()) {
      case '0':
      case 'pending':
        return KycVerification.pending;
      case '1':
      case 'approve':
      case 'approved':
        return KycVerification.approve;
      case '2':
      case 'denied':
      case 'rejected':
        return KycVerification.denied;
      default:
        return KycVerification.needApply;
    }
  }

  static int _kycStatusToApiValue(KycVerification? value) => switch (value) {
    KycVerification.pending => 0,
    KycVerification.approve => 1,
    KycVerification.denied => 2,
    KycVerification.needApply || null => -1,
  };
}

class Transaction {
  final int dailyCount;
  final int monthlyCount;
  final double dailyAmount;
  final double monthlyAmount;

  Transaction(
    this.dailyCount,
    this.monthlyCount,
    this.dailyAmount,
    this.monthlyAmount,
  );
}

class TransactionLimit {
  double? dailyAddMoneyAmount;
  double? monthlyAddMoneyAmount;
  int? dailyAddMoneyCount;
  int? monthlyAddMoneyCount;
  int? dailySendMoneyCount;
  int? monthlySendMoneyCount;
  double? dailySendMoneyAmount;
  double? monthlySendMoneyAmount;
  int? dailyCashOutCount;
  int? monthlyCashOutCount;
  double? dailyCashOutAmount;
  double? monthlyCashOutAmount;
  int? dailySendMoneyRequestCount;
  int? monthlySendMoneyRequestCount;
  double? dailySendMoneyRequestAmount;
  double? monthlySendMoneyRequestAmount;
  int? dailyWithdrawRequestCount;
  int? monthlyWithdrawRequestCount;
  double? dailyWithdrawRequestAmount;
  double? monthlyWithdrawRequestAmount;

  TransactionLimit({
    this.dailyAddMoneyCount,
    this.monthlyAddMoneyCount,
    this.dailyAddMoneyAmount,
    this.monthlyAddMoneyAmount,
    this.dailySendMoneyCount,
    this.monthlySendMoneyCount,
    this.dailySendMoneyAmount,
    this.monthlySendMoneyAmount,
    this.dailyCashOutCount,
    this.monthlyCashOutCount,
    this.dailyCashOutAmount,
    this.monthlyCashOutAmount,
    this.dailySendMoneyRequestCount,
    this.monthlySendMoneyRequestCount,
    this.dailySendMoneyRequestAmount,
    this.monthlySendMoneyRequestAmount,
    this.dailyWithdrawRequestCount,
    this.monthlyWithdrawRequestCount,
    this.dailyWithdrawRequestAmount,
    this.monthlyWithdrawRequestAmount,
  });

  factory TransactionLimit.fromJson(
    Map<String, dynamic> json,
  ) => TransactionLimit(
    dailyAddMoneyCount: _toInt(json['daily_add_money_count']),
    monthlyAddMoneyCount: _toInt(json['monthly_add_money_count']),
    dailyAddMoneyAmount: _toDouble(json['daily_add_money_amount']),
    monthlyAddMoneyAmount: _toDouble(json['monthly_add_money_amount']),
    dailySendMoneyCount: _toInt(json['daily_send_money_count']),
    monthlySendMoneyCount: _toInt(json['monthly_send_money_count']),
    dailySendMoneyAmount: _toDouble(json['daily_send_money_amount']),
    monthlySendMoneyAmount: _toDouble(json['monthly_send_money_amount']),
    dailyCashOutCount: _toInt(json['daily_cash_out_count']),
    monthlyCashOutCount: _toInt(json['monthly_cash_out_count']),
    dailyCashOutAmount: _toDouble(json['daily_cash_out_amount']),
    monthlyCashOutAmount: _toDouble(json['monthly_cash_out_amount']),
    dailySendMoneyRequestCount: _toInt(json['daily_send_money_request_count']),
    monthlySendMoneyRequestCount: _toInt(
      json['monthly_send_money_request_count'],
    ),
    dailySendMoneyRequestAmount: _toDouble(
      json['daily_send_money_request_amount'],
    ),
    monthlySendMoneyRequestAmount: _toDouble(
      json['monthly_send_money_request_amount'],
    ),
    dailyWithdrawRequestCount: _toInt(json['daily_withdraw_request_count']),
    monthlyWithdrawRequestCount: _toInt(json['monthly_withdraw_request_count']),
    dailyWithdrawRequestAmount: _toDouble(
      json['daily_withdraw_request_amount'],
    ),
    monthlyWithdrawRequestAmount: _toDouble(
      json['monthly_withdraw_request_amount'],
    ),
  );

  Map<String, dynamic> toJson() => {
    'daily_add_money_count': dailyAddMoneyCount,
    'monthly_add_money_count': monthlyAddMoneyCount,
    'daily_add_money_amount': dailyAddMoneyAmount,
    'monthly_add_money_amount': monthlyAddMoneyAmount,
    'daily_send_money_count': dailySendMoneyCount,
    'monthly_send_money_count': monthlySendMoneyCount,
    'daily_send_money_amount': dailySendMoneyAmount,
    'monthly_send_money_amount': monthlySendMoneyAmount,
    'daily_cash_out_count': dailyCashOutCount,
    'monthly_cash_out_count': monthlyCashOutCount,
    'daily_cash_out_amount': dailyCashOutAmount,
    'monthly_cash_out_amount': monthlyCashOutAmount,
    'daily_send_money_request_count': dailySendMoneyRequestCount,
    'monthly_send_money_request_count': monthlySendMoneyRequestCount,
    'daily_send_money_request_amount': dailySendMoneyRequestAmount,
    'monthly_send_money_request_amount': monthlySendMoneyRequestAmount,
    'daily_withdraw_request_count': dailyWithdrawRequestCount,
    'monthly_withdraw_request_count': monthlyWithdrawRequestCount,
    'daily_withdraw_request_amount': dailyWithdrawRequestAmount,
    'monthly_withdraw_request_amount': monthlyWithdrawRequestAmount,
  };

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse(value.toString());
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return value == null ? null : double.tryParse(value.toString());
  }
}
