import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Android Manifest & Network Security Policy Verification', () {
    test('Main Android manifest declares android.permission.INTERNET for release builds', () {
      final mainManifestFile = File('android/app/src/main/AndroidManifest.xml');
      expect(
        mainManifestFile.existsSync(),
        isTrue,
        reason: 'android/app/src/main/AndroidManifest.xml must exist',
      );

      final content = mainManifestFile.readAsStringSync();
      expect(
        content.contains('<uses-permission android:name="android.permission.INTERNET"/>'),
        isTrue,
        reason: 'Main AndroidManifest.xml must explicitly declare INTERNET permission so release builds can connect to backend',
      );

      // Verify release/main manifest does NOT enable unrestricted cleartext traffic
      expect(
        content.contains('android:usesCleartextTraffic="true"'),
        isFalse,
        reason: 'Main AndroidManifest.xml must NOT enable cleartext traffic; production must enforce HTTPS',
      );
    });

    test('Debug Android manifest restricts cleartext traffic strictly to development builds', () {
      final debugManifestFile = File('android/app/src/debug/AndroidManifest.xml');
      expect(
        debugManifestFile.existsSync(),
        isTrue,
        reason: 'android/app/src/debug/AndroidManifest.xml must exist',
      );

      final content = debugManifestFile.readAsStringSync();
      expect(
        content.contains('<uses-permission android:name="android.permission.INTERNET"/>'),
        isTrue,
      );
      expect(
        content.contains('android:usesCleartextTraffic="true"'),
        isTrue,
        reason: 'Debug AndroidManifest.xml permits cleartext HTTP for local emulator (10.0.2.2:8000) development only',
      );
    });
  });

  group('iOS App Transport Security (ATS) Policy Verification', () {
    test('iOS Info.plist permits local networking while keeping strict HTTPS for production', () {
      final plistFile = File('ios/Runner/Info.plist');
      expect(
        plistFile.existsSync(),
        isTrue,
        reason: 'ios/Runner/Info.plist must exist',
      );

      final content = plistFile.readAsStringSync();

      // NSAppTransportSecurity exists
      expect(
        content.contains('<key>NSAppTransportSecurity</key>'),
        isTrue,
        reason: 'Info.plist must define NSAppTransportSecurity',
      );

      // NSAllowsLocalNetworking is true for local development
      expect(
        content.contains('<key>NSAllowsLocalNetworking</key>'),
        isTrue,
        reason: 'Info.plist must configure NSAllowsLocalNetworking for local emulator/simulator backend access',
      );

      // Must NOT contain NSAllowsArbitraryLoads = true
      expect(
        content.contains('<key>NSAllowsArbitraryLoads</key>'),
        isFalse,
        reason: 'Info.plist must NEVER specify NSAllowsArbitraryLoads=true; ATS HTTPS enforcement must remain intact',
      );
    });
  });
}
