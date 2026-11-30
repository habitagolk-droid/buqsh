import 'dart:convert';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get/get_connect/http/src/request/request.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:six_cash/data/api/api_checker.dart';
import 'package:six_cash/common/models/error_model.dart';
import 'package:six_cash/util/app_constants.dart';

class ApiClient extends GetxService {
  String appBaseUrl = AppConstants.baseUrl;
  final SharedPreferences sharedPreferences;
  final String noInternetMessage =
      'Connection to API server failed due to internet connection';
  final int timeoutInSeconds = 30;
  BaseDeviceInfo deiceInfo;
  final String uniqueId;
  String? token;
  Map<String, String>? _mainHeaders;

  ApiClient({
    required this.appBaseUrl,
    required this.sharedPreferences,
    required this.deiceInfo,
    required this.uniqueId,
  }) {
    token = sharedPreferences.getString(AppConstants.token);
    _mainHeaders = {
      'Content-Type': 'application/json; charset=UTF-8',
      'Authorization': 'Bearer $token',
    };

    _mainHeaders?['Accept'] = 'application/json';
    _mainHeaders?['Authorization'] = _authorizationValue(token);

    if (('${deiceInfo.data['isPhysicalDevice']}' == 'true') ||
        AppConstants.demo) {
      _mainHeaders!.addAll({
        'device-id': uniqueId,
        'os': GetPlatform.isAndroid ? 'android' : 'ios',
        'device-model': '${deiceInfo.data['brand']} ${deiceInfo.data['model']}',
      });
    }
  }

  void updateHeader(String token) {
    this.token = token;
    _mainHeaders = {
      'Content-Type': 'application/json; charset=UTF-8',
      'Authorization': 'Bearer $token',
    };

    _mainHeaders?['Accept'] = 'application/json';
    _mainHeaders?['Authorization'] = _authorizationValue(token);

    if (('${deiceInfo.data['isPhysicalDevice']}' == 'true') ||
        AppConstants.demo) {
      _mainHeaders!.addAll({
        'device-id': uniqueId,
        'os': GetPlatform.isAndroid ? 'android' : 'ios',
        'device-model':
            '${GetPlatform.isAndroid ? '${deiceInfo.data['brand']} ${deiceInfo.data['device-model']}' : ''} ${deiceInfo.data['model']}'
                .replaceAll(' null ', ' '),
      });
    }
  }

  String _authorizationValue(String? value) {
    final normalizedToken = value?.trim() ?? '';
    if (normalizedToken.isEmpty) return '';
    return normalizedToken.startsWith('Bearer ')
        ? normalizedToken
        : 'Bearer $normalizedToken';
  }

  bool get supportsOfflineMode =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get isOfflineSession =>
      supportsOfflineMode &&
      (sharedPreferences.getBool(AppConstants.offlineSession) ?? false);

  Future<void> setOfflineSession(bool enabled) async {
    await sharedPreferences.setBool(
      AppConstants.offlineSession,
      enabled && supportsOfflineMode,
    );
  }

  Future<bool> isApiServerReachable() async {
    try {
      await http
          .head(Uri.parse(appBaseUrl))
          .timeout(const Duration(seconds: 4));
      return true;
    } catch (_) {
      return false;
    }
  }

  void clearAuthToken() {
    token = null;
    _mainHeaders?['Authorization'] = '';
  }

  Response _offlineSessionResponse() => Response(
    statusCode: 423,
    statusText: 'offline_session_read_only'.tr,
  );

  Map<String, String> _requestHeaders([Map<String, String>? headers]) {
    final requestHeaders = Map<String, String>.from(_mainHeaders ?? {});
    if (headers != null) {
      requestHeaders.addAll(headers);
    }
    requestHeaders['Accept'] = 'application/json';
    return requestHeaders;
  }

  Future<Response> getData(
    String uri, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool sensitive = false,
  }) async {
    // Offline sessions must never contact the backend; repositories should
    // serve any available synchronized snapshot from local storage instead.
    if (isOfflineSession) return _offlineSessionResponse();
    if (await ApiChecker.isVpnActive()) {
      return const Response(statusCode: -1, statusText: 'you are using vpn');
    } else {
      try {
        final requestHeaders = _requestHeaders(headers);
        debugPrint('====> API Call: $uri');
        http.Response response = await http
            .get(Uri.parse(appBaseUrl + uri), headers: requestHeaders)
            .timeout(Duration(seconds: timeoutInSeconds));
        return handleResponse(response, uri, sensitive: sensitive);
      } catch (e) {
        return Response(statusCode: 1, statusText: noInternetMessage);
      }
    }
  }

  Future<Response> postData(
    String uri,
    dynamic body, {
    Map<String, String>? headers,
    bool sensitive = false,
  }) async {
    if (isOfflineSession) return _offlineSessionResponse();
    if (await ApiChecker.isVpnActive()) {
      return const Response(statusCode: -1, statusText: 'you are using vpn');
    }
    {
      try {
        debugPrint('====> GetX Call: $uri');
        if (kDebugMode && !sensitive) {
          debugPrint('====> GetX Body: $body');
        }

        final requestHeaders = _requestHeaders(headers);

        http.Response response0 = await http
            .post(
              Uri.parse(appBaseUrl + uri),
              body: jsonEncode(body),
              headers: requestHeaders,
            )
            .timeout(Duration(seconds: timeoutInSeconds));
        Response response = handleResponse(
          response0,
          uri,
          sensitive: sensitive,
        );
        return response;
      } catch (e) {
        return Response(statusCode: 1, statusText: noInternetMessage);
      }
    }
  }

  Future<Response> postMultipartData(
    String uri,
    Map<String, String> body,
    List<MultipartBody>? multipartBody, {
    Map<String, String>? headers,
  }) async {
    if (isOfflineSession) return _offlineSessionResponse();
    if (await ApiChecker.isVpnActive()) {
      return const Response(statusCode: -1, statusText: 'you are using vpn');
    }
    {
      try {
        debugPrint('====> API Call: $uri');
        final multipartItems = multipartBody ?? const <MultipartBody>[];
        if (kDebugMode) {
          debugPrint(
            '====> API Body: $body with ${multipartItems.length} image ',
          );
        }
        http.MultipartRequest request = http.MultipartRequest(
          'POST',
          Uri.parse(appBaseUrl + uri),
        );
        request.headers.addAll(_requestHeaders(headers));
        for (MultipartBody multipart in multipartItems) {
          if (multipart.file != null) {
            if (kIsWeb) {
              Uint8List list = await multipart.file!.readAsBytes();
              http.MultipartFile part = http.MultipartFile(
                multipart.key,
                multipart.file!.readAsBytes().asStream(),
                list.length,
                filename: multipart.file!.path,
              );
              request.files.add(part);
            } else {
              File file = File(multipart.file!.path);
              request.files.add(
                http.MultipartFile(
                  multipart.key,
                  file.readAsBytes().asStream(),
                  file.lengthSync(),
                  filename: file.path.split('/').last,
                ),
              );
            }
          }
        }
        request.fields.addAll(body);
        http.Response response0 = await http.Response.fromStream(
          await request.send(),
        );
        Response response = handleResponse(response0, uri);

        debugPrint('====> API Response: [${response.statusCode}] $uri');

        return response;
      } catch (e) {
        return Response(statusCode: 1, statusText: noInternetMessage);
      }
    }
  }

  Future<Response> putData(
    String uri,
    dynamic body, {
    Map<String, dynamic>? query,
    String? contentType,
    Map<String, String>? headers,
    Function(dynamic)? decoder,
    Function(double)? uploadProgress,
  }) async {
    if (isOfflineSession) return _offlineSessionResponse();
    if (await ApiChecker.isVpnActive()) {
      return const Response(statusCode: -1, statusText: 'you are using vpn');
    }
    {
      try {
        debugPrint('====> GetX Call: $uri');
        if (kDebugMode) {
          debugPrint('====> GetX Body: $body');
        }

        http.Response response0 = await http
            .put(
              Uri.parse(appBaseUrl + uri),
              body: jsonEncode(body),
              headers: _requestHeaders(headers),
            )
            .timeout(Duration(seconds: timeoutInSeconds));
        Response response = handleResponse(response0, uri);

        debugPrint('====> API Response: [${response.statusCode}] $uri');

        return response;
      } catch (e) {
        return Response(statusCode: 1, statusText: noInternetMessage);
      }
    }
  }

  Future<Response> putMultipartData(
    String uri,
    Map<String, String> body,
    List<MultipartBody> multipartBody, {
    Map<String, String>? headers,
  }) async {
    if (isOfflineSession) return _offlineSessionResponse();
    if (await ApiChecker.isVpnActive()) {
      return const Response(statusCode: -1, statusText: 'you are using vpn');
    }
    {
      try {
        debugPrint('====> API Call: $uri');
        if (kDebugMode) {
          debugPrint('====> API Body: $body');
        }

        http.MultipartRequest request = http.MultipartRequest(
          'PUT',
          Uri.parse(appBaseUrl + uri),
        );
        request.headers.addAll(_requestHeaders(headers));
        for (MultipartBody multipart in multipartBody) {
          if (multipart.file != null) {
            if (kIsWeb) {
              Uint8List list = await multipart.file!.readAsBytes();
              http.MultipartFile part = http.MultipartFile(
                multipart.key,
                multipart.file!.readAsBytes().asStream(),
                list.length,
                filename: multipart.file!.path,
              );
              request.files.add(part);
            } else {
              File file = File(multipart.file!.path);
              request.files.add(
                http.MultipartFile(
                  multipart.key,
                  file.readAsBytes().asStream(),
                  file.lengthSync(),
                  filename: file.path.split('/').last,
                ),
              );
            }
          }
        }
        request.fields.addAll(body);
        http.Response response0 = await http.Response.fromStream(
          await request.send(),
        );
        Response response = handleResponse(response0, uri);

        debugPrint('====> API Response: [${response.statusCode}] $uri');

        return response;
      } catch (e) {
        return Response(statusCode: 1, statusText: noInternetMessage);
      }
    }
  }

  Future<Response> deleteData(
    String uri, {
    Map<String, String>? headers,
  }) async {
    if (isOfflineSession) return _offlineSessionResponse();
    if (await ApiChecker.isVpnActive()) {
      return const Response(statusCode: -1, statusText: 'you are using vpn');
    }
    {
      try {
        debugPrint('====> API Call: $uri');
        http.Response response = await http
            .delete(
              Uri.parse(appBaseUrl + uri),
              headers: _requestHeaders(headers),
            )
            .timeout(Duration(seconds: timeoutInSeconds));
        return handleResponse(response, uri);
      } catch (e) {
        return Response(statusCode: 1, statusText: noInternetMessage);
      }
    }
  }

  Response handleResponse(
    http.Response response,
    String uri, {
    bool sensitive = false,
  }) {
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } catch (e) {
      if (kDebugMode && !sensitive) {
        debugPrint('Failed to decode API response for $uri: $e');
      }
    }
    Response response0 = Response(
      body: body ?? response.body,
      bodyString: response.body.toString(),
      request: Request(
        headers: response.request!.headers,
        method: response.request!.method,
        url: response.request!.url,
      ),
      headers: response.headers,
      statusCode: response.statusCode,
      statusText: response.reasonPhrase,
    );
    if (response0.statusCode != 200 &&
        response0.body != null &&
        response0.body is! String) {
      if (response0.body.toString().startsWith('{errors: [{code:')) {
        ErrorResponseModel errorResponse = ErrorResponseModel.fromJson(
          response0.body,
        );
        response0 = Response(
          statusCode: response0.statusCode,
          body: response0.body,
          statusText: errorResponse.errors![0].message,
        );
      } else if (response0.body.toString().startsWith('{message')) {
        response0 = Response(
          statusCode: response0.statusCode,
          body: response0.body,
          statusText: response0.body['message'],
        );
      }
    } else if (response0.statusCode != 200 && response0.body == null) {
      response0 = Response(statusCode: 0, statusText: noInternetMessage);
    }
    debugPrint('====> API Response: [${response0.statusCode}] $uri');
    return response0;
  }
}

class MultipartBody {
  String key;
  File? file;

  MultipartBody(this.key, this.file);
}
