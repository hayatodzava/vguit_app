import 'dart:async';

import 'package:flutter/material.dart';

import 'services/notifications/notification_store.dart';
import 'services/notifications/schedule_alarm_scheduler.dart';
import 'services/notifications/schedule_notifier.dart';
import 'screens/settings/update_section.dart';
import 'theme/app_theme.dart';
import 'theme/app_localizations.dart';
import 'theme_controller.dart';
import 'screens/schedule_screen.dart';
import 'screens/rating_screen.dart';
import 'screens/map_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(_prepareBackgroundChecks());
  runApp(const MyApp());
}

/// Готовит уведомления и восстанавливает цепочку будильников.
///
/// Если будильник не сработал (телефон был выключен, приложение обновляли),
/// следующая проверка ставится заново при запуске приложения.
Future<void> _prepareBackgroundChecks() async {
  try {
    await ScheduleNotifier.instance.initialize();
    const store = NotificationStore();
    final settings = await store.loadSettings();
    await const ScheduleAlarmScheduler().apply(settings);
  } catch (error) {
    debugPrint('[startup] фоновые проверки недоступны: $error');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final ThemeController _themeController = ThemeController();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'ВГУИТ Помощник',
          debugShowCheckedModeBanner: false,
          locale: AppLocalizations.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.delegates,
          themeMode: _themeController.themeMode,
          theme: AppTheme.light(_themeController.accentColor),
          darkTheme: AppTheme.dark(_themeController.accentColor),
          home: HomePage(themeController: _themeController),
        );
      },
    );
  }
}

class HomePage extends StatefulWidget {
  final ThemeController themeController;
  const HomePage({super.key, required this.themeController});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  final ValueNotifier<String?> _roomRequest = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    // Молча проверяем обновления после первого кадра: диалог появится,
    // только если на GitHub есть версия новее установленной.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      UpdateFlow.check(context, silent: true);
    });
  }

  Future<void> _openSettings() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(themeController: widget.themeController),
      ),
    );
  }

  void _openMapFromSchedule(String? room) {
    _roomRequest.value = null;
    _roomRequest.value = room;
    setState(() => _currentIndex = 3);
  }

  @override
  void dispose() {
    _roomRequest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom + 84;
    final screens = [
      TodayScreen(
        themeController: widget.themeController,
        isActive: _currentIndex == 0,
        bottomInset: bottomInset,
        onOpenSchedule: () => setState(() => _currentIndex = 1),
        onOpenSettings: _openSettings,
      ),
      ScheduleScreen(bottomInset: bottomInset, onOpenMap: _openMapFromSchedule),
      RatingScreen(bottomInset: bottomInset),
      MapScreen(bottomInset: bottomInset, requestedRoom: _roomRequest),
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(index: _currentIndex, children: screens),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _AppNavigationBar(
              selectedIndex: _currentIndex,
              onSelected: (index) => setState(() => _currentIndex = index),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppNavigationBar extends StatelessWidget {
  const _AppNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = <_NavigationItem>[
    _NavigationItem(
      label: 'Сегодня',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavigationItem(
      label: 'Расписание',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
    ),
    _NavigationItem(
      label: 'Рейтинг',
      icon: Icons.leaderboard_outlined,
      selectedIcon: Icons.leaderboard_rounded,
    ),
    _NavigationItem(
      label: 'Карта',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Container(
        height: 66,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141F34) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark ? const Color(0xFF26334D) : const Color(0xFFE1E9F5),
          ),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : scheme.primary).withValues(
                alpha: isDark ? 0.22 : 0.08,
              ),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var index = 0; index < _items.length; index++)
              Expanded(
                child: _NavigationButton(
                  item: _items[index],
                  selected: index == selectedIndex,
                  onTap: () => onSelected(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavigationItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF96A4BE) : const Color(0xFF8B98AE);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary.withValues(alpha: isDark ? 0.22 : 0.10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: selected ? scheme.primary : muted,
                ),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? scheme.primary : muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
