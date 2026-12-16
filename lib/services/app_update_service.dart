import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'registry_service.dart';

class UpdateCheckResult {
  final bool required;
  final String currentVersion;
  final String latestVersion;
  final String storeUrl;

  const UpdateCheckResult({
    required this.required,
    required this.currentVersion,
    required this.latestVersion,
    required this.storeUrl,
  });
}

class AppUpdateService {
  static const String _defaultStoreUrl =
      'https://play.google.com/store/apps/details?id=in.techative.chative_app';

  static Future<String> getVersionLabel() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return 'AI CHATBOT v${info.version}';
    } catch (_) {
      return 'AI CHATBOT v1.0.0';
    }
  }

  /// Checks both Google Play Immediate Update and the server minimum build gate.
  static Future<UpdateCheckResult> checkForceUpdate() async {
    var currentVersion = '1.0.0';
    var currentBuild = 1;
    var latestVersion = '1.0.0';
    var storeUrl = _defaultStoreUrl;
    var required = false;

    try {
      final pkg = await PackageInfo.fromPlatform();
      currentVersion = pkg.version;
      currentBuild = int.tryParse(pkg.buildNumber) ?? 1;
    } catch (_) {}

    // 1. Play Store Immediate Update check (Android Play Store installs only)
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final playInfo = await InAppUpdate.checkForUpdate();
        final available =
            playInfo.updateAvailability == UpdateAvailability.updateAvailable ||
            playInfo.updateAvailability ==
                UpdateAvailability.developerTriggeredUpdateInProgress;
        if (available) {
          required = true;
          if (playInfo.immediateUpdateAllowed) {
            final res = await InAppUpdate.performImmediateUpdate();
            if (res == AppUpdateResult.success) {
              required = false;
            }
          }
        }
      } catch (_) {
        // Expected on local USB debug / sideloaded installs not from Play Store.
      }
    }

    // 2. Server-side minimum build check (blocks sideloaded or cached old builds)
    try {
      final res = await http
          .get(Uri.parse('${RegistryService.baseUrl}/api/version'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final minBuild = int.tryParse(data['min_build']?.toString() ?? '') ?? 1;
        latestVersion = data['latest_version']?.toString() ?? latestVersion;
        final rawStoreUrl = data['store_url']?.toString().trim() ?? '';
        if (rawStoreUrl.isNotEmpty) storeUrl = rawStoreUrl;
        if (currentBuild < minBuild) {
          required = true;
        }
      }
    } catch (_) {
      // If offline during version check, let login/chat handle network state cleanly.
    }

    return UpdateCheckResult(
      required: required,
      currentVersion: currentVersion,
      latestVersion: latestVersion,
      storeUrl: storeUrl,
    );
  }

  static Future<void> triggerUpdate(String storeUrl) async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final playInfo = await InAppUpdate.checkForUpdate();
        if (playInfo.updateAvailability == UpdateAvailability.updateAvailable &&
            playInfo.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
          return;
        }
      } catch (_) {}
    }

    final uri = Uri.tryParse(storeUrl) ?? Uri.parse(_defaultStoreUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
