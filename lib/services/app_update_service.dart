import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';

/// Prompts users on an older version to update, using Google Play's
/// in-app updates.
///
/// - Normal releases: a flexible update. The new version downloads in the
///   background while the app stays usable, then a snackbar offers a restart.
/// - Critical releases: set "in-app update priority" to 4 or 5 when rolling
///   out in Play Console and users get a full-screen update they must accept.
///
/// Only works for installs from the Play Store, so it does nothing in debug
/// builds, sideloaded APKs or on iOS.
class AppUpdateService {
  AppUpdateService._();

  static bool _checked = false;

  /// Priority (0-5, set per release in Play Console) at which the update
  /// becomes mandatory.
  static const int _forcedUpdatePriority = 4;

  static Future<void> checkForUpdate(BuildContext context) async {
    if (_checked || kDebugMode || !Platform.isAndroid) return;
    _checked = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return;
      }

      if (info.updatePriority >= _forcedUpdatePriority &&
          info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }

      if (info.flexibleUpdateAllowed) {
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result != AppUpdateResult.success || !context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('A new version of FindMyTutor is ready.'),
            duration: const Duration(days: 1),
            action: SnackBarAction(
              label: 'Restart',
              onPressed: InAppUpdate.completeFlexibleUpdate,
            ),
          ),
        );
      }
    } catch (e) {
      // Not installed from Play, no network, etc. Never block the app.
      debugPrint('In-app update check skipped: $e');
    }
  }
}
