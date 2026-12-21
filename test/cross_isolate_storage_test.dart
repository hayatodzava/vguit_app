import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:vguit_app/models/schedule_notification_settings.dart';
import 'package:vguit_app/services/cache/cache_store.dart';
import 'package:vguit_app/services/notifications/notification_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemorySharedPreferencesStore nativeStore;

  setUp(() {
    // Сбрасываем статический кэш legacy-API, затем подменяем «диск».
    SharedPreferences.setMockInitialValues(<String, Object>{});
    nativeStore = InMemorySharedPreferencesStore.empty();
    SharedPreferencesStorePlatform.instance = nativeStore;
  });

  tearDown(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'настройки уведомлений, записанные другим изолятом, читаются свежими',
    () async {
      const store = NotificationStore();
      expect((await store.loadSettings()).enabled, isFalse);

      const changed = ScheduleNotificationSettings(
        enabled: true,
        faculty: 'ИТХ',
        groups: <String>['М-237'],
      );
      // Пишем прямо в нативный store, не трогая Dart-кэш текущего изолята.
      // Это модель записи из main-изолята для уже работающего фонового.
      await nativeStore.setValue(
        'String',
        'flutter.notify_students_settings',
        jsonEncode(changed.toJson()),
      );

      final loaded = await store.loadSettings();
      expect(loaded.enabled, isTrue);
      expect(loaded.faculty, 'ИТХ');
      expect(loaded.groups, <String>['М-237']);
    },
  );

  test('снимок группы, записанный фоном, виден ручной проверке', () async {
    const store = NotificationStore();
    expect(await store.readSnapshot('УИТС', 'У-261'), isNull);

    await nativeStore.setValue(
      'String',
      'flutter.notify_snapshot_УИТС_У-261',
      '{"course":"1 курс","cells":{}}',
    );

    expect(
      await store.readSnapshot('УИТС', 'У-261'),
      '{"course":"1 курс","cells":{}}',
    );
  });

  test(
    'кэш расписания, обновлённый фоном, читается без старого значения',
    () async {
      const store = CacheStore(CacheSection.studentsSchedule);
      expect(await store.readBytes('xlsx_УИТС'), isNull);

      final fresh = Uint8List.fromList(<int>[1, 2, 3, 250]);
      await nativeStore.setValue(
        'String',
        'flutter.cache_students_schedule_xlsx_УИТС',
        base64Encode(fresh),
      );

      expect(await store.readBytes('xlsx_УИТС'), fresh);
      expect(await store.sizeBytes(), greaterThan(0));
    },
  );
}
