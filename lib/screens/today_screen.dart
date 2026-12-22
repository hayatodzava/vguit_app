import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/lesson_display.dart';
import '../models/schedule.dart';
import '../models/schedule_course.dart';
import '../services/net.dart';
import '../services/schedule_cache.dart';
import '../services/schedule_parser.dart';
import '../services/schedule_preferences.dart';
import '../services/schedule_sources.dart';
import '../theme/app_theme.dart';
import '../theme_controller.dart';

/// Стартовый экран «Сегодня»: ближайшая пара по сохранённому расписанию.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.themeController,
    this.isActive = true,
    this.bottomInset = 0,
    this.now,
    this.onOpenSchedule,
    this.onOpenSettings,
  });

  final ThemeController themeController;
  final bool isActive;
  final double bottomInset;

  /// Для тестов и детерминированного превью; по умолчанию — текущее время.
  final DateTime Function()? now;
  final VoidCallback? onOpenSchedule;
  final VoidCallback? onOpenSettings;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  static const _weekdays = <String>[
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];
  static const _months = <String>[
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];

  bool _loading = true;
  String? _error;
  String? _faculty;
  String? _course;
  String? _group;
  DateTime? _updatedAt;
  List<_AgendaItem> _items = const <_AgendaItem>[];
  int _loadGeneration = 0;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Пользователь мог сменить группу в соседней вкладке расписания.
    if (widget.isActive && !oldWidget.isActive) {
      _load(showLoading: false);
    }
  }

  Future<void> _load({bool showLoading = true}) async {
    final generation = ++_loadGeneration;
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      const prefs = SchedulePreferences();
      final savedFaculty = await prefs.loadFaculty();
      final faculty =
          savedFaculty != null &&
              ScheduleSources.faculties.contains(savedFaculty)
          ? savedFaculty
          : 'УИТС';
      final course =
          ScheduleCourse.normalize(await prefs.loadCourse()) ??
          ScheduleCourse.first;
      final group = await prefs.loadGroup();
      if (group == null || group.isEmpty) {
        if (!mounted || generation != _loadGeneration) return;
        setState(() {
          _loading = false;
          _error = null;
          _faculty = faculty;
          _course = course;
          _group = null;
          _items = const <_AgendaItem>[];
        });
        return;
      }

      const cache = ScheduleCache();
      final bytes = await cache.loadBytes(faculty);
      if (bytes == null || bytes.isEmpty) {
        if (!mounted || generation != _loadGeneration) return;
        setState(() {
          _loading = false;
          _error = null;
          _faculty = faculty;
          _course = course;
          _group = group;
          _items = const <_AgendaItem>[];
        });
        return;
      }
      final data = await compute(
        parseScheduleInBackground,
        ScheduleParseRequest(bytes: bytes, sheetName: course, faculty: faculty),
      );
      final updated = await cache.loadUpdatedAt(faculty);
      final items = _agendaFor(data, _now, group);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _error = null;
        _faculty = faculty;
        _course = course;
        _group = group;
        _updatedAt = updated;
        _items = items;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _error = AppException.from(error).message;
        _items = const <_AgendaItem>[];
      });
    }
  }

  List<_AgendaItem> _agendaFor(ScheduleData data, DateTime now, String group) {
    final day = _weekdays[now.weekday - 1];
    final times = data.lessons[day];
    if (times == null) return const <_AgendaItem>[];
    final result = <_AgendaItem>[];
    for (final time in data.timeSlots) {
      final cell = times[time]?[group];
      if (cell == null || cell.isEmpty) continue;
      final display = describeLesson(cell);
      if (display.variants.isEmpty) continue;
      final start = _startMinutes(time);
      if (start == null) continue;
      result.add(
        _AgendaItem(
          time: time,
          startMinutes: start,
          variants: display.variants,
        ),
      );
    }
    result.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    return List<_AgendaItem>.unmodifiable(result);
  }

  static int? _startMinutes(String value) {
    final match = RegExp(r'(\d{1,2})[.:](\d{2})').firstMatch(value);
    if (match == null) return null;
    return int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  static String _prettyTime(String value) => value
      .replaceAll('.', ':')
      .replaceAll(RegExp(r'\s*[-–—]\s*'), ' — ')
      .trim();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = _now;
    final greeting = _greeting(now.hour);
    final agenda = _items;
    final nowMinutes = now.hour * 60 + now.minute;
    _AgendaItem? next;
    for (final item in agenda) {
      if (item.startMinutes >= nowMinutes) {
        next = item;
        break;
      }
    }
    final otherItems = next == null
        ? agenda
        : agenda.where((item) => item != next).toList(growable: false);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              scheme.primary.withValues(alpha: 0.085),
              theme.scaffoldBackgroundColor,
              theme.scaffoldBackgroundColor,
            ],
            stops: const [0, 0.28, 1],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => _load(showLoading: false),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 8, 20, 28 + widget.bottomInset),
              children: [
                _TodayHeader(
                  greeting: greeting,
                  date: _dateLabel(now),
                  onOpenSettings: widget.onOpenSettings,
                ),
                const SizedBox(height: 13),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    if (_group != null)
                      _InfoChip(
                        icon: Icons.school_outlined,
                        label: '$_group · ${_faculty ?? ''}',
                        onTap: widget.onOpenSchedule,
                      ),
                    if (_course != null && !_loading)
                      _InfoChip(
                        icon: Icons.calendar_today_outlined,
                        label: _course!,
                        tinted: true,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 120),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  _MessageCard(
                    icon: Icons.error_outline_rounded,
                    title: 'Не удалось открыть расписание',
                    message: _error!,
                    actionLabel: 'Повторить',
                    onAction: _load,
                  )
                else if (_group == null)
                  _MessageCard(
                    icon: Icons.groups_2_outlined,
                    title: 'Выберите свою группу',
                    message:
                        'Откройте расписание, укажите группу — и здесь '
                        'появится ваша ближайшая пара.',
                    actionLabel: 'Открыть расписание',
                    onAction: widget.onOpenSchedule,
                  )
                else if (_items.isEmpty && _updatedAt == null)
                  _MessageCard(
                    icon: Icons.cloud_download_outlined,
                    title: 'Расписание ещё не загружено',
                    message:
                        'Загрузите его на вкладке «Расписание», после этого '
                        '«Сегодня» будет работать даже без интернета.',
                    actionLabel: 'Открыть расписание',
                    onAction: widget.onOpenSchedule,
                  )
                else if (_items.isEmpty)
                  _MessageCard(
                    icon: Icons.self_improvement_outlined,
                    title: 'Сегодня пар нет',
                    message:
                        'По сохранённому расписанию для группы $_group '
                        'на ${_weekdays[now.weekday - 1].toLowerCase()} '
                        'занятий не найдено.',
                    actionLabel: 'Вся неделя',
                    onAction: widget.onOpenSchedule,
                  )
                else if (next != null)
                  _NextLessonCard(
                    item: next,
                    countdown: _countdown(next.startMinutes, nowMinutes),
                    palette: widget.themeController.accentPalette,
                    onOpenSchedule: widget.onOpenSchedule,
                    onRefresh: () => _load(showLoading: false),
                  )
                else
                  _DayFinishedCard(onOpenSchedule: widget.onOpenSchedule),
                if (!_loading && _error == null && otherItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text(
                        next == null ? 'Все пары сегодня' : 'Ещё сегодня',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${agenda.length} ${_pluralPairs(agenda.length)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  for (var index = 0; index < otherItems.length; index++) ...[
                    _AgendaCard(
                      item: otherItems[index],
                      accent: index.isEven
                          ? scheme.primary
                          : const Color(0xFFEEA847),
                    ),
                    if (index != otherItems.length - 1)
                      const SizedBox(height: 8),
                  ],
                ],
                if (!_loading && _error == null && _updatedAt != null) ...[
                  const SizedBox(height: 14),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_done_outlined,
                          size: 13,
                          color: scheme.primary.withValues(alpha: 0.72),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Данные сохранены ${_formatUpdated(_updatedAt!)}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _greeting(int hour) {
    if (hour < 5) return 'Доброй ночи!';
    if (hour < 12) return 'Доброе утро!';
    if (hour < 18) return 'Добрый день!';
    return 'Добрый вечер!';
  }

  static String _dateLabel(DateTime date) =>
      '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]}';

  static String _countdown(int startMinutes, int nowMinutes) {
    final left = startMinutes - nowMinutes;
    if (left <= 0) return 'идёт сейчас';
    if (left < 60) return 'через $left мин';
    final hours = left ~/ 60;
    final minutes = left % 60;
    return minutes == 0
        ? 'через $hours ч'
        : 'через $hours ч ${minutes.toString().padLeft(2, '0')} мин';
  }

  static String _pluralPairs(int count) {
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return 'пара';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return 'пары';
    }
    return 'пар';
  }

  static String _formatUpdated(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(value.day)}.${two(value.month)} в '
        '${two(value.hour)}:${two(value.minute)}';
  }
}

class _AgendaItem {
  const _AgendaItem({
    required this.time,
    required this.startMinutes,
    required this.variants,
  });

  final String time;
  final int startMinutes;
  final List<LessonVariant> variants;

  String get title => variants.map((variant) => variant.title).join('  ·  ');

  List<String> get timeParts {
    final formatted = _TodayScreenState._prettyTime(time);
    final parts = formatted.split(' — ');
    return parts.length == 2 ? parts : <String>[formatted];
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.greeting,
    required this.date,
    required this.onOpenSettings,
  });

  final String greeting;
  final String date;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(
                  colors: [scheme.primary, scheme.tertiary],
                ),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.24),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Text(
                'В',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Text(
              'ВГУИТ Помощник',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
            const Spacer(),
            if (onOpenSettings != null)
              IconButton(
                onPressed: onOpenSettings,
                tooltip: 'Настройки',
                style: IconButton.styleFrom(
                  backgroundColor: scheme.surface.withValues(alpha: 0.88),
                  side: BorderSide(color: scheme.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(Icons.settings_outlined, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          greeting,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          date,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    this.onTap,
    this.tinted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final chip = Container(
      height: 35,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: tinted
            ? scheme.primary.withValues(alpha: isDark ? 0.20 : 0.10)
            : scheme.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: tinted ? Colors.transparent : scheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: tinted ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: tinted ? scheme.primary : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: chip,
      ),
    );
  }
}

class _NextLessonCard extends StatelessWidget {
  const _NextLessonCard({
    required this.item,
    required this.countdown,
    required this.palette,
    required this.onOpenSchedule,
    required this.onRefresh,
  });

  final _AgendaItem item;
  final String countdown;
  final AccentPalette palette;
  final VoidCallback? onOpenSchedule;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final heroPalette = palette.forHero(theme.brightness);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(29),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [heroPalette.gradientStart, heroPalette.gradientEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.25),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule_rounded, size: 12, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      'СЛЕДУЮЩАЯ ПАРА',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                countdown,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            item.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w700,
              height: 1.15,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              const Icon(
                Icons.schedule_outlined,
                size: 18,
                color: Colors.white70,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  item.timeParts.join(' — '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpenSchedule,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.heroButtonForeground,
                    minimumSize: const Size(0, 44),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.calendar_view_week_outlined, size: 17),
                  label: const Text('Всё расписание'),
                ),
              ),
              const SizedBox(width: 9),
              IconButton(
                onPressed: onRefresh,
                tooltip: 'Обновить',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AgendaCard extends StatelessWidget {
  const _AgendaCard({required this.item, required this.accent});

  final _AgendaItem item;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final parts = item.timeParts;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.9)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parts.first,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (parts.length > 1) ...[
                  const SizedBox(height: 2),
                  Text(
                    'до ${parts.last}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            width: 3,
            height: 34,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              item.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.28,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayFinishedCard extends StatelessWidget {
  const _DayFinishedCard({required this.onOpenSchedule});

  final VoidCallback? onOpenSchedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.task_alt_rounded,
              color: scheme.primary,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'На сегодня занятия завершены',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Можно посмотреть расписание на следующие дни.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onOpenSchedule,
            tooltip: 'Открыть расписание',
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: scheme.primary, size: 24),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.42,
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward_rounded, size: 17),
              label: Text(actionLabel),
            ),
          ],
        ],
      ),
    );
  }
}
