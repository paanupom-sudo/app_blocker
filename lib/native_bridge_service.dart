import 'package:flutter/services.dart';

class NativeBridgeService {
  static const MethodChannel _channel = MethodChannel('com.yourcompany.appblocker/channel');

  // ============================================================
  // বিদ্যমান মেথড (তোমার দেওয়া)
  // ============================================================
  
  static Future<void> requestUsagePermission() async {
    try {
      await _channel.invokeMethod('requestUsagePermission');
    } catch (e) {
      print("Failed: $e");
    }
  }

  static Future<void> requestAccessibilityPermission() async {
    try {
      await _channel.invokeMethod('requestAccessibilityPermission');
    } catch (e) {
      print("Failed: $e");
    }
  }

  static Future<bool> hasUsagePermission() async {
    try {
      return await _channel.invokeMethod('checkUsagePermission');
    } catch (_) {
      return false;
    }
  }

  static Future<void> setAppLimit(String packageName, int limitMs) async {
    try {
      await _channel.invokeMethod('setAppLimit', {
        'packageName': packageName,
        'limitMs': limitMs,
      });
    } catch (e) {
      print("Failed: $e");
    }
  }

  static Future<void> setSleepMode({
    required bool isEnabled,
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) async {
    try {
      await _channel.invokeMethod('setSleepMode', {
        'isEnabled': isEnabled,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
      });
    } catch (e) {
      print("Failed: $e");
    }
  }

  static Future<int> getUsageTime(String packageName) async {
    try {
      return await _channel.invokeMethod('getUsageTime', {'packageName': packageName});
    } catch (_) {
      return 0;
    }
  }

  static Future<List<Map<String, dynamic>>> getInstalledApps() async {
    try {
      final List<dynamic> apps = await _channel.invokeMethod('getInstalledApps');
      return apps.map((app) => Map<String, dynamic>.from(app)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<void> requestDeviceAdmin() async {
    try {
      await _channel.invokeMethod('requestDeviceAdmin');
    } catch (e) {
      print("Failed: $e");
    }
  }

  static Future<Map<String, Map<String, dynamic>>> getLockedApps() async {
    try {
      final Map<dynamic, dynamic>? locked = await _channel.invokeMethod('getLockedApps');
      if (locked == null) return {};
      return locked.map((key, value) {
        final Map<dynamic, dynamic> innerMap = value as Map<dynamic, dynamic>;
        return MapEntry(
          key.toString(),
          {
            'limitMs': innerMap['limitMs'] as int,
            'isLockedToday': innerMap['isLockedToday'] as bool,
          },
        );
      });
    } catch (e) {
      print("Error fetching locked apps: $e");
      return {};
    }
  }

  static Future<bool> createAppShortcut(String packageName, String appName) async {
    try {
      final bool result = await _channel.invokeMethod('createAppShortcut', {
        'packageName': packageName,
        'appName': appName,
      });
      return result;
    } catch (e) {
      print("Shortcut Error: $e");
      return false;
    }
  }

  // ============================================================
  // 🔥 NEW METHODS - Permission checks & requests
  // ============================================================

  /// Overlay Permission Check (SYSTEM_ALERT_WINDOW)
  static Future<bool> hasOverlayPermission() async {
    try {
      return await _channel.invokeMethod('hasOverlayPermission');
    } catch (_) {
      return false;
    }
  }

  /// Request Overlay Permission
  static Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      print("Failed: $e");
    }
  }

  /// Accessibility Service Check
  static Future<bool> isAccessibilityServiceEnabled() async {
    try {
      return await _channel.invokeMethod('isAccessibilityServiceEnabled');
    } catch (_) {
      return false;
    }
  }

  /// Request Accessibility Service (Settings খুলে)
  static Future<void> requestAccessibilityService() async {
    try {
      await _channel.invokeMethod('requestAccessibilityPermission');
    } catch (e) {
      print("Failed: $e");
    }
  }

  /// Device Admin Check
  static Future<bool> isDeviceAdmin() async {
    try {
      return await _channel.invokeMethod('isDeviceAdmin');
    } catch (_) {
      return false;
    }
  }

  /// Notification Access Check
  static Future<bool> hasNotificationAccess() async {
    try {
      return await _channel.invokeMethod('hasNotificationAccess');
    } catch (_) {
      return false;
    }
  }

  /// Request Notification Access (Settings খুলে)
  static Future<void> requestNotificationAccess() async {
    try {
      await _channel.invokeMethod('requestNotificationAccess');
    } catch (e) {
      print("Failed: $e");
    }
  }
}