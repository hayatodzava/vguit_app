import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Русская локаль для Material-элементов: выбор времени, меню и подписи
/// специальных возможностей не должны переключаться на английский.
abstract final class AppLocalizations {
  static const Locale locale = Locale('ru');
  static const List<Locale> supportedLocales = <Locale>[locale];
  static const List<LocalizationsDelegate<dynamic>> delegates =
      <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ];
}
