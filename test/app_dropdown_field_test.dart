import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/theme/app_theme.dart';
import 'package:vguit_app/widgets/app_dropdown_field.dart';

void main() {
  testWidgets('поле выбора открывает нижний лист и применяет значение', (
    tester,
  ) async {
    var selected = 'УИТС';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppAccent.blue.seedColor),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(16),
              child: AppDropdownField<String>(
                value: selected,
                items: const <String>['УИТС', 'ИТХ', 'ЭХТ'],
                label: 'Факультет',
                leadingIcon: Icons.school_outlined,
                onChanged: (value) {
                  if (value != null) setState(() => selected = value);
                },
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('УИТС'), findsOneWidget);
    await tester.tap(find.text('УИТС'));
    await tester.pumpAndSettle();
    expect(find.text('ИТХ'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    await tester.tap(find.text('ИТХ'));
    await tester.pumpAndSettle();
    expect(selected, 'ИТХ');
    expect(find.text('ИТХ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
