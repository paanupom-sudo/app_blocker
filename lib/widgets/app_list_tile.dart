import 'package:flutter/material.dart';
import 'dart:typed_data';

class AppListTile extends StatelessWidget {
  final String appName;
  final String packageName;
  final Uint8List iconBytes;
  final String formattedUsageTime;
  final int usageMs;
  final int? limitMs; 
  final VoidCallback onSetLimit;
  final VoidCallback onAddShortcut;

  const AppListTile({
    super.key,
    required this.appName,
    required this.packageName,
    required this.iconBytes,
    required this.formattedUsageTime,
    required this.usageMs,
    required this.limitMs,
    required this.onSetLimit,
    required this.onAddShortcut,
  });

  @override
  Widget build(BuildContext context) {
    final bool isTimerSet = limitMs != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isTimerSet 
            ? const Color(0xFF121214).withOpacity(0.4)
            : const Color(0xFF18181B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isTimerSet ? Colors.redAccent.withOpacity(0.2) : Colors.white.withOpacity(0.04)
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            iconBytes,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.grey.shade800,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.android, color: Colors.white54, size: 22),
            ),
          ),
        ),
        title: Text(
          appName,
          style: TextStyle(
            color: isTimerSet ? Colors.white60 : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 13,
                color: isTimerSet ? Colors.grey : const Color(0xFF00E5FF),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  formattedUsageTime,
                  style: TextStyle(
                    color: isTimerSet || usageMs == 0 ? Colors.grey : const Color(0xFF00E5FF),
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // শর্টকাট তৈরির বাটন
            SizedBox(
              width: 32,
              height: 32,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.add_to_home_screen_rounded, color: Colors.white54, size: 20),
                tooltip: "ম্যাজিক শর্টকাট তৈরি করুন",
                onPressed: onAddShortcut,
              ),
            ),
            const SizedBox(width: 2),
            // লক বাটন / টাইমার ব্যাজ
            isTimerSet
                ? GestureDetector(
                    onTap: onSetLimit, 
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_rounded, color: Colors.redAccent, size: 12),
                          const SizedBox(width: 3),
                          Text(
                            "${limitMs! ~/ 60000}মি",
                            style: const TextStyle(
                              color: Colors.redAccent, 
                              fontSize: 10, 
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.add_alarm_rounded, color: Colors.white70, size: 20),
                      onPressed: onSetLimit,
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}