import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vguit_app/theme/app_localizations.dart';

void main() {
  testWidgets('системные элементы Material локализованы на русский', (
    tester,
  ) async {
    late MaterialLocalizations localizations;
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLocalizations.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.delegates,
        home: Builder(
          builder: (context) {
            localizations = MaterialLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(localizations.cancelButtonLabel, 'Отмена');
    expect(localizations.okButtonLabel, 'ОК');
    expect(localizations.timePickerDialHelpText, 'Выберите время');
  });
}
