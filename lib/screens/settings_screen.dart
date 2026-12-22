import 'package:flutter/material.dart';

import '../models/schedule_notification_settings.dart';
import '../services/cache/cache_store.dart';
import '../services/net.dart';
import '../services/notifications/notification_store.dart';
import '../services/notifications/schedule_alarm_scheduler.dart';
import '../theme_controller.dart';
import '../widgets/error_dialog.dart';
import 'settings/appearance_section.dart';
import 'settings/notification_settings_section.dart';
import 'settings/update_section.dart';

class SettingsScreen extends StatefulWidget {
  final ThemeController themeController;
  const SettingsScreen({super.key, required this.themeController});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const CacheManager _cacheManager = CacheManager();
  static const NotificationStore _notificationStore = NotificationStore();
  static const ScheduleAlarmScheduler _scheduler = ScheduleAlarmScheduler();

  int? _cacheSize;
  bool _cacheBusy = false;

  ScheduleNotificationSettings _notificationSettings =
      const ScheduleNotificationSettings();

  @override
  void initState() {
    super.initState();
    _loadCacheSize();
    _loadNotificationSettings();
  }

  Future<void> _loadNotificationSettings() async {
    try {
      final settings = await _notificationStore.loadSettings();
      if (!mounted) return;
      setState(() => _notificationSettings = settings);
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(context, 'Не удалось прочитать настройки', error);
    }
  }

  Future<void> _saveNotificationSettings(
    ScheduleNotificationSettings settings,
  ) async {
    final previous = _notificationSettings;
    setState(() => _notificationSettings = settings);
    try {
      await _notificationStore.saveSettings(settings);
      final applied = await _scheduler.apply(settings);
      if (_scheduler.isSupported && settings.isComplete && !applied) {
        throw AppException(
          'Не удалось запланировать фоновую проверку. '
          'Проверьте разрешение «Будильники и напоминания».',
        );
      }
    } catch (error) {
      if (!mounted) return;
      try {
        await _notificationStore.saveSettings(previous);
        await _scheduler.apply(previous);
      } catch (_) {
        // Показываем исходную ошибку сохранения/планирования.
      }
      if (!mounted) return;
      setState(() => _notificationSettings = previous);
      showErrorDialog(
        context,
        title: 'Не удалось сохранить уведомления',
        error: error,
      );
    }
  }

  Future<void> _loadCacheSize() async {
    try {
      final size = await _cacheManager.totalSizeBytes();
      if (!mounted) return;
      setState(() => _cacheSize = size);
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(context, 'Не удалось посчитать кэш', error);
    }
  }

  Future<void> _openCacheDialog() async {
    setState(() => _cacheBusy = true);
    List<CacheEntry> entries;
    try {
      entries = await _cacheManager.inspect();
    } catch (error) {
      if (!mounted) return;
      setState(() => _cacheBusy = false);
      showErrorSnackBar(context, 'Не удалось посчитать кэш', error);
      return;
    }
    if (!mounted) return;
    setState(() => _cacheBusy = false);

    final selected = await showDialog<Set<CacheSection>>(
      context: context,
      builder: (_) => _CacheDialog(entries: entries),
    );
    if (!mounted || selected == null || selected.isEmpty) return;

    try {
      final freed = await _cacheManager.clear(selected);
      if (!mounted) return;
      await _loadCacheSize();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              freed == 0
                  ? 'Выбранный кэш уже пуст'
                  : 'Кэш очищен: ${formatBytes(freed)}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(context, 'Не удалось очистить кэш', error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListenableBuilder(
        listenable: widget.themeController,
        builder: (context, _) {
          final scheme = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              const _SectionTitle('Оформление', icon: Icons.palette_outlined),
              _SurfaceCard(
                padding: EdgeInsets.zero,
                child: AppearanceSection(controller: widget.themeController),
              ),
              const _SectionTitle(
                'Уведомления',
                icon: Icons.notifications_none_rounded,
              ),
              _SurfaceCard(
                padding: EdgeInsets.zero,
                child: NotificationSettingsSection(
                  settings: _notificationSettings,
                  onChanged: _saveNotificationSettings,
                ),
              ),
              const _SectionTitle('Данные', icon: Icons.storage_rounded),
              _SurfaceCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: _SettingIcon(
                    icon: Icons.cleaning_services_outlined,
                    color: scheme.primary,
                  ),
                  title: const Text(
                    'Очистить кэш',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _cacheSize == null
                        ? 'Подсчёт размера…'
                        : 'Занято ${formatBytes(_cacheSize!)}',
                  ),
                  trailing: _cacheBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: _cacheBusy ? null : _openCacheDialog,
                ),
              ),
              const _SectionTitle(
                'О приложении',
                icon: Icons.info_outline_rounded,
              ),
              const _SurfaceCard(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    UpdateSection(),
                    Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: _SettingIcon(
                        icon: Icons.school_outlined,
                        color: Color(0xFF0F9B8A),
                      ),
                      title: Text(
                        'ВГУИТ Помощник',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text('Карта, расписание и рейтинг ВГУИТ'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 9),
      child: Row(
        children: [
          Icon(icon, size: 16, color: scheme.primary),
          const SizedBox(width: 7),
          Text(
            text,
            style: TextStyle(
              fontSize: 13,
              letterSpacing: 0.2,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(
        color: isDark ? const Color(0xFF26334D) : const Color(0xFFE1E9F5),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: scheme.primary.withValues(alpha: 0.045),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: Material(
        color: isDark ? const Color(0xFF141F34) : Colors.white,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
  }
}

class _SettingIcon extends StatelessWidget {
  const _SettingIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

/// Окно выбора разделов кэша: у каждого свой вес.
class _CacheDialog extends StatefulWidget {
  const _CacheDialog({required this.entries});

  final List<CacheEntry> entries;

  @override
  State<_CacheDialog> createState() => _CacheDialogState();
}

class _CacheDialogState extends State<_CacheDialog> {
  late final Set<CacheSection> _selected = <CacheSection>{
    for (final entry in widget.entries)
      if (!entry.isEmpty) entry.section,
  };

  int get _selectedSize => widget.entries
      .where((entry) => _selected.contains(entry.section))
      .fold<int>(0, (sum, entry) => sum + entry.sizeBytes);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Text('Очистить кэш'),
      contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in widget.entries)
                CheckboxListTile(
                  value: _selected.contains(entry.section),
                  onChanged: entry.isEmpty
                      ? null
                      : (checked) {
                          setState(() {
                            if (checked == true) {
                              _selected.add(entry.section);
                            } else {
                              _selected.remove(entry.section);
                            }
                          });
                        },
                  title: Text(entry.title),
                  subtitle: Text('${entry.description}\n${entry.sizeLabel}'),
                  isThreeLine: true,
                  secondary: Icon(
                    entry.isEmpty
                        ? Icons.check_circle_outline
                        : Icons.folder_outlined,
                    color: entry.isEmpty ? scheme.outline : null,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Будет удалено: ${formatBytes(_selectedSize)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _selected.isEmpty || _selectedSize == 0
              ? null
              : () => Navigator.of(context).pop(_selected),
          child: const Text('Очистить'),
        ),
      ],
    );
  }
}
