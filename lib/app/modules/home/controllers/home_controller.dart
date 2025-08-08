import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:notified_alarm/services/notification.dart';

class HomeController extends GetxController {
  final NotificationService _notificationService =
      Get.find<NotificationService>();

  RxBool isScheduling = false.obs;
  RxString lastScheduledTime = ''.obs;
  RxString notificationStatus = 'Checking...'.obs;

  @override
  void onInit() {
    super.onInit();
    _updateNotificationStatus();
  }

  Future<String> getNotificationStatus() async {
    bool isEnabled = await _notificationService.areNotificationsEnabled();
    List<PendingNotificationRequest> scheduled =
        await _notificationService.getScheduledNotifications();

    return 'Notifications: ${isEnabled ? "Enabled" : "Disabled"} | Scheduled: ${scheduled.length}';
  }

  void _updateNotificationStatus() async {
    try {
      String status = await _notificationService.getNotificationStatus();
      notificationStatus.value = status;
    } catch (e) {
      notificationStatus.value = 'Status unavailable';
    }
  }

  void scheduleAlarm() async {
    if (isScheduling.value) return;

    isScheduling.value = true;

    try {
      // Check if notifications are allowed first
      bool isEnabled = await _notificationService.areNotificationsEnabled();
      if (!isEnabled) {
        Get.snackbar(
          'Permission Required',
          'Please allow notifications in app settings',
          snackPosition: SnackPosition.BOTTOM,
        );
        isScheduling.value = false;
        return;
      }

      // Schedule notification for 10 seconds from now
      final scheduledTime = DateTime.now().add(const Duration(seconds: 15));

      await _notificationService.scheduleNotification(
        id: DateTime.now().millisecondsSinceEpoch,
        title: '⏰ Alarm Notification',
        body: 'Your scheduled alarm is now ringing! Time\'s up!',
        scheduledTime: scheduledTime,
      );

      lastScheduledTime.value =
          '${scheduledTime.hour.toString().padLeft(2, '0')}:${scheduledTime.minute.toString().padLeft(2, '0')}:${scheduledTime.second.toString().padLeft(2, '0')}';

      // Update status
      _updateNotificationStatus();
    } catch (e) {
      print('Error scheduling alarm: $e');
      Get.snackbar(
        'Error',
        'Failed to schedule alarm: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isScheduling.value = false;
    }
  }

  void showTestNotification() async {
    await _notificationService.showImmediateNotification(
      id: 999,
      title: '🔔 Test Notification',
      body:
          'This is a test notification! If you see this, notifications are working perfectly.',
    );

    // Update status
    _updateNotificationStatus();
  }

  void cancelAllAlarms() async {
    await _notificationService.cancelAllNotifications();
    lastScheduledTime.value = '';

    Get.snackbar(
      'Alarms Cancelled',
      'All scheduled alarms have been cancelled',
      snackPosition: SnackPosition.BOTTOM,
    );

    // Update status
    _updateNotificationStatus();
  }

  void refreshStatus() {
    _updateNotificationStatus();
  }
}
