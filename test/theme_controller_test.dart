import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vguit_app/screens/settings/appearance_section.dart';
import 'package:vguit_app/screens/settings_screen.dart';
import 'package:vguit_app/theme/app_theme.dart';
import 'package:vguit_app/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('по умолчанию включены системная тема и синий акцент', () async {
    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    expect(controller.themeMode, ThemeMode.system);
    expect(controller.accent, AppAccent.blue);
    expect(controller.accentColor, AppAccent.blue.seedColor);
    expect(controller.hasCustomAccent, isFalse);
  });

  test('тема и акцент сохраняются и восстанавливаются', () async {
    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    await controller.setThemeMode(ThemeMode.dark);
    await controller.setAccent(AppAccent.emerald);

    final restored = ThemeController();
    addTearDown(restored.dispose);
    await restored.ready;

    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.accent, AppAccent.emerald);
    expect(restored.accentColor, AppAccent.emerald.seedColor);
  });

  test('неизвестные сохранённые значения безопасно сбрасываются', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'sepia',
      'accent_color': 'not-a-color',
    });
    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    expect(controller.themeMode, ThemeMode.system);
    expect(controller.accent, AppAccent.blue);
  });

  test('темы и акценты дают разные цветовые схемы', () {
    final blueLight = AppTheme.light(AppAccent.blue.seedColor);
    final emeraldLight = AppTheme.light(AppAccent.emerald.seedColor);
    final blueDark = AppTheme.dark(AppAccent.blue.seedColor);

    expect(blueLight.brightness, Brightness.light);
    expect(blueDark.brightness, Brightness.dark);
    expect(
      blueLight.colorScheme.primary,
      isNot(emeraldLight.colorScheme.primary),
    );
    expect(blueLight.colorScheme.primary, isNot(blueDark.colorScheme.primary));
  });

  test(
    'произвольный цвет сохраняется и сбрасывается при выборе готового',
    () async {
      final controller = ThemeController();
      addTearDown(controller.dispose);
      await controller.ready;
      const custom = Color(0xFF2AB7A9);

      await controller.setCustomAccent(custom);
      expect(controller.hasCustomAccent, isTrue);
      expect(controller.accentColor, custom);
      expect(controller.accentPalette.hex, '#2AB7A9');
      expect(controller.accentLabel, 'Свой цвет');

      final restored = ThemeController();
      addTearDown(restored.dispose);
      await restored.ready;
      expect(restored.hasCustomAccent, isTrue);
      expect(restored.accentColor, custom);

      await restored.setAccent(AppAccent.rose);
      expect(restored.hasCustomAccent, isFalse);
      expect(restored.accentColor, AppAccent.rose.seedColor);

      final afterPreset = ThemeController();
      addTearDown(afterPreset.dispose);
      await afterPreset.ready;
      expect(afterPreset.hasCustomAccent, isFalse);
      expect(afterPreset.accent, AppAccent.rose);
    },
  );

  test('hero-карточка и её белая кнопка читаемы во всех темах', () {
    for (final brightness in Brightness.values) {
      for (final accent in AppAccent.values) {
        final palette = AccentPalette.fromPreset(accent).forHero(brightness);
        expect(
          AccentPalette.contrastRatio(Colors.white, palette.gradientStart),
          greaterThanOrEqualTo(4.5),
          reason: '${accent.id}, $brightness, начало градиента',
        );
        expect(
          AccentPalette.contrastRatio(Colors.white, palette.gradientEnd),
          greaterThanOrEqualTo(4.5),
          reason: '${accent.id}, $brightness, конец градиента',
        );
      }
      expect(
        AccentPalette.contrastRatio(
          Colors.white,
          AppTheme.heroButtonForeground,
        ),
        greaterThanOrEqualTo(4.5),
      );
    }
    for (final custom in const <Color>[
      Color(0xFFFFFFFF),
      Color(0xFFFFF176),
      Color(0xFF64D8CB),
      Color(0xFF7C4DFF),
      Color(0xFF475569),
    ]) {
      for (final brightness in Brightness.values) {
        final palette = AccentPalette.fromColor(custom).forHero(brightness);
        expect(
          AccentPalette.contrastRatio(Colors.white, palette.gradientEnd),
          greaterThanOrEqualTo(4.5),
          reason: '$custom, $brightness',
        );
      }
    }
  });

  testWidgets('нажатие на акцент сразу меняет тему приложения', (tester) async {
    tester.view.physicalSize = const Size(1170, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.light(controller.accentColor),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppearanceSection(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final before = Theme.of(tester.element(find.text('Акцент')))
        .colorScheme
        .primary;
    expect(controller.accent, AppAccent.blue);

    await tester.tap(find.text('Изумрудный'));
    await tester.pumpAndSettle();

    expect(controller.accent, AppAccent.emerald);
    final after = Theme.of(tester.element(find.text('Акцент')))
        .colorScheme
        .primary;
    expect(after, isNot(before));
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('экран настроек помещается на телефоне и меняет акцент', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.light(controller.accentColor),
          darkTheme: AppTheme.dark(controller.accentColor),
          home: SettingsScreen(themeController: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Оформление'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Изумрудный'));
    await tester.pumpAndSettle();

    expect(controller.accent, AppAccent.emerald);
    expect(tester.takeException(), isNull);
  });

  testWidgets('свой цвет выбирается на палитре и применяется сразу', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ThemeController();
    addTearDown(controller.dispose);
    await controller.ready;
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.light(controller.accentColor),
          home: SettingsScreen(themeController: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final open = find.byKey(const ValueKey('open-custom-accent'));
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();

    expect(find.text('Свой акцент'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final hueBar = find.byKey(const ValueKey('accent-hue-bar'));
    await tester.drag(hueBar, const Offset(110, 0));
    await tester.pump();
    final svPad = find.byKey(const ValueKey('accent-sv-pad'));
    final delta = Offset(
      tester.getSize(svPad).width * 0.35,
      tester.getSize(svPad).height * 0.55,
    );
    await tester.tapAt(tester.getTopLeft(svPad) + delta);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('apply-custom-accent')));
    await tester.pumpAndSettle();

    expect(controller.hasCustomAccent, isTrue);
    expect(controller.accentColor, isNot(AppAccent.blue.seedColor));
    expect(find.textContaining('Свой цвет · #'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
