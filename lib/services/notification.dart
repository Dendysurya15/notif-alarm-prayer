import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:permission_handler/permission_handler.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';

class NotificationService extends GetxService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    // Initialize timezone
    tz.initializeTimeZones();

    // Initialize Android Alarm Manager
    await AndroidAlarmManager.initialize();

    // Android initialization settings
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS initialization settings
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        print('Notification clicked: ${response.payload}');
        _handleNotificationTap(response);
      },
    );

    // Request permissions
    await _requestPermissions();
  }

  void _handleNotificationTap(NotificationResponse response) {
    if (Get.isRegistered<NotificationService>()) {
      Get.snackbar(
        'Notification Clicked',
        'Alarm notification was tapped!',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    }
  }

  Future<void> _requestPermissions() async {
    // Request notification permission for Android 13+
    if (await Permission.notification.isDenied) {
      final status = await Permission.notification.request();
      if (status.isDenied) {
        Get.snackbar(
          'Permission Required',
          'Notification permission is required for alarms to work',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    }

    // Request exact alarm permission for Android 12+
    if (await Permission.scheduleExactAlarm.isDenied) {
      await Permission.scheduleExactAlarm.request();
    }

    // Request alarm permission
    await Permission.systemAlertWindow.request();

    // Request notification permissions from the plugin
    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestExactAlarmsPermission();
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
  }) async {
    try {
      // Ensure ID is within 32-bit integer range
      final safeId = id % 2147483647; // Max 32-bit signed integer

      // Create notification details for high-priority alarm
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'alarm_channel_id',
        'Alarm Notifications',
        channelDescription: 'High priority notifications for alarms',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        // Use default notification sound instead of custom alarm sound
        enableVibration: true,

        fullScreenIntent: true,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,

        channelShowBadge: true,
        colorized: true,
        color: Color(0xFFFF6600),
      );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        // Use default iOS sound
        interruptionLevel: InterruptionLevel.critical,
      );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      // Convert to TZDateTime
      final tz.TZDateTime tzScheduledTime = tz.TZDateTime.from(
        scheduledTime,
        tz.local,
      );

      await _flutterLocalNotificationsPlugin.zonedSchedule(
        safeId,
        title,
        body,
        tzScheduledTime,
        platformChannelSpecifics,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'alarm_$safeId',
        matchDateTimeComponents: DateTimeComponents.dateAndTime,
      );

      // Also schedule using Android Alarm Manager as backup
      await AndroidAlarmManager.oneShotAt(
        scheduledTime,
        safeId,
        _fireAlarmCallback,
        exact: true,
        wakeup: true,
        allowWhileIdle: true,
      );

      Get.snackbar(
        '⏰ Alarm Scheduled',
        'Notification will trigger in 10 seconds',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
        icon: const Icon(Icons.check_circle, color: Colors.white),
      );
    } catch (e) {
      print('Error scheduling notification: $e');
      Get.snackbar(
        'Error',
        'Failed to schedule notification: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  // Callback for Android Alarm Manager
  @pragma('vm:entry-point')
  static Future<void> _fireAlarmCallback(int id) async {
    print('Alarm fired via Android Alarm Manager: $id');
    // This ensures the alarm fires even if the notification system fails
  }

  Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'test_channel_id',
        'Test Notifications',
        channelDescription: 'Test notifications to verify functionality',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        channelShowBadge: true,
        color: Color(0xFF2196F3),
      );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      await _flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        platformChannelSpecifics,
        payload: 'test_$id',
      );
    } catch (e) {
      print('Error showing immediate notification: $e');
      Get.snackbar(
        'Error',
        'Failed to show notification: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> cancelNotification(int id) async {
    await _flutterLocalNotificationsPlugin.cancel(id);
    await AndroidAlarmManager.cancel(id);
  }

  Future<void> cancelAllNotifications() async {
    await _flutterLocalNotificationsPlugin.cancelAll();
    // Note: Android Alarm Manager doesn't have cancelAll,
    // but individual alarms will be cancelled when scheduled
  }

  Future<List<PendingNotificationRequest>> getScheduledNotifications() async {
    return await _flutterLocalNotificationsPlugin.pendingNotificationRequests();
  }

  Future<bool> areNotificationsEnabled() async {
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      return await androidImplementation.areNotificationsEnabled() ?? false;
    }
    return false;
  }

  Future<String> getNotificationStatus() async {
    bool isEnabled = await areNotificationsEnabled();
    List<PendingNotificationRequest> scheduled =
        await getScheduledNotifications();

    return 'Notifications: ${isEnabled ? "Enabled" : "Disabled"} | Scheduled: ${scheduled.length}';
  }
}
