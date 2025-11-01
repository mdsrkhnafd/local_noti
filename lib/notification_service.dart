import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }

    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Karachi'));

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    const initSettings =
    InitializationSettings(android: androidInit, iOS: iosInit);

    await _plugin.initialize(initSettings);
  }

  static String getLocalTime() => tz.TZDateTime.now(tz.local).toString();

  static Future<void> showInstantNotification({
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'default_channel',
      'General Notifications',
      channelDescription: 'This channel is for general notifications.',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    await _plugin.show(0, title, body, details);
  }

  static Future<void> scheduleNotification() async {
    final scheduledTime =
    tz.TZDateTime.now(tz.local).add(const Duration(seconds: 3));
    const androidDetails = AndroidNotificationDetails(
      'schedule_channel',
      'Scheduled Notifications',
      channelDescription: 'This channel is for scheduled notifications.',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(
        android: androidDetails, iOS: DarwinNotificationDetails());

    await _plugin.zonedSchedule(
      1,
      'Scheduled Notification',
      'This notification appears after 3 seconds!',
      scheduledTime,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  static Future<void> scheduleDailyNotification({
    required int hour,
    required int minute,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledTime =
    tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduledTime.isBefore(now)) {
      scheduledTime = scheduledTime.add(const Duration(days: 1));
    }

    const androidDetails = AndroidNotificationDetails(
      'daily_channel',
      'Daily Notifications',
      channelDescription: 'This channel is for daily notifications.',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(
        android: androidDetails, iOS: DarwinNotificationDetails());

    await _plugin.zonedSchedule(
      2,
      'Daily Reminder',
      'This is your daily notification!',
      scheduledTime,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// ✅ schedule for selected weekdays
  static Future<void> scheduleForSelectedDays({
    required List<int> selectedDays,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required int baseId,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'weekly_channel',
      'Weekly Notifications',
      channelDescription: 'Notifies on selected weekdays.',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(
        android: androidDetails, iOS: DarwinNotificationDetails());

    for (int weekday in selectedDays) {
      final scheduledDate = _nextInstanceOfWeekday(weekday, hour, minute);
      final id = baseId * 10 + weekday; // unique per weekday
      debugPrint("✅ Scheduled for weekday $weekday at $scheduledDate (ID: $id)");

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  static tz.TZDateTime _nextInstanceOfWeekday(
      int weekday, int hour, int minute) {
    tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled =
    tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    while (scheduled.weekday != weekday || scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static Future<void> cancelNotification(int id) async {
    await _plugin.cancel(id);
    debugPrint("🗑️ Notification $id canceled");
  }

  /// ✅ Cancel all weekday notifications for that baseId
  static Future<void> cancelGroup(int baseId) async {
    for (int d = 1; d <= 7; d++) {
      await _plugin.cancel(baseId * 10 + d);
    }
    debugPrint("🗑️ All weekday notifications canceled for baseId: $baseId");
  }

  static Future<void> cancelAllNotifications() async {
    await _plugin.cancelAll();
    debugPrint("🧹 All notifications canceled");
  }

  static Future<void> rescheduleNotification({
    required int id,
    required List<int> selectedDays,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    await cancelGroup(id);
    await scheduleForSelectedDays(
      selectedDays: selectedDays,
      hour: hour,
      minute: minute,
      title: title,
      body: body,
      baseId: id,
    );
    debugPrint("🔁 Notification group $id rescheduled");
  }
}
