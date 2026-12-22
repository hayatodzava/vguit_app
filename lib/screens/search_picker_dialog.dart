import 'dart:math' as math;

import 'package:flutter/material.dart';

Future<T?> showSearchPickerDialog<T>({
  required BuildContext context,
  required String title,
  required List<T> items,
  required String hint,
  String Function(T item)? labelBuilder,
  T? selected,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SearchPickerSheet<T>(
      title: title,
      items: items,
      hint: hint,
      labelBuilder: labelBuilder ?? (item) => item.toString(),
      selected: selected,
    ),
  );
}

class _SearchPickerSheet<T> extends StatefulWidget {
  const _SearchPickerSheet({
    required this.title,
    required this.items,
    required this.hint,
    required this.labelBuilder,
    this.selected,
  });

  final String title;
  final List<T> items;
  final String hint;
  final String Function(T item) labelBuilder;
  final T? selected;

  @override
  State<_SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<_SearchPickerSheet<T>> {
  final TextEditingController _controller = TextEditingController();
  late List<T> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.items;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyFilter(String query) {
    final needle = query.trim().toLowerCase();
    setState(() {
      if (needle.isEmpty) {
        _filtered = widget.items;
        return;
      }
      final matching = widget.items
          .where(
            (item) => widget.labelBuilder(item).toLowerCase().contains(needle),
          )
          .toList();
      _filtered = _sortByRelevance(matching, needle);
    });
  }

  List<T> _sortByRelevance(List<T> items, String query) {
    final exact = <T>[];
    final starts = <T>[];
    final contains = <T>[];
    for (final item in items) {
      final label = widget.labelBuilder(item).toLowerCase();
      if (label == query) {
        exact.add(item);
      } else if (label.startsWith(query)) {
        starts.add(item);
      } else {
        contains.add(item);
      }
    }
    int byLength(T a, T b) =>
        widget.labelBuilder(a).length.compareTo(widget.labelBuilder(b).length);
    exact.sort(byLength);
    starts.sort(byLength);
    contains.sort(byLength);
    return <T>[...exact, ...starts, ...contains];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final availableHeight = math.max(
      260.0,
      media.size.height - media.viewInsets.bottom,
    );
    final sheetHeight = math.min(650.0, availableHeight * 0.84);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: sheetHeight,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 10, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Найдено: ${_filtered.length} из ${widget.items.length}',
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
                      icon: const Icon(Icons.close_rounded, size: 22),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    prefixIcon: const Icon(Icons.search_rounded, size: 21),
                    suffixIcon: _controller.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Очистить',
                            onPressed: () {
                              _controller.clear();
                              _applyFilter('');
                            },
                            icon: const Icon(Icons.cancel_rounded, size: 19),
                          ),
                  ),
                  onChanged: _applyFilter,
                ),
              ),
              Expanded(
                child: _filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 38,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Ничего не найдено',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Попробуйте изменить запрос',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: _filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final item = _filtered[index];
                          final isSelected =
                              widget.selected != null &&
                              item == widget.selected;
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(item),
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? scheme.primary.withValues(alpha: 0.10)
                                      : scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? scheme.primary.withValues(alpha: 0.4)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        widget.labelBuilder(item),
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: isSelected
                                              ? scheme.primary
                                              : scheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 20,
                                        color: scheme.primary,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
