import 'package:flutter/material.dart';

/// Акцентные палитры приложения.
///
/// Цвет сохраняется по стабильному [id], поэтому добавление/переименование
/// пунктов в будущем не сломает выбор пользователя.
enum AppAccent {
  blue(
    id: 'blue',
    label: 'Синий',
    seedColor: Color(0xFF2E59EE),
    gradientStart: Color(0xFF2143CC),
    gradientEnd: Color(0xFF4D7DFF),
  ),
  emerald(
    id: 'emerald',
    label: 'Изумрудный',
    seedColor: Color(0xFF0E9B89),
    gradientStart: Color(0xFF087C72),
    gradientEnd: Color(0xFF3CD1B9),
  ),
  violet(
    id: 'violet',
    label: 'Фиолетовый',
    seedColor: Color(0xFF6A4BE3),
    gradientStart: Color(0xFF5838CB),
    gradientEnd: Color(0xFF9A7CF4),
  ),
  amber(
    id: 'amber',
    label: 'Янтарный',
    seedColor: Color(0xFFD28619),
    gradientStart: Color(0xFFB96B0E),
    gradientEnd: Color(0xFFF3B255),
  ),
  rose(
    id: 'rose',
    label: 'Малиновый',
    seedColor: Color(0xFFD14867),
    gradientStart: Color(0xFFB93457),
    gradientEnd: Color(0xFFF28BA0),
  ),
  graphite(
    id: 'graphite',
    label: 'Графитовый',
    seedColor: Color(0xFF475569),
    gradientStart: Color(0xFF334155),
    gradientEnd: Color(0xFF7C8BA1),
  );

  const AppAccent({
    required this.id,
    required this.label,
    required this.seedColor,
    required this.gradientStart,
    required this.gradientEnd,
  });

  final String id;
  final String label;
  final Color seedColor;
  final Color gradientStart;
  final Color gradientEnd;

  static AppAccent fromId(String? id) {
    for (final accent in values) {
      if (accent.id == id) return accent;
    }
    return blue;
  }
}

/// Итоговые цвета выбранного акцента: seed и градиент для карточек.
@immutable
class AccentPalette {
  const AccentPalette({
    required this.seedColor,
    required this.gradientStart,
    required this.gradientEnd,
  });

  factory AccentPalette.fromPreset(AppAccent accent) => AccentPalette(
    seedColor: accent.seedColor,
    gradientStart: accent.gradientStart,
    gradientEnd: accent.gradientEnd,
  );

  /// Произвольный цвет из палитры: сохраняем оттенок, а светлоту подбираем
  /// так, чтобы градиент оставался выразительным на светлом и тёмном фоне.
  factory AccentPalette.fromColor(Color color) {
    final hsv = HSVColor.fromColor(color.withAlpha(0xFF));
    final start = hsv
        .withSaturation((hsv.saturation * 0.96).clamp(0.0, 1.0).toDouble())
        .withValue((hsv.value * 0.78).clamp(0.34, 0.80).toDouble());
    final end = hsv.withValue((hsv.value * 1.03).clamp(0.42, 0.90).toDouble());
    return AccentPalette(
      seedColor: color.withAlpha(0xFF),
      gradientStart: start.toColor(),
      gradientEnd: end.toColor(),
    );
  }

  final Color seedColor;
  final Color gradientStart;
  final Color gradientEnd;

  /// Цвета hero-карточки с белым текстом, адаптированные под яркость темы.
  /// На тёмной теме градиент дополнительно приглушается, чтобы не сливаться
  /// с фоном; контраст с белым всегда не ниже 4.5:1.
  AccentPalette forHero(Brightness brightness) {
    final mix = brightness == Brightness.dark ? 0.18 : 0.0;
    Color darken(Color color) => Color.lerp(color, Colors.black, mix) ?? color;
    return AccentPalette(
      seedColor: seedColor,
      gradientStart: _ensureWhiteContrast(darken(gradientStart)),
      gradientEnd: _ensureWhiteContrast(darken(gradientEnd)),
    );
  }

  /// Отношение контраста WCAG для двух непрозрачных цветов.
  static double contrastRatio(Color first, Color second) {
    final a = first.computeLuminance();
    final b = second.computeLuminance();
    final lighter = a > b ? a : b;
    final darker = a > b ? b : a;
    return (lighter + 0.05) / (darker + 0.05);
  }

  static Color _ensureWhiteContrast(Color color) {
    var result = color;
    var darkenBy = 0.0;
    while (contrastRatio(Colors.white, result) < 4.5 && darkenBy < 0.8) {
      darkenBy += 0.035;
      result = Color.lerp(color, Colors.black, darkenBy) ?? result;
    }
    return result;
  }

  String get hex =>
      '#${seedColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}

/// Единая визуальная система: прохладный светлый фон, мягкие карточки
/// и выбранный пользователем акцент.
class AppTheme {
  const AppTheme._();

  /// Тёмный цвет для белой кнопки на hero-карточке — одинаково читаемый
  /// в светлой и тёмной теме.
  static const Color heroButtonForeground = Color(0xFF17328A);

  static ThemeData light(Color accent) => _build(Brightness.light, accent);

  static ThemeData dark(Color accent) => _build(Brightness.dark, accent);

  static ThemeData _build(Brightness brightness, Color accent) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final background = isDark
        ? const Color(0xFF0B1220)
        : const Color(0xFFF3F6FC);
    final surface = isDark ? const Color(0xFF141F34) : Colors.white;
    final border = isDark ? const Color(0xFF26334D) : const Color(0xFFE1E9F5);
    final muted = isDark ? const Color(0xFF9AA8C2) : const Color(0xFF73809B);

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.7,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: border.withValues(alpha: 0.9),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: TextStyle(color: muted),
        floatingLabelStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: border),
          foregroundColor: scheme.onSurface,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? scheme.surfaceContainerHighest
            : const Color(0xFF17233E),
        contentTextStyle: TextStyle(
          color: isDark ? scheme.onSurface : Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
