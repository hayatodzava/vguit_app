import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/foundation.dart';

import '../../background/schedule_update_task.dart';
import '../../models/schedule_notification_settings.dart';
import 'schedule_notifier.dart';

typedef ExactAlarmChecker = Future<bool> Function();
typedef AlarmRegistrar = Future<bool> Function({
  required DateTime time,
  required int id,
  required Map<String, dynamic> params,
  required bool exact,
});

/// Планирование фоновой проверки расписания будильником Android.
///
/// Используется `AlarmManager` через плагин `android_alarm_manager_plus`:
/// будильник поднимает фоновый изолят Dart, поэтому проверка проходит,
/// когда приложение закрыто.
class ScheduleAlarmScheduler {
  const ScheduleAlarmScheduler({
    @visibleForTesting this.exactAlarmCheck,
    @visibleForTesting this.alarmRegistrar,
  });

  /// Идентификатор единственного будильника (повторный вызов заменяет его).
  static const int alarmId = 4201;

  @visibleForTesting
  final ExactAlarmChecker? exactAlarmCheck;
  @visibleForTesting
  final AlarmRegistrar? alarmRegistrar;

  bool get isSupported => defaultTargetPlatform == TargetPlatform.android;

  /// Перепланировать будильник под текущие настройки.
  Future<bool> apply(ScheduleNotificationSettings settings) async {
    if (!isSupported) return false;
    try {
      await AndroidAlarmManager.initialize();
      await AndroidAlarmManager.cancel(alarmId);
      if (!settings.isComplete) return true;
      return await scheduleNext(settings);
    } catch (error) {
      debugPrint('[alarm] не удалось перепланировать: $error');
      return false;
    }
  }

  /// Поставить будильник на ближайшее время из настроек.
  Future<bool> scheduleNext(ScheduleNotificationSettings settings) async {
    if (!isSupported || !settings.isComplete) return false;

    final next = settings.nextRun(DateTime.now());
    final params = <String, dynamic>{'at': next.toIso8601String()};

    // Плагин возвращает true даже тогда, когда Android молча отказал
    // в точном будильнике без разрешения. Поэтому разрешение проверяем
    // сами и без него сразу выбираем неточный режим.
    final canExact = await (exactAlarmCheck?.call() ?? _canScheduleExact());
    if (canExact && await _register(next, params, exact: true)) return true;
    // Неточный будильник с пробуждением и обходом Doze — резервный путь.
    return _register(next, params, exact: false);
  }

  Future<bool> _canScheduleExact() =>
      ScheduleNotifier.instance.canScheduleExactAlarms();

  Future<bool> _register(
    DateTime time,
    Map<String, dynamic> params, {
    required bool exact,
  }) async {
    final registrar = alarmRegistrar;
    if (registrar != null) {
      return registrar(time: time, id: alarmId, params: params, exact: exact);
    }
    try {
      final scheduled = await AndroidAlarmManager.oneShotAt(
        time,
        alarmId,
        scheduleUpdateCallback,
        exact: exact,
        allowWhileIdle: true,
        wakeup: true,
        rescheduleOnReboot: true,
        params: params,
      );
      if (scheduled) {
        debugPrint(
          '[alarm] проверка расписания запланирована на $time '
          '(точный: $exact)',
        );
      }
      return scheduled;
    } catch (error) {
      debugPrint('[alarm] ошибка планирования (точный: $exact): $error');
      return false;
    }
  }

  /// Снимает будильник (например, когда уведомления отключили).
  Future<void> cancel() async {
    if (!isSupported) return;
    try {
      await AndroidAlarmManager.cancel(alarmId);
    } catch (error) {
      debugPrint('[alarm] не удалось отменить: $error');
    }
  }
}
