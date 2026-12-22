import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vguit_app/models/rating.dart';
import 'package:vguit_app/screens/rating_my_scores_screen.dart';
import 'package:vguit_app/screens/rating_vedomost_screen.dart';
import 'package:vguit_app/services/rating_service.dart';
import 'package:vguit_app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Моя зачётка показывает карточки предметов, оценки и КТ', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = RatingService();
    const subjects = <Subject>[
      Subject(
        id: 'databases',
        name: 'Базы данных',
        type: 'Экзамен',
        closed: true,
      ),
      Subject(
        id: 'history',
        name: 'История России',
        type: 'Зачет',
        closed: false,
      ),
    ];
    await service.saveVedomostToCache(
      const Vedomost(
        subjectId: 'databases',
        subjectName: 'Базы данных',
        groupName: 'У-261',
        teacher: 'Иванов И.И.',
        semester: '1',
        type: 'Экзамен',
        year: '2026-2027',
        controlPoints: <ControlPoint>[],
        students: <StudentRow>[
          StudentRow(
            number: 1,
            recordBook: '257051',
            scores: <String>[],
            ktTotals: <String>['84', '96'],
            finalRating: '92',
            grade: 'Отл',
          ),
        ],
      ),
    );
    await service.saveVedomostToCache(
      const Vedomost(
        subjectId: 'history',
        subjectName: 'История России',
        groupName: 'У-261',
        teacher: 'Петров П.П.',
        semester: '1',
        type: 'Зачет',
        year: '2026-2027',
        controlPoints: <ControlPoint>[],
        students: <StudentRow>[
          StudentRow(
            number: 1,
            recordBook: '257051',
            scores: <String>[],
            ktTotals: <String>['78'],
            finalRating: '78',
            grade: 'Зачет',
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF2E59EE)),
        home: RatingMyScoresScreen(
          service: service,
          subjects: subjects,
          recordBook: '257051',
          groupName: 'У-261',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Моя зачётка'), findsOneWidget);
    expect(find.text('№ 257051'), findsOneWidget);
    expect(find.text('Все ведомости загружены'), findsOneWidget);
    expect(find.text('2 с оценками'), findsOneWidget);
    expect(find.text('Базы данных'), findsOneWidget);
    expect(find.text('92'), findsOneWidget);
    expect(find.text('Отл'), findsOneWidget);
    expect(find.text('КТ 1'), findsNWidgets(2));
    expect(find.text('КТ 2'), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    expect(find.text('96'), findsOneWidget);
    expect(find.text('История России'), findsOneWidget);
    expect(find.text('Зачет'), findsNWidgets(2));
    expect(find.text('78'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('my-score-databases')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final vedomostScreen = tester.widget<RatingVedomostScreen>(
      find.byType(RatingVedomostScreen),
    );
    expect(vedomostScreen.highlightRecordBook, '257051');
    expect(find.text('К моей строке'), findsOneWidget);
    expect(find.text('Иванов И.И.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('jump-to-my-row')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });

  testWidgets('кнопка «К моей строке» прокручивает ведомость к своей зачётке', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = RatingService();
    final students = <StudentRow>[
      for (var index = 0; index < 30; index++)
        StudentRow(
          number: index + 1,
          recordBook: '${257000 + index}',
          scores: const <String>['80', '90', '', '', '85', '88', '', ''],
          ktTotals: const <String>['84', '86'],
          finalRating: '88',
          grade: 'Хор',
        ),
    ];
    await service.saveVedomostToCache(
      Vedomost(
        subjectId: 'probability',
        subjectName: 'Теория вероятностей и математическая статистика',
        groupName: 'У-253',
        teacher: 'Коваленко Е.Н.',
        semester: '1',
        type: 'Экзамен',
        year: '2026-2027',
        controlPoints: const <ControlPoint>[
          ControlPoint(
            name: 'Точка 1',
            date: '28.09.2026',
            weightPercent: 50,
            weights: <int>[40, 60, 0, 0],
          ),
          ControlPoint(
            name: 'Точка 2',
            date: '28.10.2026',
            weightPercent: 50,
            weights: <int>[0, 100, 0, 0],
          ),
        ],
        students: students,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF2E59EE)),
        home: RatingVedomostScreen(
          service: service,
          subject: const Subject(
            id: 'probability',
            name: 'Теория вероятностей и математическая статистика',
            type: 'Экзамен',
            closed: false,
          ),
          highlightRecordBook: '257024',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Коваленко Е.Н.'), findsOneWidget);
    expect(find.text('Точка 1'), findsOneWidget);
    expect(find.text('К моей строке'), findsOneWidget);
    final before = tester.getTopLeft(find.text('257024')).dy;
    expect(before, greaterThan(844));

    await tester.tap(find.byKey(const ValueKey('jump-to-my-row')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final after = tester.getTopLeft(find.text('257024')).dy;
    expect(after, inInclusiveRange(0, 844));
    expect(tester.takeException(), isNull);
  });
}
