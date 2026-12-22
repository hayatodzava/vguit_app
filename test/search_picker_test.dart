import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/screens/search_picker_dialog.dart';
import 'package:vguit_app/theme/app_theme.dart';

void main() {
  testWidgets('поиск открывается нижним листом, фильтрует и возвращает выбор', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppAccent.blue.seedColor),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () async {
                  picked = await showSearchPickerDialog<String>(
                    context: context,
                    title: 'Выберите группу',
                    items: const <String>['У-261', 'У-262', 'М-261'],
                    hint: 'Поиск группы',
                    selected: 'У-262',
                  );
                },
                child: const Text('Открыть выбор'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть выбор'));
    await tester.pumpAndSettle();
    expect(find.text('Выберите группу'), findsOneWidget);
    expect(find.text('Найдено: 3 из 3'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.text('У-261'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'м-2');
    await tester.pump();
    expect(find.text('Найдено: 1 из 3'), findsOneWidget);
    expect(find.text('М-261'), findsOneWidget);
    expect(find.text('У-261'), findsNothing);

    await tester.tap(find.text('М-261'));
    await tester.pumpAndSettle();
    expect(picked, 'М-261');
    expect(tester.takeException(), isNull);
  });

  testWidgets('пустой результат поиска показывает понятное сообщение', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppAccent.blue.seedColor),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () {
                  showSearchPickerDialog<String>(
                    context: context,
                    title: 'Выберите группу',
                    items: const <String>['У-261', 'У-262'],
                    hint: 'Поиск группы',
                  );
                },
                child: const Text('Открыть выбор'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Открыть выбор'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'нет такой группы');
    await tester.pump();
    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(find.text('Найдено: 0 из 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
