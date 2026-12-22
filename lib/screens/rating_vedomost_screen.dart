import 'package:flutter/material.dart';

import '../models/rating.dart';
import '../services/net.dart';
import '../services/rating_service.dart';
import '../widgets/error_dialog.dart';

class RatingVedomostScreen extends StatefulWidget {
  final RatingService service;
  final Subject subject;
  final String? highlightRecordBook;

  const RatingVedomostScreen({
    super.key,
    required this.service,
    required this.subject,
    this.highlightRecordBook,
  });

  @override
  State<RatingVedomostScreen> createState() => _RatingVedomostScreenState();
}

class _RatingVedomostScreenState extends State<RatingVedomostScreen> {
  Vedomost? _vedomost;
  bool _loading = true;
  AppException? _error;
  bool _forceServer = false;

  final GlobalKey _myRowKey = GlobalKey();
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  static const double _rowHeight = 44;
  static const double _headerHeight = 78;
  static const double _numWidth = 38;
  static const double _bookWidth = 94;
  static const double _partWidth = 52;
  static const double _ktWidth = 86;
  static const double _extraWidth = 58;
  static const double _ratingWidth = 74;
  static const double _gradeWidth = 78;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_forceServer) {
        final cached = await widget.service.loadVedomostFromCache(
          widget.subject.id,
        );
        if (cached != null) {
          if (!mounted) return;
          setState(() {
            _vedomost = cached.data;
            _loading = false;
          });
          return;
        }
      }
      final fresh = await widget.service.fetchVedomost(widget.subject.id);
      await widget.service.saveVedomostToCache(fresh);
      if (!mounted) return;
      setState(() {
        _vedomost = fresh;
        _forceServer = false;
      });
    } catch (error) {
      if (!mounted) return;
      final exception = AppException.from(error);
      setState(() => _error = exception);
      showErrorDialog(
        context,
        title: 'Не удалось загрузить ведомость',
        error: exception,
        onRetry: () {
          _forceServer = true;
          _load();
        },
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ведомость'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Запросить с сервера',
            onPressed: _loading
                ? null
                : () {
                    _forceServer = true;
                    _load();
                  },
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _vedomost == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _vedomost == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 40,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(_error!.message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  _forceServer = true;
                  _load();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }
    final vedomost = _vedomost;
    if (vedomost == null) {
      return const Center(child: Text('Нет данных'));
    }
    return _buildContent(vedomost);
  }

  StudentRow? _ownRow(Vedomost v) {
    final recordBook = widget.highlightRecordBook;
    if (recordBook == null) return null;
    for (final student in v.students) {
      if (student.recordBook == recordBook) return student;
    }
    return null;
  }

  void _scrollToOwnRow() {
    final target = _myRowKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.32,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _buildContent(Vedomost v) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final own = _ownRow(v);
    final title = v.subjectName.trim().isEmpty
        ? widget.subject.name
        : v.subjectName.trim();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: theme.brightness == Brightness.light
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.045),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.description_outlined,
                        color: scheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.35,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    if (v.groupName.trim().isNotEmpty)
                      _MetaChip(
                        icon: Icons.groups_2_outlined,
                        text: v.groupName.trim(),
                      ),
                    if (v.semester.trim().isNotEmpty ||
                        v.year.trim().isNotEmpty)
                      _MetaChip(
                        icon: Icons.calendar_today_outlined,
                        text: <String>[
                          if (v.semester.trim().isNotEmpty)
                            '${v.semester.trim()} семестр',
                          if (v.year.trim().isNotEmpty) v.year.trim(),
                        ].join(' · '),
                      ),
                    if (v.type.trim().isNotEmpty)
                      _MetaChip(
                        icon: Icons.assignment_turned_in_outlined,
                        text: v.type.trim(),
                      ),
                  ],
                ),
                if (v.teacher.trim().isNotEmpty) ...[
                  const SizedBox(height: 11),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.person_outline_rounded,
                        size: 17,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          v.teacher.trim(),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    Icons.table_rows_outlined,
                    size: 17,
                    color: scheme.primary,
                  ),
                  Text(
                    'Ведомость группы',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${v.students.length} студентов',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (own != null)
                FilledButton.tonalIcon(
                  key: const ValueKey('jump-to-my-row'),
                  onPressed: _scrollToOwnRow,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.my_location_rounded, size: 16),
                  label: const Text('К моей строке'),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: _buildTable(v),
          ),
        ),
      ],
    );
  }

  double _rightWidth(Vedomost v) =>
      v.controlPoints.length * (_partWidth * 4 + _ktWidth) +
      _extraWidth +
      _ratingWidth +
      _gradeWidth;

  Widget _buildTable(Vedomost v) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final border = scheme.outlineVariant.withValues(alpha: 0.8);
    final own = _ownRow(v);
    Color rowColor(int index, StudentRow student) {
      final isOwn = own != null && student.recordBook == own.recordBook;
      if (isOwn) return scheme.primary.withValues(alpha: isDark ? 0.22 : 0.10);
      return index.isEven ? scheme.surface : scheme.surfaceContainerLowest;
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
        color: scheme.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: Scrollbar(
        controller: _vertical,
        child: SingleChildScrollView(
          controller: _vertical,
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Закреплённые колонки: остаются на месте при горизонтальной прокрутке.
              Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(right: BorderSide(color: border)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.32 : 0.07,
                      ),
                      blurRadius: 8,
                      offset: const Offset(3, 0),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: _headerHeight,
                      child: Row(
                        children: [
                          _headerCell('№', _numWidth, isDark: isDark),
                          _headerCell('Зачётка', _bookWidth, isDark: isDark),
                        ],
                      ),
                    ),
                    for (var index = 0; index < v.students.length; index++)
                      _pinnedRow(
                        v.students[index],
                        rowColor(index, v.students[index]),
                        own,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Scrollbar(
                  controller: _horizontal,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 4),
                    child: SizedBox(
                      width: _rightWidth(v),
                      child: Column(
                        children: [
                          SizedBox(
                            height: _headerHeight,
                            child: _rightHeader(v, isDark),
                          ),
                          for (
                            var index = 0;
                            index < v.students.length;
                            index++
                          )
                            _rightRow(
                              v.students[index],
                              rowColor(index, v.students[index]),
                              own,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pinnedRow(StudentRow student, Color background, StudentRow? own) {
    final isOwn = own != null && student.recordBook == own.recordBook;
    return Container(
      key: isOwn ? _myRowKey : null,
      height: _rowHeight,
      color: background,
      child: Row(
        children: [
          _dataCell('${student.number}', _numWidth, isOwn: isOwn),
          _dataCell(student.recordBook, _bookWidth, isOwn: isOwn, bold: isOwn),
        ],
      ),
    );
  }

  Widget _rightRow(StudentRow student, Color background, StudentRow? own) {
    final isOwn = own != null && student.recordBook == own.recordBook;
    return Container(
      height: _rowHeight,
      color: background,
      child: Row(
        children: [
          for (var kt = 0; kt < _controlPointCount; kt++) ...[
            for (var part = 0; part < 4; part++)
              _dataCell(
                (kt * 4 + part) < student.scores.length
                    ? student.scores[kt * 4 + part]
                    : '',
                _partWidth,
                isOwn: isOwn,
              ),
            _dataCell(
              kt < student.ktTotals.length ? student.ktTotals[kt] : '',
              _ktWidth,
              isOwn: isOwn,
              bold: true,
            ),
          ],
          _dataCell('', _extraWidth, isOwn: isOwn),
          _dataCell(
            student.finalRating,
            _ratingWidth,
            isOwn: isOwn,
            bold: true,
          ),
          _dataCell(
            student.grade,
            _gradeWidth,
            isOwn: isOwn,
            bold: true,
            color: _gradeColor(student.grade),
          ),
        ],
      ),
    );
  }

  int get _controlPointCount => _vedomost?.controlPoints.length ?? 0;

  Widget _rightHeader(Vedomost v, bool isDark) {
    const labels = <String>['Лек', 'Пр', 'Лаб', 'Др'];
    return Row(
      children: [
        for (var kt = 0; kt < v.controlPoints.length; kt++) ...[
          for (var part = 0; part < 4; part++)
            _headerBlock(
              _partWidth,
              labels[part],
              subtitle: '${_weightAt(v.controlPoints[kt], part)}%',
              isDark: isDark,
              compact: true,
            ),
          _headerBlock(
            _ktWidth,
            v.controlPoints[kt].name,
            subtitle:
                '${v.controlPoints[kt].date}\nвес ${v.controlPoints[kt].weightPercent}%',
            isDark: isDark,
            compact: true,
          ),
        ],
        _headerBlock(_extraWidth, 'Надбавка', isDark: isDark, compact: true),
        _headerBlock(
          _ratingWidth,
          'Итоговый\nрейтинг',
          isDark: isDark,
          compact: true,
        ),
        _headerBlock(_gradeWidth, 'Оценка', isDark: isDark, compact: true),
      ],
    );
  }

  Widget _headerCell(String text, double width, {required bool isDark}) =>
      _headerBlock(width, text, isDark: isDark);

  Widget _headerBlock(
    double width,
    String title, {
    String? subtitle,
    required bool isDark,
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: width,
      height: _headerHeight,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: isDark ? 0.55 : 0.78),
        border: Border(
          right: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.8),
          ),
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.9),
          ),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onPrimaryContainer,
              fontSize: compact ? 10 : 11.5,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onPrimaryContainer.withValues(alpha: 0.76),
                fontSize: compact ? 8.5 : 10,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dataCell(
    String text,
    double width, {
    bool bold = false,
    bool isOwn = false,
    Color? color,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: _rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: bold || isOwn ? FontWeight.w700 : FontWeight.w400,
          color: color ?? (isOwn ? scheme.primary : scheme.onSurface),
          height: 1.15,
        ),
      ),
    );
  }

  int _weightAt(ControlPoint point, int index) =>
      index < point.weights.length ? point.weights[index] : 0;

  Color? _gradeColor(String grade) {
    final g = grade.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    if (g.contains('отл')) {
      return isDark ? const Color(0xFF74DAB4) : const Color(0xFF16805F);
    }
    if (g.contains('хор')) {
      return isDark ? const Color(0xFFA3BAFF) : const Color(0xFF2F64D6);
    }
    if (g.contains('удовл')) {
      return isDark ? const Color(0xFFFFC677) : const Color(0xFFB16A00);
    }
    if (g.contains('неуд') || g.contains('незач') || g.contains('н/я')) {
      return scheme.error;
    }
    if (g.contains('зачт') || g.contains('зачет') || g.contains('зачёт')) {
      return isDark ? const Color(0xFF65DEC8) : const Color(0xFF0E8678);
    }
    return null;
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: scheme.primary),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
