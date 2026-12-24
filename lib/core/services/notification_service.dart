import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Result of attempting to schedule an Android local notification alarm.
class NotificationScheduleResult {
  const NotificationScheduleResult({
    required this.scheduled,
    this.usedExactAlarm = false,
    this.permissionGranted = true,
  });

  final bool scheduled;
  final bool usedExactAlarm;
  final bool permissionGranted;
}

/// Native Android local notification service wired for:
/// 1. Focus Shield timer completion alarms
/// 2. Scheduled task & practice reminders
/// 3. Co-Op Study Partner invite / nudge / XP boost alerts
///
/// Automatically resolves the device's local IANA timezone via Android's
/// `com.focuspath/device_info` MethodChannel and falls back gracefully to
/// inexact scheduling when exact-alarm permission is denied.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    MethodChannel? deviceInfoChannel,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _deviceInfoChannel = deviceInfoChannel ??
            const MethodChannel('com.focuspath/device_info');

  final FlutterLocalNotificationsPlugin _plugin;
  final MethodChannel _deviceInfoChannel;
  bool _initialized = false;
  bool _timezonesInitialized = false;
  String _resolvedTimezoneName = 'UTC';

  static const int focusTimerNotificationId = 1001;
  static const int testAlarmNotificationId = 1099;
  static const int dailyStreakNotificationId = 2001;
  static const int partnerAlertBaseId = 3000;

  static const String focusChannelId = 'focuspath_focus_timer_v3';
  static const String focusSilentChannelId = 'focuspath_focus_timer_silent_v3';
  static const String reminderChannelId = 'focuspath_task_reminders_v3';
  static const String partnerChannelId = 'focuspath_partner_alerts_v3';

  static const String focusCompleteSoundResource = 'focus_complete_chime';
  static const String taskReminderSoundResource = 'task_reminder_bell';

  bool get isInitialized => _initialized;
  String get resolvedTimezoneName => _resolvedTimezoneName;

  Future<void> initialize() async {
    await _ensureLocalTimezone();
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    try {
      await _plugin.initialize(settings: initSettings);
      await _registerAndroidNotificationChannels();
      _initialized = true;
    } catch (error) {
      debugPrint('NotificationService.initialize skipped: $error');
    }
  }

  /// Explicitly registers all `_v3` Android notification channels on startup so
  /// Android/Xiaomi discards any previously cached silent channels and honors
  /// custom raw chimes, vibration, Importance.max, and Alarm audio attributes.
  Future<void> _registerAndroidNotificationChannels() async {
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return;

    const channels = <AndroidNotificationChannel>[
      AndroidNotificationChannel(
        focusChannelId,
        'Focus Shield Alarms',
        description: 'Alarm chimes when your Focus Shield countdown hits 00:00.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(focusCompleteSoundResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
      AndroidNotificationChannel(
        focusSilentChannelId,
        'Focus Shield Status',
        description:
            'Visual completion banner when in-app foreground chime already played.',
        importance: Importance.high,
        playSound: false,
        enableVibration: true,
      ),
      AndroidNotificationChannel(
        reminderChannelId,
        'Task & Streak Reminders',
        description: 'Scheduled reminders for FocusPath tasks, practice, and streaks.',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(taskReminderSoundResource),
      ),
      AndroidNotificationChannel(
        partnerChannelId,
        'Study Partner Alerts',
        description: 'Invitations, nudges, and XP boosts from your study partners.',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(taskReminderSoundResource),
      ),
    ];

    for (final channel in channels) {
      try {
        await androidImpl.createNotificationChannel(channel);
      } catch (error) {
        debugPrint('Channel creation skipped (${channel.id}): $error');
      }
    }
  }

  Future<void> _ensureLocalTimezone() async {
    if (_timezonesInitialized) return;
    tz_data.initializeTimeZones();
    _timezonesInitialized = true;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final tzId =
            await _deviceInfoChannel.invokeMethod<String>('getLocalTimezone');
        if (tzId != null && tzId.trim().isNotEmpty) {
          tz.setLocalLocation(tz.getLocation(tzId.trim()));
          _resolvedTimezoneName = tzId.trim();
          return;
        }
      } catch (error) {
        debugPrint('Local timezone lookup fallback to UTC: $error');
      }
    }

    // Best-effort offset match when running outside Android (tests/desktop).
    final localOffset = DateTime.now().timeZoneOffset;
    for (final entry in tz.timeZoneDatabase.locations.entries) {
      if (entry.value.currentTimeZone.offset == localOffset) {
        tz.setLocalLocation(entry.value);
        _resolvedTimezoneName = entry.key;
        return;
      }
    }
    tz.setLocalLocation(tz.UTC);
    _resolvedTimezoneName = 'UTC';
  }

  /// Requests Android 13+ notification permission and exact alarm permission
  /// cleanly on user action. Returns `true` if notifications are allowed.
  Future<bool> requestAndroidPermissions({bool requestExactAlarm = true}) async {
    await initialize();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return false;

    final notifGranted =
        await androidImpl.requestNotificationsPermission() ?? false;
    if (requestExactAlarm) {
      try {
        await androidImpl.requestExactAlarmsPermission();
      } catch (error) {
        debugPrint('Exact alarm permission request skipped: $error');
      }
    }
    return notifGranted;
  }

  Future<bool> _canUseExactAlarms() async {
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return false;
    try {
      return await androidImpl.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<NotificationScheduleResult> _scheduleWithFallback({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails details,
    required String title,
    required String body,
    String? payload,
    bool preferAlarmClock = false,
  }) async {
    final preferExact = await _canUseExactAlarms();
    final primaryMode = preferExact
        ? (preferAlarmClock
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.exactAllowWhileIdle)
        : AndroidScheduleMode.inexactAllowWhileIdle;

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: primaryMode,
        payload: payload,
      );
      return NotificationScheduleResult(
        scheduled: true,
        usedExactAlarm: preferExact,
      );
    } on PlatformException catch (error) {
      if (preferExact) {
        if (preferAlarmClock) {
          try {
            await _plugin.zonedSchedule(
              id: id,
              title: title,
              body: body,
              scheduledDate: scheduledDate,
              notificationDetails: details,
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              payload: payload,
            );
            return const NotificationScheduleResult(
              scheduled: true,
              usedExactAlarm: true,
            );
          } catch (_) {}
        }
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
          );
          return const NotificationScheduleResult(
            scheduled: true,
            usedExactAlarm: false,
          );
        } catch (fallbackError) {
          debugPrint('Inexact notification fallback failed: $fallbackError');
        }
      }
      debugPrint('Notification scheduling failed: ${error.message}');
      return const NotificationScheduleResult(scheduled: false);
    } catch (error) {
      debugPrint('Notification scheduling failed: $error');
      return const NotificationScheduleResult(scheduled: false);
    }
  }

  /// Opens Android's Battery Optimization settings (helpful on Xiaomi MIUI/HyperOS
  /// and aggressive OEM battery savers) with graceful fallback to App Info.
  Future<bool> openBatterySettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _deviceInfoChannel
              .invokeMethod<bool>('openBatterySettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Opens FocusPath's Android App Info screen for notification, autostart, and battery toggles.
  Future<bool> openAppSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _deviceInfoChannel.invokeMethod<bool>('openAppSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Hook 1: Schedule an Android alarm for when a Focus Shield countdown finishes.
  Future<NotificationScheduleResult> scheduleFocusTimerCompletion({
    required Duration remaining,
    required String taskTitle,
    bool requestPermission = false,
  }) async {
    await initialize();
    if (!_initialized || remaining <= Duration.zero) {
      return const NotificationScheduleResult(scheduled: false);
    }

    if (requestPermission) {
      final allowed = await requestAndroidPermissions(requestExactAlarm: true);
      if (!allowed) {
        return const NotificationScheduleResult(
          scheduled: false,
          permissionGranted: false,
        );
      }
    }

    final scheduledAt = tz.TZDateTime.now(tz.local).add(remaining);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        focusChannelId,
        'Focus Shield Alarms',
        channelDescription:
            'Alarm chimes when your Focus Shield countdown hits 00:00.',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(focusCompleteSoundResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    return _scheduleWithFallback(
      id: focusTimerNotificationId,
      scheduledDate: scheduledAt,
      details: details,
      title: 'Focus session complete!',
      body: 'Nice work staying focused on "$taskTitle".',
      payload: 'focus_timer_complete',
      preferAlarmClock: true,
    );
  }

  /// Schedules a real `_v3` Focus Shield alarm notification [seconds] ahead
  /// so users can lock their screen and verify locked-screen alarm ringing.
  Future<NotificationScheduleResult> scheduleTestAlarmInSeconds({
    int seconds = 5,
    bool requestPermission = true,
  }) async {
    await initialize();
    if (!_initialized) {
      return const NotificationScheduleResult(scheduled: false);
    }

    if (requestPermission) {
      final allowed = await requestAndroidPermissions(requestExactAlarm: true);
      if (!allowed) {
        return const NotificationScheduleResult(
          scheduled: false,
          permissionGranted: false,
        );
      }
    }

    final safeSeconds = seconds.clamp(2, 60);
    final scheduledAt =
        tz.TZDateTime.now(tz.local).add(Duration(seconds: safeSeconds));
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        focusChannelId,
        'Focus Shield Alarms',
        channelDescription:
            'Alarm chimes when your Focus Shield countdown hits 00:00.',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(focusCompleteSoundResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    return _scheduleWithFallback(
      id: testAlarmNotificationId,
      scheduledDate: scheduledAt,
      details: details,
      title: 'FocusPath Alarm Test',
      body: 'Your locked-screen Focus Shield alarm chime is working!',
      payload: 'focus_alarm_test',
      preferAlarmClock: true,
    );
  }

  /// Fires the Focus Shield completion notification when the countdown naturally
  /// hits `00:00` in the foreground. Pass [playSound] = false when in-app
  /// `SoundEffectsService` already played `focus_complete_chime.ogg` to avoid double-ringing.
  Future<void> showFocusCompletionChime({
    required String taskTitle,
    bool playSound = true,
  }) async {
    await initialize();
    if (!_initialized) return;

    final details = NotificationDetails(
      android: playSound
          ? const AndroidNotificationDetails(
              focusChannelId,
              'Focus Shield Alarms',
              channelDescription:
                  'Alarm chimes when your Focus Shield countdown hits 00:00.',
              importance: Importance.max,
              priority: Priority.high,
              category: AndroidNotificationCategory.alarm,
              visibility: NotificationVisibility.public,
              playSound: true,
              enableVibration: true,
              sound:
                  RawResourceAndroidNotificationSound(focusCompleteSoundResource),
              audioAttributesUsage: AudioAttributesUsage.alarm,
            )
          : const AndroidNotificationDetails(
              focusSilentChannelId,
              'Focus Shield Status',
              channelDescription:
                  'Visual completion banner when in-app foreground chime already played.',
              importance: Importance.high,
              priority: Priority.high,
              playSound: false,
              enableVibration: true,
            ),
    );

    try {
      await _plugin.show(
        id: focusTimerNotificationId,
        title: 'Focus session complete!',
        body: 'Nice work staying focused on "$taskTitle".',
        notificationDetails: details,
        payload: 'focus_timer_complete',
      );
    } catch (error) {
      debugPrint('showFocusCompletionChime failed: $error');
    }
  }

  /// Cancels any pending Focus Shield completion alarm (e.g. on pause or early end).
  Future<void> cancelFocusTimerNotification() async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: focusTimerNotificationId);
    } catch (_) {}
  }

  /// Hook 2: Schedule a reminder for a To-Do task or Practice session.
  /// Uses exact scheduling when granted, falling back gracefully to inexact.
  Future<NotificationScheduleResult> scheduleItemReminder({
    required int id,
    required DateTime scheduledAt,
    required String title,
    String? body,
    String? payload,
    bool requestPermission = true,
  }) async {
    await initialize();
    if (!_initialized || !scheduledAt.isAfter(DateTime.now())) {
      return const NotificationScheduleResult(scheduled: false);
    }

    if (requestPermission) {
      final allowed = await requestAndroidPermissions(requestExactAlarm: true);
      if (!allowed) {
        return const NotificationScheduleResult(
          scheduled: false,
          permissionGranted: false,
        );
      }
    }

    final tzTime = tz.TZDateTime.from(scheduledAt, tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        reminderChannelId,
        'Task & Streak Reminders',
        channelDescription:
            'Scheduled reminders for FocusPath tasks, practice, and streaks.',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(taskReminderSoundResource),
      ),
    );

    return _scheduleWithFallback(
      id: id,
      scheduledDate: tzTime,
      details: details,
      title: title,
      body: body ?? 'Time for your scheduled FocusPath block.',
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
        partnerChannelId,
        'Study Partner Alerts',
        channelDescription:
            'Invitations, nudges, and XP boosts from your study partners.',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(taskReminderSoundResource),
      ),
    );

    try {
      await _plugin.show(
        id: partnerAlertBaseId + offsetId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (error) {
      debugPrint('showPartnerNotification failed: $error');
    }
  }

  /// Builds encouraging dynamic copy for the smart daily streak reminder.
  static String buildSmartStreakCopy({
    required int streak,
    String? activePartnerName,
  }) {
    final partner = activePartnerName?.trim() ?? '';
    if (partner.isNotEmpty) {
      return "Don't let $partner down! Keep your shared goal streak going.";
    }
    if (streak > 0) {
      return "Don't lose your $streak-day streak!";
    }
    return 'Complete your daily streak!';
  }

  /// Hook 4: Smart zero-background-drain daily streak & shared-goal local reminder.
  /// - If `enabled == false`, cancels any pending streak reminder.
  /// - If `completedToday == true`, cancels today's reminder and schedules tomorrow's.
  /// - If `completedToday == false`, schedules today at `hour:minute` (or tomorrow if
  ///   that time already passed today).
  /// Reuses `reminderChannelId` (`_v2`) and `task_reminder_bell`.
  Future<NotificationScheduleResult> scheduleSmartDailyStreakReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required bool completedToday,
    required int streak,
    String? activePartnerName,
    DateTime? nowOverride,
    bool requestPermission = false,
  }) async {
    await initialize();
    if (!enabled) {
      await cancelDailyStreakReminder();
      return const NotificationScheduleResult(scheduled: false);
    }

    // Always cancel previous day's/old reminder before rescheduling.
    await cancelDailyStreakReminder();
    if (!_initialized) {
      return const NotificationScheduleResult(scheduled: false);
    }

    if (requestPermission) {
      final allowed = await requestAndroidPermissions(requestExactAlarm: true);
      if (!allowed) {
        return const NotificationScheduleResult(
          scheduled: false,
          permissionGranted: false,
        );
      }
    }

    final now = nowOverride ?? DateTime.now();
    final safeHour = hour.clamp(0, 23);
    final safeMinute = minute.clamp(0, 59);
    var target = DateTime(now.year, now.month, now.day, safeHour, safeMinute);

    if (completedToday || !target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }

    final body = buildSmartStreakCopy(
      streak: streak,
      activePartnerName: activePartnerName,
    );
    final tzTime = tz.TZDateTime.from(target, tz.local);

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        reminderChannelId,
        'Task & Streak Reminders',
        channelDescription:
            'Scheduled reminders for FocusPath tasks, practice, and streaks.',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(taskReminderSoundResource),
      ),
    );

    return _scheduleWithFallback(
      id: dailyStreakNotificationId,
      scheduledDate: tzTime,
      details: details,
      title: 'FocusPath Daily Streak',
      body: body,
      payload: 'daily_streak_reminder',
    );
  }

  /// Cancels any pending daily streak reminder notification.
  Future<void> cancelDailyStreakReminder() async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: dailyStreakNotificationId);
    } catch (_) {}
  }

  Future<void> cancelNotification(int id) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }
}
