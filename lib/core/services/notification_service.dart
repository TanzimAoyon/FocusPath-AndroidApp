import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Native Android local notification service with pre-wired hooks for:
/// 1. Focus Shield timer completion alarms
/// 2. Scheduled task & practice reminders
/// 3. Co-Op Study Partner invite / nudge / XP boost alerts
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const int focusTimerNotificationId = 1001;
  static const int partnerAlertBaseId = 3000;

  static const String _focusChannelId = 'focuspath_focus_timer';
  static const String _reminderChannelId = 'focuspath_task_reminders';
  static const String _partnerChannelId = 'focuspath_partner_alerts';

  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    try {
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } catch (error) {
      debugPrint('NotificationService.initialize skipped: $error');
    }
  }

  /// Requests Android 13+ notification permission and exact alarm permission when available.
  Future<bool> requestAndroidPermissions() async {
    await initialize();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return false;

    final notifGranted =
        await androidImpl.requestNotificationsPermission() ?? false;
    await androidImpl.requestExactAlarmsPermission();
    return notifGranted;
  }

  /// Hook 1: Schedule an Android alarm for when a Focus Shield countdown finishes.
  Future<void> scheduleFocusTimerCompletion({
    required Duration remaining,
    required String taskTitle,
  }) async {
    await initialize();
    if (!_initialized || remaining <= Duration.zero) return;

    final scheduledAt = tz.TZDateTime.now(tz.local).add(remaining);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _focusChannelId,
        'Focus Shield Timer',
        channelDescription:
            'Alerts when your Focus Shield countdown timer finishes.',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
      ),
    );

    await _plugin.zonedSchedule(
      id: focusTimerNotificationId,
      title: 'Focus session complete!',
      body: 'Nice work staying focused on "$taskTitle".',
      scheduledDate: scheduledAt,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: 'focus_timer_complete',
    );
  }

  /// Cancels any pending Focus Shield completion alarm (e.g. on pause or early end).
  Future<void> cancelFocusTimerNotification() async {
    if (!_initialized) return;
    await _plugin.cancel(id: focusTimerNotificationId);
  }

  /// Hook 2: Schedule a reminder for a To-Do task or Practice session.
  Future<void> scheduleItemReminder({
    required int id,
    required DateTime scheduledAt,
    required String title,
    String? body,
    String? payload,
  }) async {
    await initialize();
    if (!_initialized || !scheduledAt.isAfter(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(scheduledAt, tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        'Task & Practice Reminders',
        channelDescription: 'Scheduled reminders for FocusPath tasks and practice.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body ?? 'Time for your scheduled FocusPath block.',
      scheduledDate: tzTime,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: payload,
    );
  }

  /// Hook 3: Immediately alert the user to a Co-Op Study Partner invite, nudge, or +25 XP boost.
  Future<void> showPartnerNotification({
    required int offsetId,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();
    if (!_initialized) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _partnerChannelId,
        'Study Partner Alerts',
        channelDescription:
            'Invitations, nudges, and XP boosts from your study partners.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    await _plugin.show(
      id: partnerAlertBaseId + offsetId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  Future<void> cancelNotification(int id) async {
    if (!_initialized) return;
    await _plugin.cancel(id: id);
  }
}
