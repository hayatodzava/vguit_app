import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/models/lesson_display.dart';
import 'package:vguit_app/models/schedule.dart';
import 'package:vguit_app/theme/app_theme.dart';
import 'package:vguit_app/widgets/lesson_details_sheet.dart';
import 'package:vguit_app/widgets/schedule_cards_view.dart';

void main() {
  test('обычная пара без подгрупп не получает метку подгруппы', () {
    final display = describeLesson(
      LessonCell(numerator: 'Физика', denominator: 'Физика'),
    );

    expect(display.variants, hasLength(1));
    expect(display.variants.single.text, 'Физика');
    expect(display.variants.single.subgroupLabel, isNull);
    expect(display.variants.single.weekLabel, isNull);
  });

  test('одинаковая пара у обеих подгрупп показывается без метки', () {
    final display = describeLesson(
      LessonCell(
        hasSubgroups: true,
        sub1Num: 'Математика',
        sub1Den: 'Математика',
        sub2Num: 'Математика',
        sub2Den: 'Математика',
      ),
    );

    expect(display.variants, hasLength(1));
    expect(display.variants.single.text, 'Математика');
    expect(display.variants.single.subgroupLabel, isNull);
    expect(display.variants.single.weekLabel, isNull);
  });

  test('пара только у одной подгруппы получает её номер', () {
    final first = describeLesson(
      LessonCell(hasSubgroups: true, sub1Num: 'Химия', sub1Den: 'Химия'),
    );
    final second = describeLesson(
      LessonCell(hasSubgroups: true, sub2Num: 'Биология', sub2Den: 'Биология'),
    );

    expect(first.variants.single.subgroupLabel, '1-я подгруппа');
    expect(first.variants.single.text, 'Химия');
    expect(second.variants.single.subgroupLabel, '2-я подгруппа');
    expect(second.variants.single.text, 'Биология');
  });

  test('разные пары подгрупп подписаны раздельно', () {
    final display = describeLesson(
      LessonCell(
        hasSubgroups: true,
        sub1Num: 'Программирование',
        sub1Den: 'Программирование',
        sub2Num: 'Философия',
        sub2Den: 'Философия',
      ),
    );

    expect(display.variants.map((variant) => variant.subgroupLabel), <String>[
      '1-я подгруппа',
      '2-я подгруппа',
    ]);
    expect(display.variants.map((variant) => variant.text), <String>[
      'Программирование',
      'Философия',
    ]);
    expect(
      display.variants.map((variant) => variant.weekLabel),
      everyElement(isNull),
    );
  });

  test('разные пары по неделям получают метки числителя и знаменателя', () {
    final display = describeLesson(
      LessonCell(numerator: 'Лекция A', denominator: 'Лекция B'),
    );

    expect(display.variants, hasLength(2));
    expect(display.variants[0].weekLabel, 'числитель');
    expect(display.variants[0].text, 'Лекция A');
    expect(display.variants[1].weekLabel, 'знаменатель');
    expect(display.variants[1].text, 'Лекция B');
  });

  test('подгруппы с разными парами по неделям не перепутаны', () {
    final display = describeLesson(
      LessonCell(
        hasSubgroups: true,
        sub1Num: 'Теория информации · Бородина',
        sub1Den: 'Технологии программирования · Крючков',
        sub2Num: 'Технологии программирования · Крючков',
        sub2Den: 'Теория информации · Бородина',
      ),
    );

    expect(display.variants, hasLength(4));
    final values = display.variants
        .map(
          (variant) =>
              '${variant.subgroupLabel}/${variant.weekLabel}:${variant.text}',
        )
        .toList();
    expect(
      values,
      containsAll(<String>[
        '1-я подгруппа/числитель:Теория информации · Бородина',
        '1-я подгруппа/знаменатель:Технологии программирования · Крючков',
        '2-я подгруппа/числитель:Технологии программирования · Крючков',
        '2-я подгруппа/знаменатель:Теория информации · Бородина',
      ]),
    );
  });

  test('общая по неделям пара не дублируется у двух подгрупп', () {
    final display = describeLesson(
      LessonCell(
        hasSubgroups: true,
        sub1Num: 'Общая лекция по числителю',
        sub2Num: 'Общая лекция по числителю',
        sub1Den: 'Общий семинар',
        sub2Den: 'Общий семинар',
      ),
    );

    expect(display.variants, hasLength(2));
    expect(
      display.variants.map((variant) => variant.subgroupLabel),
      everyElement(isNull),
    );
    expect(display.variants[0].weekLabel, 'числитель');
    expect(display.variants[1].weekLabel, 'знаменатель');
  });

  test('аудитория берётся из конца пары только при однозначном варианте', () {
    expect(
      lessonRoomCandidate(const <LessonVariant>[
        LessonVariant(text: 'Информатика · Крючков М.С. 141'),
      ]),
      '141',
    );
    expect(
      lessonRoomCandidate(const <LessonVariant>[
        LessonVariant(text: 'Информатика · Крючков М.С. 141'),
        LessonVariant(text: 'Философия · Черниговских И.В. 9'),
      ]),
      isNull,
    );
    expect(
      lessonRoomCandidate(const <LessonVariant>[
        LessonVariant(text: 'История России'),
      ]),
      isNull,
    );
  });

  testWidgets('лента показывает номера подгрупп только где нужно', (
    tester,
  ) async {
    final data = ScheduleData(
      faculty: 'УИТС',
      course: '1 курс',
      groups: const <String>['У-261'],
      groupCols: <GroupInfo>[GroupInfo(name: 'У-261', hasSubgroups: true)],
      timeSlots: const <String>['09.00-10.30', '10.40-12.10', '12.20-13.50'],
      lessons: <String, Map<String, Map<String, LessonCell>>>{
        'Понедельник': <String, Map<String, LessonCell>>{
          '09.00-10.30': <String, LessonCell>{
            'У-261': LessonCell(
              hasSubgroups: true,
              sub1Num: 'Общая пара',
              sub1Den: 'Общая пара',
              sub2Num: 'Общая пара',
              sub2Den: 'Общая пара',
            ),
          },
          '10.40-12.10': <String, LessonCell>{
            'У-261': LessonCell(
              hasSubgroups: true,
              sub1Num: 'Только первая',
              sub1Den: 'Только первая',
            ),
          },
          '12.20-13.50': <String, LessonCell>{
            'У-261': LessonCell(
              hasSubgroups: true,
              sub1Num: 'Первая пара',
              sub1Den: 'Первая пара',
              sub2Num: 'Вторая пара',
              sub2Den: 'Вторая пара',
            ),
          },
        },
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppAccent.blue.seedColor),
        home: Scaffold(
          body: ScheduleCardsView(
            data: data,
            group: 'У-261',
            now: DateTime(2026, 12, 21),
          ),
        ),
      ),
    );

    expect(find.text('Общая пара'), findsOneWidget);
    expect(find.text('подгруппы'), findsNothing);
    expect(find.text('1-я подгруппа'), findsNWidgets(2));
    expect(find.text('2-я подгруппа'), findsOneWidget);
    expect(find.text('Только первая'), findsOneWidget);
    expect(find.text('Первая пара'), findsOneWidget);
    expect(find.text('Вторая пара'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('детали пары показывают недели и открывают маршрут', (
    tester,
  ) async {
    String? requestedRoom = 'not-called';
    final variants = describeLesson(
      LessonCell(
        hasSubgroups: true,
        sub1Num: 'Лабораторная по числителю · Иванов И.И. 141',
        sub1Den: 'Лабораторная по знаменателю · Петров П.П. 141',
        sub2Num: 'Лабораторная по числителю · Иванов И.И. 141',
        sub2Den: 'Лабораторная по знаменателю · Петров П.П. 141',
      ),
    ).variants;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppAccent.blue.seedColor),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showLessonDetailsSheet(
                  context: context,
                  time: '11.50-13.25',
                  variants: variants,
                  onOpenMap: (room) => requestedRoom = room,
                ),
                child: const Text('Открыть пару'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть пару'));
    await tester.pumpAndSettle();
    expect(find.text('11:50 — 13:25'), findsOneWidget);
    expect(find.text('числитель'), findsOneWidget);
    expect(find.text('знаменатель'), findsOneWidget);
    expect(
      find.text('Лабораторная по числителю · Иванов И.И. 141'),
      findsOneWidget,
    );
    expect(find.text('Маршрут до ауд. 141'), findsOneWidget);

    await tester.tap(find.text('Маршрут до ауд. 141'));
    await tester.pumpAndSettle();
    expect(requestedRoom, '141');
  });

  testWidgets('в деталях с разными аудиториями маршрут идёт в выбранную', (
    tester,
  ) async {
    String? requestedRoom;
    const variants = <LessonVariant>[
      LessonVariant(
        text: 'Практика первой подгруппы · Иванов И.И. 141',
        subgroupLabel: '1-я подгруппа',
      ),
      LessonVariant(
        text: 'Практика второй подгруппы · Петров П.П. 205',
        subgroupLabel: '2-я подгруппа',
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppAccent.blue.seedColor),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showLessonDetailsSheet(
                  context: context,
                  time: '11.50-13.25',
                  variants: variants,
                  onOpenMap: (room) => requestedRoom = room,
                ),
                child: const Text('Открыть пару'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть пару'));
    await tester.pumpAndSettle();
    expect(find.text('Выберите пару для маршрута'), findsOneWidget);
    expect(find.text('аудитория 141'), findsOneWidget);
    expect(find.text('аудитория 205'), findsOneWidget);

    await tester.tap(find.text('Практика второй подгруппы · Петров П.П. 205'));
    await tester.pump();
    expect(find.text('Маршрут до ауд. 205'), findsOneWidget);
    await tester.tap(find.text('Маршрут до ауд. 205'));
    await tester.pumpAndSettle();
    expect(requestedRoom, '205');
  });
}
