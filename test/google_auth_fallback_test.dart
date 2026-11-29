import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/services/auth_service.dart';

void main() {
  test(
      'Google setup errors offer browser OAuth without treating cancellation as failure',
      () {
    expect(
        AuthService.shouldUseBrowserForGoogleError(PlatformException(
            code: 'sign_in_failed',
            message: 'com.google.android.gms.common.api.ApiException: 10:')),
        isTrue);
    expect(
        AuthService.shouldUseBrowserForGoogleError(PlatformException(
            code: 'sign_in_failed', message: 'DEVELOPER_ERROR')),
        isTrue);
    expect(
        AuthService.shouldUseBrowserForGoogleError(PlatformException(
            code: 'sign_in_failed', message: 'ApiException: 12501: canceled')),
        isFalse);
    expect(
        AuthService.shouldUseBrowserForGoogleError(PlatformException(
            code: 'sign_in_failed', message: 'ApiException: 100:')),
        isFalse);
    expect(
        AuthService.shouldUseBrowserForGoogleError(PlatformException(
            code: 'network_error', message: 'ApiException: 7:')),
        isFalse);
  });
}
