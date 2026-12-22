import 'package:flutter/material.dart';

import 'search_picker_dialog.dart';

/// Боковое меню расписания в визуальной системе нового интерфейса.
class CourseDrawer extends StatelessWidget {
  final String selectedCourse;
  final List<String> courses;
  final ValueChanged<String> onSelected;

  /// Все группы факультета (со всех курсов). Пустой список — выбор недоступен.
  final List<String> groups;

  /// Идёт построение списка групп по файлу факультета.
  final bool groupsLoading;

  /// Курс каждой группы — показывается в диалоге рядом с названием.
  final Map<String, String>? groupCourses;

  /// Выбранная группа; null — показываются все группы.
  final String? selectedGroup;
  final ValueChanged<String?> onGroupSelected;

  const CourseDrawer({
    super.key,
    required this.selectedCourse,
    required this.courses,
    required this.onSelected,
    this.groups = const <String>[],
    this.groupsLoading = false,
    this.groupCourses,
    this.selectedGroup,
    required this.onGroupSelected,
  });

  /// Пункт диалога, означающий «показать все группы».
  static const String allGroupsLabel = 'Все группы';

  Future<void> _pickGroup(BuildContext context) async {
    if (groups.isEmpty) return;
    final chosen = await showSearchPickerDialog<String>(
      context: context,
      title: 'Выберите группу',
      items: <String>[allGroupsLabel, ...groups],
      hint: 'Поиск группы',
      selected: selectedGroup ?? allGroupsLabel,
      labelBuilder: (item) {
        if (item == allGroupsLabel) return item;
        final course = groupCourses?[item];
        return course == null ? item : '$item · $course';
      },
    );
    if (chosen == null) return;
    onGroupSelected(chosen == allGroupsLabel ? null : chosen);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: scheme.surface,
      elevation: 18,
      shadowColor: Colors.black54,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(30)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 10, 10),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        colors: [scheme.primary, scheme.tertiary],
                      ),
                    ),
                    child: const Icon(
                      Icons.school_outlined,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Моя учёба',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Курс и группа для расписания',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Закрыть',
                    icon: const Icon(Icons.close_rounded, size: 21),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 9),
              child: Text(
                'КУРС',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: courses.length,
                separatorBuilder: (_, _) => const SizedBox(height: 7),
                itemBuilder: (context, index) {
                  final course = courses[index];
                  final selected = course == selectedCourse;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onSelected(course),
                      borderRadius: BorderRadius.circular(18),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.primary.withValues(alpha: 0.10)
                              : scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected
                                ? scheme.primary.withValues(alpha: 0.42)
                                : scheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 25,
                              height: 25,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: selected
                                    ? scheme.primary
                                    : Colors.transparent,
                                border: selected
                                    ? null
                                    : Border.all(
                                        color: scheme.outline,
                                        width: 1.8,
                                      ),
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                course,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: selected
                                      ? scheme.primary
                                      : scheme.onSurface,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF18243B)
                    : const Color(0xFFF3F6FC),
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.groups_2_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Группа',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.tonalIcon(
                      onPressed: groupsLoading || groups.isEmpty
                          ? null
                          : () => _pickGroup(context),
                      icon: groupsLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.group_outlined, size: 18),
                      label: Text(
                        groupsLoading
                            ? 'Загружаем группы…'
                            : (selectedGroup ?? allGroupsLabel),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    groupsLoading
                        ? 'Собираем список групп факультета…'
                        : groups.isEmpty
                        ? 'Выберите курс, затем группу'
                        : 'Все группы факультета. Выбор покажет в ленте '
                              'только вашу группу и переключит на нужный курс.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
