import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vguit_app/screens/schedule_screen.dart';
import 'package:vguit_app/services/schedule_cache.dart';

Uint8List _mastersWorkbook() {
  final excel = Excel.createExcel();
  final sheet = excel['магистры'];
  void row(List<String> values) {
    sheet.appendRow(values.map<CellValue?>((v) => TextCellValue(v)).toList());
  }

  row(<String>['ДНИ', 'ВРЕМЯ', 'Мм-261']);
  row(<String>['ПОНЕДЕЛЬНИК', '8.00-9.30', 'Исследовательский семинар']);
  excel.delete('Sheet1');
  return Uint8List.fromList(excel.encode()!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('после перезапуска восстанавливаются факультет, группа и курс', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'schedule_students_faculty': 'ИТХ',
      // Старый формат мог сохранить сырое имя листа вместо канонического.
      'schedule_students_course': 'магистры',
      'schedule_students_group': 'Мм-261',
    });
    await const ScheduleCache().saveBytes('ИТХ', _mastersWorkbook());
    addTearDown(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ScheduleScreen())),
    );
    // Разбор xlsx идёт через compute() в отдельном изоляте, поэтому даём
    // реальному событийному циклу завершить его до проверки кадра.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();

    expect(
      find.text('ИТХ • 5 курс + магистры • группа Мм-261'),
      findsOneWidget,
    );
    expect(find.textContaining('нет листа'), findsNothing);
    expect(find.text('Карточки'), findsOneWidget);
    expect(find.text('Исследовательский семинар'), findsOneWidget);
    expect(find.text('Таблица'), findsOneWidget);

    await tester.tap(find.text('Таблица'));
    await tester.pump();
    expect(find.text('Мм-261'), findsOneWidget);

    await tester.tap(find.text('Карточки'));
    await tester.pump();
    expect(find.text('Исследовательский семинар'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
