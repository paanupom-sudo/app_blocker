import 'package:flutter/material.dart';
import 'dart:ui';
import 'dart:typed_data';
import 'dart:async';
import '../native_bridge_service.dart';
import '../widgets/donut_chart.dart';
import '../widgets/sleep_mode_card.dart';
import '../widgets/app_list_tile.dart';

class CombinedDashboardScreen extends StatefulWidget {
  const CombinedDashboardScreen({super.key});

  @override
  State<CombinedDashboardScreen> createState() =>
      _CombinedDashboardScreenState();
}

class _CombinedDashboardScreenState extends State<CombinedDashboardScreen> {
  List<Map<String, dynamic>> _installedApps = [];
  bool _isLoading = true;
  Timer? _autoRefreshTimer;

  int _totalUsageMs = 0;
  List<ChartData> _chartData = [];

  final Map<String, int> _lockedApps = {};
  final Set<String> _appsLockedToday = {};

  bool _isSleepModeActive = false;
  TimeOfDay _sleepStartTime = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _sleepEndTime = const TimeOfDay(hour: 7, minute: 0);

  final List<Color> _chartColors = [
    const Color(0xFF00E5FF),
    const Color(0xFFFF4C4C),
    const Color(0xFFFFD700),
    const Color(0xFF00FF7F),
    const Color(0xFFA142F4),
  ];

  // --- অ্যাপের জন্য প্রয়োজনীয় Permission লিস্ট ---
  final List<Map<String, dynamic>> _requiredPermissions = [
    {
      'name': 'Usage Access',
      'key': 'PACKAGE_USAGE_STATS',
      'icon': Icons.bar_chart_rounded,
      'description': 'অ্যাপ ব্যবহারের সময় ট্র্যাক করতে প্রয়োজন',
    },
    {
      'name': 'Overlay Permission',
      'key': 'SYSTEM_ALERT_WINDOW',
      'icon': Icons.picture_in_picture_alt_rounded,
      'description': 'অ্যাপ লক স্ক্রিন ওভারলে দেখানোর জন্য প্রয়োজন',
    },
    {
      'name': 'Accessibility Service',
      'key': 'BIND_ACCESSIBILITY_SERVICE',
      'icon': Icons.accessibility_new_rounded,
      'description': 'অ্যাপ ব্লক এবং মনিটর করার জন্য প্রয়োজন',
    },
    {
      'name': 'Device Admin',
      'key': 'BIND_DEVICE_ADMIN',
      'icon': Icons.security_rounded,
      'description': 'Strict Mode-এর জন্য প্রয়োজন (অপশনাল)',
    },
    {
      'name': 'Notification Access',
      'key': 'BIND_NOTIFICATION_LISTENER_SERVICE',
      'icon': Icons.notifications_active_rounded,
      'description': 'নোটিফিকেশন মনিটর করার জন্য প্রয়োজন (অপশনাল)',
    },
  ];

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndLoad();

    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 60), (timer) {
      if (mounted && !_isLoading && _installedApps.isNotEmpty) {
        _updateUsageDataSilently();
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkPermissionsAndLoad() async {
    bool hasUsagePerm = await NativeBridgeService.hasUsagePermission();
    if (!hasUsagePerm) {
      await NativeBridgeService.requestUsagePermission();
    }
    await _loadDashboardData();
  }

  // --- Permission Scan করার মেথড ---
  Future<List<Map<String, dynamic>>> _scanPermissions() async {
    List<Map<String, dynamic>> permissionStatuses = [];

    for (var perm in _requiredPermissions) {
      bool isGranted = false;

      switch (perm['key']) {
        case 'PACKAGE_USAGE_STATS':
          isGranted = await NativeBridgeService.hasUsagePermission();
          break;
        case 'SYSTEM_ALERT_WINDOW':
          isGranted = await NativeBridgeService.hasOverlayPermission();
          break;
        case 'BIND_ACCESSIBILITY_SERVICE':
          isGranted = await NativeBridgeService.isAccessibilityServiceEnabled();
          break;
        case 'BIND_DEVICE_ADMIN':
          isGranted = await NativeBridgeService.isDeviceAdmin();
          break;
        case 'BIND_NOTIFICATION_LISTENER_SERVICE':
          isGranted = await NativeBridgeService.hasNotificationAccess();
          break;
        default:
          isGranted = false;
      }

      permissionStatuses.add({
        'name': perm['name'],
        'key': perm['key'],
        'icon': perm['icon'],
        'description': perm['description'],
        'isGranted': isGranted,
      });
    }

    return permissionStatuses;
  }

  // --- Permission Settings Dialog দেখানোর মেথড ---
  void _showPermissionSettingsDialog() async {
    final List<Map<String, dynamic>> permissions = await _scanPermissions();

    if (!mounted) return;

    final int grantedCount = permissions.where((p) => p['isGranted'] == true).length;
    final int totalCount = permissions.length;

    showDialog(
      context: context,
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: AlertDialog(
            backgroundColor: const Color(0xFF18181B).withOpacity(0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withOpacity(0.08)),
            ),
            titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: grantedCount == totalCount
                        ? Colors.green.withOpacity(0.15)
                        : Colors.orange.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    grantedCount == totalCount
                        ? Icons.shield_rounded
                        : Icons.shield_outlined,
                    color: grantedCount == totalCount
                        ? Colors.greenAccent
                        : Colors.orangeAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Permission Status",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "$grantedCount / $totalCount granted",
                        style: TextStyle(
                          color: grantedCount == totalCount
                              ? Colors.greenAccent
                              : Colors.orangeAccent,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: permissions.length,
                separatorBuilder: (_, __) => const Divider(
                  color: Colors.white10,
                  height: 1,
                ),
                itemBuilder: (context, index) {
                  final perm = permissions[index];
                  final bool isGranted = perm['isGranted'] as bool;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isGranted
                                ? Colors.green.withOpacity(0.1)
                                : Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            perm['icon'] as IconData,
                            color: isGranted ? Colors.greenAccent : Colors.redAccent,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                perm['name'] as String,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                perm['description'] as String,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.45),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isGranted
                                ? Colors.green.withOpacity(0.15)
                                : Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isGranted ? "Granted" : "Missing",
                            style: TextStyle(
                              color: isGranted ? Colors.greenAccent : Colors.redAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            actions: [
              // --- Missing permission থাকলে Request করার বাটন ---
              if (grantedCount < totalCount)
                TextButton.icon(
                  onPressed: () async {
                    // একে একে missing permission গুলোর জন্য request পাঠাবে
                    for (var perm in permissions) {
                      if (perm['isGranted'] == false) {
                        switch (perm['key']) {
                          case 'PACKAGE_USAGE_STATS':
                            await NativeBridgeService.requestUsagePermission();
                            break;
                          case 'SYSTEM_ALERT_WINDOW':
                            await NativeBridgeService.requestOverlayPermission();
                            break;
                          case 'BIND_ACCESSIBILITY_SERVICE':
                            await NativeBridgeService.requestAccessibilityService();
                            break;
                          case 'BIND_DEVICE_ADMIN':
                            await NativeBridgeService.requestDeviceAdmin();
                            break;
                          case 'BIND_NOTIFICATION_LISTENER_SERVICE':
                            await NativeBridgeService.requestNotificationAccess();
                            break;
                        }
                      }
                    }

                    if (context.mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Permission requests sent! অনুগ্রহ করে Settings থেকে অনুমতি দিন।',
                          ),
                          backgroundColor: Colors.cyan.shade800,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.touch_app_rounded, size: 18),
                  label: const Text(
                    "Missing Permissions দিন",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF00E5FF),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded,
                          color: Colors.greenAccent, size: 18),
                      SizedBox(width: 6),
                      Text(
                        "সব Permission দেওয়া আছে ✅",
                        style: TextStyle(
                          color: Colors.greenAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "Close",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);

    final apps = await NativeBridgeService.getInstalledApps();
    final lockedAppMap = await NativeBridgeService.getLockedApps();

    int totalMs = 0;
    List<Map<String, dynamic>> allAppsWithTime = [];

    final futures = apps.map((app) async {
      final int timeMs = await NativeBridgeService.getUsageTime(
        app['packageName'],
      );
      final mutableApp = Map<String, dynamic>.from(app);
      mutableApp['usageTimeMs'] = timeMs;

      totalMs += timeMs;
      allAppsWithTime.add(mutableApp);
    });

    await Future.wait(futures);

    allAppsWithTime.sort(
      (a, b) => (b['usageTimeMs'] as int).compareTo(a['usageTimeMs'] as int),
    );

    List<Map<String, dynamic>> usedAppsOnly = allAppsWithTime
        .where((app) => (app['usageTimeMs'] as int) > 0)
        .toList();
    List<ChartData> chartSegments = [];
    int otherMs = 0;

    for (int i = 0; i < usedAppsOnly.length; i++) {
      if (i < 4) {
        chartSegments.add(
          ChartData(
            appName: usedAppsOnly[i]['appName'],
            usageMs: usedAppsOnly[i]['usageTimeMs'],
            color: _chartColors[i],
          ),
        );
      } else {
        otherMs += usedAppsOnly[i]['usageTimeMs'] as int;
      }
    }

    if (otherMs > 0) {
      chartSegments.add(
        ChartData(
          appName: "অন্যান্য",
          usageMs: otherMs,
          color: _chartColors[4],
        ),
      );
    }

    if (mounted) {
      setState(() {
        _totalUsageMs = totalMs;
        _chartData = chartSegments;
        _installedApps = allAppsWithTime;

        _lockedApps.clear();
        _appsLockedToday.clear();

        lockedAppMap.forEach((packageName, data) {
          _lockedApps[packageName] = data['limitMs'] as int;
          if (data['isLockedToday'] == true) {
            _appsLockedToday.add(packageName);
          }
        });

        _isLoading = false;
      });
    }
  }

  Future<void> _updateUsageDataSilently() async {
    int totalMs = 0;

    final futures = _installedApps.map((app) async {
      final int timeMs = await NativeBridgeService.getUsageTime(
        app['packageName'],
      );
      return {'app': app, 'timeMs': timeMs};
    });

    final results = await Future.wait(futures);

    for (var result in results) {
      final app = result['app'] as Map<String, dynamic>;
      final timeMs = result['timeMs'] as int;
      app['usageTimeMs'] = timeMs;
      totalMs += timeMs;
    }

    _installedApps.sort(
      (a, b) => (b['usageTimeMs'] as int).compareTo(a['usageTimeMs'] as int),
    );

    List<Map<String, dynamic>> usedAppsOnly = _installedApps
        .where((app) => (app['usageTimeMs'] as int) > 0)
        .toList();
    List<ChartData> chartSegments = [];
    int otherMs = 0;

    for (int i = 0; i < usedAppsOnly.length; i++) {
      if (i < 4) {
        chartSegments.add(
          ChartData(
            appName: usedAppsOnly[i]['appName'],
            usageMs: usedAppsOnly[i]['usageTimeMs'],
            color: _chartColors[i],
          ),
        );
      } else {
        otherMs += usedAppsOnly[i]['usageTimeMs'] as int;
      }
    }

    if (otherMs > 0) {
      chartSegments.add(
        ChartData(
          appName: "অন্যান্য",
          usageMs: otherMs,
          color: _chartColors[4],
        ),
      );
    }

    if (mounted) {
      setState(() {
        _totalUsageMs = totalMs;
        _chartData = chartSegments;
      });
    }
  }

  String _formatUsageTime(int ms) {
    if (ms <= 0) return "আজ ব্যবহার করা হয়নি";
    int minutes = (ms / (1000 * 60)).floor();
    int hours = (minutes / 60).floor();
    int remainingMinutes = minutes % 60;

    if (hours > 0) {
      return "$hours ঘণ্টা $remainingMinutes মিনিট";
    }
    return "$minutes মিনিট";
  }

  void _updateNativeSleepMode() {
    NativeBridgeService.setSleepMode(
      isEnabled: _isSleepModeActive,
      startHour: _sleepStartTime.hour,
      startMinute: _sleepStartTime.minute,
      endHour: _sleepEndTime.hour,
      endMinute: _sleepEndTime.minute,
    );
  }

Future<void> _selectTime(BuildContext context, bool isStart) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _sleepStartTime : _sleepEndTime,
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF00E5FF),
              onPrimary: Colors.black,
              surface: Color(0xFF18181B),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _sleepStartTime = picked;
        } else {
          _sleepEndTime = picked;
        }
      });
      _updateNativeSleepMode();
    }
  }

  void _showSetLimitDialog(String appName, String packageName) {
    if (_appsLockedToday.contains(packageName)) {
      showDialog(
        context: context,
        builder: (context) {
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: AlertDialog(
              backgroundColor: const Color(0xFF18181B).withOpacity(0.95),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: Colors.white.withOpacity(0.08)),
              ),
              title: const Row(
                children: [
                  Icon(Icons.lock_clock_rounded, color: Color(0xFFFF4C4C)),
                  SizedBox(width: 8),
                  Text(
                    "Strict Mode: Locked! 🛑",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              content: const Text(
                "আপনি এই অ্যাপের লক টাইমারটি আজকেই সেট করেছেন। Strict Mode-এর নিয়ম অনুযায়ী, আজকে রাত ১২টা বাজার আগে এই লকটি আর পরিবর্তন বা আনলক করতে পারবেন না। আগামীকাল আবার স্বাভাবিকভাবে পরিবর্তন করতে পারবেন। Go focus on your work!",
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    "ঠিক আছে",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        },
      );
      return;
    }

    final bool isAlreadyLocked = _lockedApps.containsKey(packageName);
    final String existingMins = isAlreadyLocked
        ? (_lockedApps[packageName]! ~/ 60000).toString()
        : "";

    final TextEditingController controller = TextEditingController(
      text: existingMins,
    );

    showDialog(
      context: context,
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: AlertDialog(
            backgroundColor: const Color(0xFF18181B).withOpacity(0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withOpacity(0.08)),
            ),
            title: Text(
              isAlreadyLocked
                  ? "$appName-এর লিমিট পরিবর্তন"
                  : "$appName-এর লিমিট",
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white, fontSize: 18),
              decoration: InputDecoration(
                hintText: "দৈনিক সময়সীমা (মিনিট)",
                hintStyle: TextStyle(
                  color: Colors.white.withOpacity(0.3),
                  fontSize: 15,
                ),
                filled: true,
                fillColor: Colors.black.withOpacity(0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF00E5FF),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            actions: [
              if (isAlreadyLocked)
                TextButton(
                  onPressed: () async {
                    await NativeBridgeService.setAppLimit(packageName, 0);
                    setState(() {
                      _lockedApps.remove(packageName);
                    });
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text(
                    "আনলক করুন",
                    style: TextStyle(color: Colors.redAccent),
                  ),
                )
              else
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    "বাতিল",
                    style: TextStyle(color: Colors.white.withOpacity(0.6)),
                  ),
                ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                onPressed: () async {
                  final int? minutes = int.tryParse(controller.text);
                  if (minutes != null && minutes > 0) {
                    final int limitMs = minutes * 60 * 1000;

                    await NativeBridgeService.setAppLimit(packageName, limitMs);

                    setState(() {
                      _lockedApps[packageName] = limitMs;
                      _appsLockedToday.add(packageName);
                    });

                    if (context.mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '$appName-এ $minutes মিনিটের লক কার্যকর করা হয়েছে! আজকে আর পরিবর্তন করা যাবে না।',
                          ),
                          backgroundColor: Colors.cyan.shade800,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                },
                child: Text(
                  isAlreadyLocked ? "আপডেট করুন" : "লক সেট করুন",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- 🎯 App Bar build section (যেখানে Settings আইকন যোগ করেছি) ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          "DIGITAL WELLBEING",
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            fontSize: 18,
          ),
        ),
        actions: [
          // 🔧 Settings/Permission Scan আইকন — নতুন যোগ করা
          IconButton(
            tooltip: 'Permissions Scan',
            icon: const Icon(Icons.settings_rounded, color: Colors.white70),
            onPressed: _showPermissionSettingsDialog,
          ),
          // 🛡️ Strict Mode আইকন (আগের মতই)
          IconButton(
            tooltip: 'Strict Mode',
            icon: const Icon(Icons.security, color: Color(0xFFFF4C4C)),
            onPressed: () async {
              await NativeBridgeService.requestDeviceAdmin();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      'Strict Mode Activated! App protected.',
                    ),
                    backgroundColor: Colors.redAccent.shade700,
                  ),
                );
              }
            },
          ),
          // 🔄 Refresh আইকন (আগের মতই)
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            onPressed: () => _loadDashboardData(),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00E5FF)),
            )
          : SafeArea(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: _installedApps.length + 2,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      child: Center(
                        child: SizedBox(
                          width: 220,
                          height: 220,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(220, 220),
                                painter: DonutChartPainter(
                                  data: _chartData,
                                  totalMs: _totalUsageMs > 0
                                      ? _totalUsageMs
                                      : 1,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    "আজকের মোট ব্যবহার",
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _formatUsageTime(_totalUsageMs).replaceAll(
                                      "আজ ব্যবহার করা হয়নি",
                                      "০ মিনিট",
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  if (index == 1) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: SleepModeCard(
                        isActive: _isSleepModeActive,
                        startTime: _sleepStartTime,
                        endTime: _sleepEndTime,
                        onToggle: (val) {
                          setState(() {
                            _isSleepModeActive = val;
                          });
                          _updateNativeSleepMode();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                val
                                    ? 'স্লিপ মোড অ্যাক্টিভ করা হয়েছে 🌙'
                                    : 'স্লিপ মোড বন্ধ করা হয়েছে',
                              ),
                              backgroundColor: val
                                  ? Colors.cyan.shade800
                                  : Colors.grey.shade800,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        onTimeSelect: (isStart) =>
                            _selectTime(context, isStart),
                      ),
                    );
                  }

                  final app = _installedApps[index - 2];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: AppListTile(
                      key: ValueKey(app['packageName']),
                      appName: app['appName'],
                      packageName: app['packageName'],
                      iconBytes: app['icon'] as Uint8List,
                      usageMs: app['usageTimeMs'] as int,
                      formattedUsageTime: _formatUsageTime(
                        app['usageTimeMs'] as int,
                      ),
                      limitMs: _lockedApps[app['packageName']],
                      onSetLimit: () => _showSetLimitDialog(
                        app['appName'],
                        app['packageName'],
                      ),
                      onAddShortcut: () async {
                        bool success =
                            await NativeBridgeService.createAppShortcut(
                              app['packageName'],
                              app['appName'],
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                success
                                    ? "হোম স্ক্রিনে ম্যাজিক শর্টকাট যোগ করা হয়েছে! ✨"
                                    : "শর্টকাট তৈরি করা সম্ভব হয়নি।",
                              ),
                              backgroundColor: success
                                  ? Colors.green.shade800
                                  : Colors.red.shade800,
                            ),
                          );
                        }
                      },
                    ),
                  );
                },
              ),
            ),
    );
  }
}