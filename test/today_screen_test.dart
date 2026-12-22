import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vguit_app/screens/today_screen.dart';
import 'package:vguit_app/services/schedule_cache.dart';
import 'package:vguit_app/theme/app_theme.dart';
import 'package:vguit_app/theme_controller.dart';

Uint8List _tuesdayWorkbook() {
  final excel = Excel.createExcel();
  final sheet = excel['1 курс'];
  void row(List<String> values) {
    sheet.appendRow(values.map<CellValue?>((v) => TextCellValue(v)).toList());
  }

  row(<String>['ДНИ', 'ВРЕМЯ', 'У-261']);
  row(<String>['ВТОРНИК', '11.50-13.25', 'История России']);
  row(<String>['', '', 'История России']);
  row(<String>['', '13.35-15.10', 'Информатика']);
  row(<String>['', '', 'Информатика']);
  row(<String>['СРЕДА', '09.45-11.20', 'Математический анализ']);
  excel.delete('Sheet1');
  return Uint8List.fromList(excel.encode()!);
}

Future<void> _waitForCompute(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Widget _app(ThemeController controller, Widget home) {
  return ListenableBuilder(
    listenable: controller,
    builder: (context, _) =>
        MaterialApp(theme: AppTheme.light(controller.accentColor), home: home),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Сегодня показывает ближайшую пару и остальные пары дня', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'schedule_students_faculty': 'УИТС',
      'schedule_students_course': '1 курс',
      'schedule_students_group': 'У-261',
    });
    await const ScheduleCache().saveBytes('УИТС', _tuesdayWorkbook());
    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    await tester.pumpWidget(
      _app(
        controller,
        TodayScreen(
          themeController: controller,
          now: () => DateTime(2026, 12, 22, 10),
        ),
      ),
    );
    await _waitForCompute(tester);

    expect(find.text('Доброе утро!'), findsOneWidget);
    expect(find.text('Вторник, 22 декабря'), findsOneWidget);
    expect(find.text('У-261 · УИТС'), findsOneWidget);
    expect(find.text('СЛЕДУЮЩАЯ ПАРА'), findsOneWidget);
    expect(find.text('История России'), findsOneWidget);
    expect(find.text('11:50 — 13:25'), findsOneWidget);
    expect(find.text('через 1 ч 50 мин'), findsOneWidget);
    expect(find.text('Ещё сегодня'), findsOneWidget);
    expect(find.text('Информатика'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('после последней пары Сегодня показывает завершение дня', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'schedule_students_faculty': 'УИТС',
      'schedule_students_course': '1 курс',
      'schedule_students_group': 'У-261',
    });
    await const ScheduleCache().saveBytes('УИТС', _tuesdayWorkbook());
    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    await tester.pumpWidget(
      _app(
        controller,
        TodayScreen(
          themeController: controller,
          now: () => DateTime(2026, 12, 22, 16, 30),
        ),
      ),
    );
    await _waitForCompute(tester);

    expect(find.text('На сегодня занятия завершены'), findsOneWidget);
    expect(find.text('Все пары сегодня'), findsOneWidget);
    expect(find.text('История России'), findsOneWidget);
    expect(find.text('Информатика'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('без выбранной группы предлагает открыть расписание', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;
    var openedSchedule = 0;
    var openedSettings = 0;

    await tester.pumpWidget(
      _app(
        controller,
        TodayScreen(
          themeController: controller,
          now: () => DateTime(2026, 12, 22, 10),
          onOpenSchedule: () => openedSchedule++,
          onOpenSettings: () => openedSettings++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Выберите свою группу'), findsOneWidget);
    await tester.tap(find.text('Открыть расписание'));
    await tester.pump();
    expect(openedSchedule, 1);
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pump();
    expect(openedSettings, 1);
    expect(tester.takeException(), isNull);
  });
}
