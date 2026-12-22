import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/app_theme.dart';

class ThemeController extends ChangeNotifier {
  static const _themeKey = 'theme_mode';
  static const _accentKey = 'accent_color';
  static const _customAccentKey = 'accent_custom_color';

  ThemeMode _themeMode = ThemeMode.system;
  AppAccent _accent = AppAccent.blue;
  Color? _customAccent;
  bool _themeTouched = false;
  bool _accentTouched = false;
  late final Future<void> _ready;

  ThemeMode get themeMode => _themeMode;

  /// Последний выбранный готовый акцент (или акцент по умолчанию).
  AppAccent get accent => _accent;

  /// Выбран ли сейчас произвольный цвет вместо готового варианта.
  bool get hasCustomAccent => _customAccent != null;

  /// Seed-цвет для генерации темы.
  Color get accentColor => _customAccent ?? _accent.seedColor;

  /// Готовые цвета градиента для интерфейса.
  AccentPalette get accentPalette => _customAccent == null
      ? AccentPalette.fromPreset(_accent)
      : AccentPalette.fromColor(_customAccent!);

  String get accentLabel => hasCustomAccent ? 'Свой цвет' : _accent.label;

  /// Завершение первичного чтения настроек (удобно ждать в тестах).
  Future<void> get ready => _ready;

  ThemeController() {
    _ready = _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var changed = false;
      if (!_themeTouched) {
        final saved = prefs.getString(_themeKey);
        final next = saved == 'light'
            ? ThemeMode.light
            : saved == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
        if (_themeMode != next) {
          _themeMode = next;
          changed = true;
        }
      }
      if (!_accentTouched) {
        final nextPreset = AppAccent.fromId(prefs.getString(_accentKey));
        final nextCustom = _decodeColor(prefs.getString(_customAccentKey));
        if (_accent != nextPreset || _customAccent != nextCustom) {
          _accent = nextPreset;
          _customAccent = nextCustom;
          changed = true;
        }
      }
      if (changed) notifyListeners();
    } catch (_) {
      // Недоступное хранилище не должно мешать запуску приложения:
      // остаёмся на системной теме и акценте по умолчанию.
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeTouched = true;
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, mode.name);
    } catch (_) {
      // Выбор остаётся применённым до перезапуска.
    }
  }

  Future<void> setAccent(AppAccent accent) async {
    _accentTouched = true;
    final changed = _accent != accent || _customAccent != null;
    _accent = accent;
    _customAccent = null;
    if (changed) notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accentKey, accent.id);
      await prefs.remove(_customAccentKey);
    } catch (_) {
      // Выбор остаётся применённым до перезапуска.
    }
  }

  /// Установить произвольный цвет из палитры.
  Future<void> setCustomAccent(Color color) async {
    _accentTouched = true;
    final normalized = color.withAlpha(0xFF);
    if (_customAccent == normalized) return;
    _customAccent = normalized;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_customAccentKey, _encodeColor(normalized));
    } catch (_) {
      // Выбор остаётся применённым до перезапуска.
    }
  }

  static String _encodeColor(Color color) =>
      color.toARGB32().toRadixString(16).padLeft(8, '0');

  static Color? _decodeColor(String? raw) {
    if (raw == null) return null;
    final value = raw.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6,8}$').hasMatch(value)) return null;
    final parsed = int.tryParse(value, radix: 16);
    if (parsed == null) return null;
    return Color(value.length == 6 ? 0xFF000000 | parsed : parsed);
  }
}
