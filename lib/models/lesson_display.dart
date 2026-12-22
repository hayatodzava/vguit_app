import 'schedule.dart';

/// Один вариант занятия для показа в карточке.
class LessonVariant {
  const LessonVariant({required this.text, this.subgroupLabel, this.weekLabel});

  final String text;

  /// «1-я подгруппа» / «2-я подгруппа» — только если это различает пару.
  final String? subgroupLabel;

  /// «числитель» / «знаменатель» — если пары по неделям различаются.
  final String? weekLabel;

  String get title {
    final labels = <String>[?subgroupLabel, ?weekLabel];
    return labels.isEmpty ? text : '${labels.join(' · ')}: $text';
  }
}

/// Как показать ячейку расписания в ленте.
class LessonDisplay {
  const LessonDisplay({required this.variants});

  final List<LessonVariant> variants;
}

/// Преобразует ячейку одной группы в понятные варианты занятия.
///
/// Правила для подгрупп:
/// - если занятие есть у обеих подгрупп и оно одинаковое — это общая пара,
///   метка подгруппы не показывается;
/// - если занятие только у одной подгруппы — показывается её номер;
/// - если у подгрупп разные занятия — каждый вариант получает свой номер.
LessonDisplay describeLesson(LessonCell cell) {
  if (!cell.hasSubgroups) {
    return LessonDisplay(
      variants: <LessonVariant>[
        for (final entry in _weekEntries(cell.numerator, cell.denominator))
          LessonVariant(text: entry.text, weekLabel: entry.week),
      ],
    );
  }
  final merged = <String, LessonVariant>{};
  void addWeekEntries(
    String numerator,
    String denominator,
    String subgroupLabel,
  ) {
    for (final entry in _weekEntries(numerator, denominator)) {
      final key = '${entry.week ?? ''}|${entry.text}';
      final existing = merged[key];
      if (existing != null) {
        // Та же пара есть у обеих подгрупп — метка подгруппы не нужна.
        merged[key] = LessonVariant(
          text: existing.text,
          weekLabel: existing.weekLabel,
        );
      } else {
        merged[key] = LessonVariant(
          text: entry.text,
          weekLabel: entry.week,
          subgroupLabel: subgroupLabel,
        );
      }
    }
  }

  addWeekEntries(cell.sub1Num, cell.sub1Den, '1-я подгруппа');
  addWeekEntries(cell.sub2Num, cell.sub2Den, '2-я подгруппа');
  return LessonDisplay(
    variants: List<LessonVariant>.unmodifiable(merged.values),
  );
}

class _WeekEntry {
  const _WeekEntry(this.text, this.week);

  final String text;
  final String? week;
}

List<_WeekEntry> _weekEntries(String rawNumerator, String rawDenominator) {
  final numerator = rawNumerator.trim();
  final denominator = rawDenominator.trim();
  if (numerator.isEmpty && denominator.isEmpty) return const <_WeekEntry>[];
  if (numerator == denominator) {
    return <_WeekEntry>[_WeekEntry(numerator, null)];
  }
  return <_WeekEntry>[
    if (numerator.isNotEmpty) _WeekEntry(numerator, 'числитель'),
    if (denominator.isNotEmpty) _WeekEntry(denominator, 'знаменатель'),
  ];
}

/// Последний числовой токен в названии пары обычно является аудиторией
/// («… Крючков М.С. 141»). Если варианты указывают на разные аудитории,
/// автоматически выбирать цель нельзя — возвращается null.
String? lessonRoomCandidate(Iterable<LessonVariant> variants) {
  final rooms = <String>{};
  for (final variant in variants) {
    final match = RegExp(r'(?:^|\s)(\d{1,3}[a-zA-Zа-яА-ЯёЁ]?)\s*$')
        .firstMatch(variant.text.trim());
    if (match != null) rooms.add(match.group(1)!);
  }
  return rooms.length == 1 ? rooms.single : null;
}
