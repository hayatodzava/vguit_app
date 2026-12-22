import 'package:flutter/material.dart';

import '../models/lesson_display.dart';
import '../models/schedule.dart';

typedef LessonTapCallback = void Function(
  String time,
  List<LessonVariant> variants,
);

/// Расписание одной группы в виде ленты карточек по дням.
///
/// Полная таблица всех групп остаётся альтернативным режимом на экране
/// расписания: сюда попадают только пары выбранной группы.
class ScheduleCardsView extends StatelessWidget {
  const ScheduleCardsView({
    super.key,
    required this.data,
    required this.group,
    this.now,
    this.onLessonTap,
    this.bottomPadding = 0,
  });

  final ScheduleData data;
  final String group;
  final DateTime? now;
  final LessonTapCallback? onLessonTap;
  final double bottomPadding;

  static const _weekdays = <String>[
    'понедельник',
    'вторник',
    'среда',
    'четверг',
    'пятница',
    'суббота',
    'воскресенье',
  ];

  @override
  Widget build(BuildContext context) {
    final current = now ?? DateTime.now();
    final today = _weekdays[current.weekday - 1];
    final dayWidgets = <Widget>[];

    for (final entry in data.lessons.entries) {
      final lessons = <_CardLesson>[];
      for (final time in data.timeSlots) {
        final cell = entry.value[time]?[group];
        if (cell == null || cell.isEmpty) continue;
        final display = describeLesson(cell);
        if (display.variants.isEmpty) continue;
        lessons.add(_CardLesson(time: time, variants: display.variants));
      }
      if (lessons.isEmpty) continue;
      dayWidgets.add(
        _CardsDay(
          day: entry.key,
          isToday: entry.key.toLowerCase() == today,
          lessons: lessons,
          onLessonTap: onLessonTap,
        ),
      );
    }

    if (dayWidgets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'В сохранённом расписании для группы $group пока нет пар.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(12, 4, 12, 28 + bottomPadding),
      children: dayWidgets,
    );
  }
}

class _CardLesson {
  const _CardLesson({required this.time, required this.variants});

  final String time;
  final List<LessonVariant> variants;

  List<String> get timeParts {
    final parts = time
        .replaceAll('.', ':')
        .replaceAll(RegExp(r'\s*[-–—]\s*'), ' — ')
        .trim()
        .split(' — ');
    return parts.length == 2 ? parts : <String>[parts.first];
  }
}

class _CardsDay extends StatelessWidget {
  const _CardsDay({
    required this.day,
    required this.isToday,
    required this.lessons,
    required this.onLessonTap,
  });

  final String day;
  final bool isToday;
  final List<_CardLesson> lessons;
  final LessonTapCallback? onLessonTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 9),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isToday
                        ? scheme.primary
                        : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _capitalize(day),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                if (isToday) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'сегодня',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  '${lessons.length} ${_pluralPairs(lessons.length)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < lessons.length; index++) ...[
            _LessonCard(
              lesson: lessons[index],
              onTap: onLessonTap == null
                  ? null
                  : () => onLessonTap!(
                      lessons[index].time,
                      lessons[index].variants,
                    ),
            ),
            if (index != lessons.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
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
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.lesson, this.onTap});

  final _CardLesson lesson;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final parts = lesson.timeParts;
    final accent = scheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 13, 14, 13),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.92),
          ),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 60,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    parts.first,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (parts.length > 1) ...[
                    const SizedBox(height: 3),
                    Text(
                      parts.last,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              width: 4,
              constraints: const BoxConstraints(minHeight: 38),
              margin: const EdgeInsets.only(right: 11),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (
                    var index = 0;
                    index < lesson.variants.length;
                    index++
                  ) ...[
                    _VariantRow(
                      variant: lesson.variants[index],
                      accent: accent,
                    ),
                    if (index != lesson.variants.length - 1)
                      const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VariantRow extends StatelessWidget {
  const _VariantRow({required this.variant, required this.accent});

  final LessonVariant variant;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subgroup = variant.subgroupLabel;
    final week = variant.weekLabel;
    final subject = Text(
      variant.text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.15,
        color: scheme.onSurface,
      ),
    );
    if (subgroup == null && week == null) return subject;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            if (subgroup != null) _Tag(text: subgroup, accent: accent),
            if (week != null) _Tag(text: week, accent: accent, neutral: true),
          ],
        ),
        const SizedBox(height: 5),
        subject,
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.accent, this.neutral = false});

  final String text;
  final Color accent;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: neutral
            ? scheme.surfaceContainerHighest
            : accent.withValues(alpha: isDark ? 0.22 : 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: neutral
              ? scheme.onSurfaceVariant
              : isDark
              ? Color.lerp(accent, Colors.white, 0.38)
              : accent,
        ),
      ),
    );
  }
}
