import 'package:flutter/material.dart';

import '../models/lesson_display.dart';

/// Нижний лист с полными деталями пары и переходом к маршруту.
Future<void> showLessonDetailsSheet({
  required BuildContext context,
  required String time,
  required List<LessonVariant> variants,
  required ValueChanged<String?>? onOpenMap,
}) {
  final formattedTime = time
      .replaceAll('.', ':')
      .replaceAll(RegExp(r'\s*[-–—]\s*'), ' — ')
      .trim();
  final rooms = <String?>[
    for (final variant in variants)
      lessonRoomCandidate(<LessonVariant>[variant]),
  ];
  final distinctRooms = rooms.whereType<String>().toSet();
  final hasChoice = distinctRooms.length > 1;
  final commonRoom = lessonRoomCandidate(variants);
  int? selectedIndex;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final selectedRoom = selectedIndex != null
              ? rooms[selectedIndex!]
              : (hasChoice ? null : commonRoom);
          final canOpenMap =
              onOpenMap != null && (!hasChoice || selectedIndex != null);
          final buttonLabel = !canOpenMap
              ? 'Выберите пару для маршрута'
              : selectedRoom == null
              ? 'Открыть карту'
              : 'Маршрут до ауд. $selectedRoom';

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.schedule_rounded,
                          color: scheme.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hasChoice
                                  ? 'Пара · выберите подходящий вариант'
                                  : 'Пара',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              formattedTime,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  for (var index = 0; index < variants.length; index++) ...[
                    _VariantCard(
                      variant: variants[index],
                      room: rooms[index],
                      selected: selectedIndex == index,
                      selectable: onOpenMap != null && hasChoice,
                      onTap: () => setSheetState(() => selectedIndex = index),
                    ),
                  ],
                  if (onOpenMap != null) ...[
                    const SizedBox(height: 5),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: canOpenMap
                            ? () {
                                Navigator.of(sheetContext).pop();
                                onOpenMap(selectedRoom);
                              }
                            : null,
                        icon: Icon(
                          selectedRoom == null && canOpenMap
                              ? Icons.map_outlined
                              : Icons.near_me_outlined,
                          size: 19,
                        ),
                        label: Text(buttonLabel),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _VariantCard extends StatelessWidget {
  const _VariantCard({
    required this.variant,
    required this.room,
    required this.selected,
    required this.selectable,
    required this.onTap,
  });

  final LessonVariant variant;
  final String? room;
  final bool selected;
  final bool selectable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: selected
            ? scheme.primary.withValues(alpha: 0.09)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: selected
              ? scheme.primary.withValues(alpha: 0.55)
              : scheme.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (variant.subgroupLabel != null || variant.weekLabel != null) ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (variant.subgroupLabel != null)
                  _DetailTag(
                    text: variant.subgroupLabel!,
                    color: scheme.primary,
                  ),
                if (variant.weekLabel != null)
                  _DetailTag(
                    text: variant.weekLabel!,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  variant.text,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
              if (selectable) ...[
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 21,
                  color: selected ? scheme.primary : scheme.outline,
                ),
              ],
            ],
          ),
          if (room != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.meeting_room_outlined,
                  size: 15,
                  color: scheme.primary,
                ),
                const SizedBox(width: 5),
                Text(
                  'аудитория $room',
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    if (!selectable) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('lesson-variant-$room-${variant.text.hashCode}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: card,
      ),
    );
  }
}

class _DetailTag extends StatelessWidget {
  const _DetailTag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
