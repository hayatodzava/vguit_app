import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/models/schedule_notification_settings.dart';
import 'package:vguit_app/services/notifications/schedule_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const settings = ScheduleNotificationSettings(
    enabled: true,
    faculty: 'УИТС',
    groups: <String>['У-261'],
  );

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('без разрешения на точный будильник ставится неточный', () async {
    final attempts = <bool>[];
    final scheduler = ScheduleAlarmScheduler(
      exactAlarmCheck: () async => false,
      alarmRegistrar:
          ({
            required DateTime time,
            required int id,
            required Map<String, dynamic> params,
            required bool exact,
          }) async {
            attempts.add(exact);
            return true;
          },
    );

    expect(await scheduler.scheduleNext(settings), isTrue);
    expect(attempts, <bool>[false]);
  });

  test('при выданном разрешении используется точный будильник', () async {
    final attempts = <bool>[];
    final scheduler = ScheduleAlarmScheduler(
      exactAlarmCheck: () async => true,
      alarmRegistrar:
          ({
            required DateTime time,
            required int id,
            required Map<String, dynamic> params,
            required bool exact,
          }) async {
            attempts.add(exact);
            return true;
          },
    );

    expect(await scheduler.scheduleNext(settings), isTrue);
    expect(attempts, <bool>[true]);
  });

  test('после ошибки точного режима остаётся резервный неточный', () async {
    final attempts = <bool>[];
    final scheduler = ScheduleAlarmScheduler(
      exactAlarmCheck: () async => true,
      alarmRegistrar:
          ({
            required DateTime time,
            required int id,
            required Map<String, dynamic> params,
            required bool exact,
          }) async {
            attempts.add(exact);
            return !exact;
          },
    );

    expect(await scheduler.scheduleNext(settings), isTrue);
    expect(attempts, <bool>[true, false]);
  });

  test('если не удался и неточный, возвращается false', () async {
    var attempts = 0;
    final scheduler = ScheduleAlarmScheduler(
      exactAlarmCheck: () async => false,
      alarmRegistrar:
          ({
            required DateTime time,
            required int id,
            required Map<String, dynamic> params,
            required bool exact,
          }) async {
            attempts++;
            return false;
          },
    );

    expect(await scheduler.scheduleNext(settings), isFalse);
    expect(attempts, 1);
  });
}
