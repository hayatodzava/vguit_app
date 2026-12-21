import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/models/schedule_course.dart';
import 'package:vguit_app/services/schedule_parser.dart';
import 'package:vguit_app/services/schedule_sources.dart';

Uint8List _workbook(Map<String, List<String>> sheets) {
  final excel = Excel.createExcel();
  for (final entry in sheets.entries) {
    final sheet = excel[entry.key];
    void row(List<String> values) {
      sheet.appendRow(values.map<CellValue?>((v) => TextCellValue(v)).toList());
    }

    row(<String>['ДНИ', 'ВРЕМЯ', ...entry.value]);
    row(<String>[
      'ПОНЕДЕЛЬНИК',
      '8.00-9.30',
      ...entry.value.map((_) => 'Математика'),
    ]);
  }
  excel.delete('Sheet1');
  return Uint8List.fromList(excel.encode()!);
}

void main() {
  group('названия курсов', () {
    test('реальные варианты листов приводятся к каноническим', () {
      expect(ScheduleCourse.normalize('4  курс'), '4 курс');
      expect(ScheduleCourse.normalize('магистры'), '5 курс + магистры');
      expect(ScheduleCourse.normalize(' + магистры'), '5 курс + магистры');
      expect(ScheduleCourse.normalize('Магистры'), '5 курс + магистры');
      expect(
        ScheduleCourse.normalize('5 курс + магистры'),
        '5 курс + магистры',
      );
      expect(ScheduleCourse.normalize('Титульный лист'), isNull);
    });

    test('фактический лист находится по каноническому курсу', () {
      final names = <String>['1 курс', '4  курс', 'магистры', 'Титульный лист'];

      expect(ScheduleCourse.resolveSheetName(names, '4 курс'), '4  курс');
      expect(
        ScheduleCourse.resolveSheetName(names, '5 курс + магистры'),
        'магистры',
      );
      expect(ScheduleCourse.resolveSheetName(names, '9 курс'), isNull);
    });

    test('парсер открывает лист по каноническому названию', () {
      final cases = <String, String>{
        '4  курс': '4 курс',
        'магистры': '5 курс + магистры',
        ' + магистры': '5 курс + магистры',
        'Магистры': '5 курс + магистры',
      };
      for (final entry in cases.entries) {
        final parsed = ScheduleParser.parse(
          excel: Excel.decodeBytes(
            _workbook(<String, List<String>>{
              entry.key: <String>['М-237'],
            }),
          ),
          sheetName: entry.value,
          faculty: 'ИТХ',
        );

        expect(parsed.course, entry.value, reason: 'лист «${entry.key}»');
        expect(parsed.groupCols.map((g) => g.name), <String>['М-237']);
        expect(
          parsed.lessons['Понедельник']?['8.00-9.30']?['М-237'],
          isNotNull,
          reason: 'лист «${entry.key}»',
        );
      }
    });

    test('каталог групп возвращает канонический курс, а не имя листа', () {
      final catalog = ScheduleSources.groupCourses(
        _workbook(<String, List<String>>{
          '1 курс': <String>['У-261'],
          '4  курс': <String>['У-231'],
          'магистры': <String>['Ум-261'],
          ' + магистры': <String>['Ем-261'],
          'Магистры': <String>['Тм-261'],
        }),
      );

      expect(catalog['У-261'], '1 курс');
      expect(catalog['У-231'], '4 курс');
      expect(catalog['Ум-261'], '5 курс + магистры');
      expect(catalog['Ем-261'], '5 курс + магистры');
      expect(catalog['Тм-261'], '5 курс + магистры');
    });
  });
}
