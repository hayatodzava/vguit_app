/// Канонические названия курсов и разбор названий листов расписания.
///
/// В книгах факультетов названия листов отличаются пробелами, регистром
/// и формулировками: «4  курс», «магистры», « + магистры», «Магистры».
/// Внутри приложения и в сохранённых настройках используются только
/// значения из [labels].
class ScheduleCourse {
  const ScheduleCourse._();

  static const String first = '1 курс';
  static const String second = '2 курс';
  static const String third = '3 курс';
  static const String fourth = '4 курс';
  static const String masters = '5 курс + магистры';

  /// Порядок пунктов в выборе курса.
  static const List<String> labels = <String>[
    first,
    second,
    third,
    fourth,
    masters,
  ];

  /// Приводит название листа или сохранённого курса к каноническому виду.
  ///
  /// Возвращает null для незнакомого названия — например, титульного листа.
  static String? normalize(String? raw) {
    if (raw == null) return null;
    final value = raw
        .replaceAll('\u00A0', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase()
        .replaceAll('ё', 'е');
    if (value.isEmpty) return null;

    for (var course = 1; course <= 4; course++) {
      if (value == '$course курс') return '$course курс';
    }
    if (value.contains('магистр')) return masters;
    return null;
  }

  /// Ищет фактическое имя листа для канонического названия курса.
  ///
  /// Если название незнакомо, допускает точное совпадение: так парсер
  /// по-прежнему может явно открыть нестандартный лист.
  static String? resolveSheetName(Iterable<String> sheetNames, String course) {
    for (final name in sheetNames) {
      if (name == course) return name;
    }
    final wanted = normalize(course);
    if (wanted == null) return null;
    for (final name in sheetNames) {
      if (normalize(name) == wanted) return name;
    }
    return null;
  }
}
