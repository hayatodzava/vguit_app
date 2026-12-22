import 'package:flutter/material.dart';

import '../models/rating.dart';
import '../services/rating_service.dart';
import '../theme/app_theme.dart';
import '../widgets/error_dialog.dart';
import 'rating_vedomost_screen.dart';

class RatingMyScoresScreen extends StatefulWidget {
  final RatingService service;
  final List<Subject> subjects;
  final String recordBook;
  final String groupName;

  const RatingMyScoresScreen({
    super.key,
    required this.service,
    required this.subjects,
    required this.recordBook,
    required this.groupName,
  });

  @override
  State<RatingMyScoresScreen> createState() => _RatingMyScoresScreenState();
}

class _RatingMyScoresScreenState extends State<RatingMyScoresScreen> {
  /// Сколько ведомостей качаем одновременно.
  static const int _parallelism = 4;

  List<MyScore> _scores = const <MyScore>[];
  int _loaded = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll({bool forceServer = false}) async {
    final subjects = widget.subjects;
    setState(() {
      _loading = true;
      _scores = const <MyScore>[];
      _loaded = 0;
    });

    final results = List<MyScore?>.filled(subjects.length, null);
    final failures = <Object>[];
    var nextIndex = 0;
    var completed = 0;

    Future<void> worker() async {
      while (true) {
        final index = nextIndex;
        if (index >= subjects.length) return;
        nextIndex = index + 1;

        final subject = subjects[index];
        try {
          final vedomost = await _fetch(subject, forceServer);
          final row = vedomost.students.firstWhere(
            (student) => student.recordBook == widget.recordBook,
            orElse: () => const StudentRow(
              number: 0,
              recordBook: '',
              scores: <String>[],
              ktTotals: <String>[],
              finalRating: '',
              grade: '',
            ),
          );
          if (row.recordBook.isNotEmpty) {
            results[index] = MyScore(
              subject: subject,
              totalRating: row.finalRating,
              grade: row.grade,
              ktTotals: row.ktTotals,
            );
          }
        } catch (error) {
          failures.add(error);
        }

        completed++;
        if (!mounted) return;
        setState(() {
          _scores = results.whereType<MyScore>().toList(growable: false);
          _loaded = completed;
        });
      }
    }

    await Future.wait(<Future<void>>[
      for (var i = 0; i < _parallelism; i++) worker(),
    ]);

    if (!mounted) return;
    setState(() => _loading = false);

    if (failures.isNotEmpty) {
      showErrorDialog(
        context,
        title: failures.length == 1
            ? 'Не удалось загрузить ведомость'
            : 'Не удалось загрузить часть ведомостей '
                  '(${failures.length} из ${subjects.length})',
        error: failures.first,
        onRetry: () => _loadAll(forceServer: forceServer),
      );
    }
  }

  Future<Vedomost> _fetch(Subject subject, bool forceServer) async {
    if (!forceServer) {
      final cached = await widget.service.loadVedomostFromCache(subject.id);
      if (cached != null) return cached.data;
    }
    final fresh = await widget.service.fetchVedomost(subject.id);
    await widget.service.saveVedomostToCache(fresh);
    return fresh;
  }

  void _openVedomost(Subject subject) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RatingVedomostScreen(
          service: widget.service,
          subject: subject,
          highlightRecordBook: widget.recordBook,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Моя зачётка'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
            onPressed: _loading ? null : () => _loadAll(forceServer: true),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              scheme.primary.withValues(alpha: 0.075),
              theme.scaffoldBackgroundColor,
            ],
            stops: const [0, 0.3],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            _RecordSummaryCard(
              recordBook: widget.recordBook,
              groupName: widget.groupName,
              loaded: _loaded,
              total: widget.subjects.length,
              loading: _loading,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Text(
                  'Предметы',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const Spacer(),
                Text(
                  _scores.isEmpty
                      ? '${widget.subjects.length} в ведомости'
                      : '${_scores.length} с оценками',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_scores.isEmpty && _loading)
              Padding(
                padding: const EdgeInsets.only(top: 54),
                child: Column(
                  children: [
                    CircularProgressIndicator(color: scheme.primary),
                    const SizedBox(height: 14),
                    Text(
                      'Загружаем оценки…',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else if (_scores.isEmpty)
              _EmptyScoresCard(recordBook: widget.recordBook)
            else ...[
              for (final score in _scores) ...[
                _ScoreCard(
                  score: score,
                  onTap: () => _openVedomost(score.subject),
                ),
                const SizedBox(height: 9),
              ],
              if (_loading)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Загружаем остальные ведомости…',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecordSummaryCard extends StatelessWidget {
  const _RecordSummaryCard({
    required this.recordBook,
    required this.groupName,
    required this.loaded,
    required this.total,
    required this.loading,
  });

  final String recordBook;
  final String groupName;
  final int loaded;
  final int total;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = AccentPalette.fromColor(scheme.primary)
        .forHero(theme.brightness);
    final progress = total == 0 ? 0.0 : loaded / total;
    final status = loading
        ? 'Загружено $loaded из $total'
        : total > 0 && loaded == total
        ? 'Все ведомости загружены'
        : 'Загружено $loaded из $total';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.gradientStart, palette.gradientEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.24),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.school_outlined,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'МОЯ ЗАЧЁТКА',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '№ $recordBook',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.groups_2_outlined,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.76),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            groupName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  status,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.score, required this.onTap});

  final MyScore score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isExam = score.subject.type.toLowerCase().contains('экзамен');
    final rating = _numericRating(score.totalRating);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('my-score-${score.subject.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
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
                      isExam
                          ? Icons.assignment_outlined
                          : Icons.fact_check_outlined,
                      color: scheme.primary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          score.subject.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          score.subject.type,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _GradeBadge(grade: score.grade),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ИТОГОВЫЙ РЕЙТИНГ',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          score.totalRating.isEmpty ? '—' : score.totalRating,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            height: 1.05,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rating != null) ...[
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'из 100',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: rating / 100,
                              minHeight: 6,
                              backgroundColor: scheme.surfaceContainerHighest,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              if (score.ktTotals.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (var i = 0; i < score.ktTotals.length; i++)
                      _KtChip(index: i, value: score.ktTotals[i]),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Открыть ведомость',
                    style: TextStyle(
                      color: scheme.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.primary,
                    size: 19,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static double? _numericRating(String raw) {
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null || value < 0 || value > 100) return null;
    return value;
  }
}

class _KtChip extends StatelessWidget {
  const _KtChip({required this.index, required this.value});

  final int index;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'КТ ${index + 1}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value.trim().isEmpty ? '—' : value.trim(),
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _GradeBadge extends StatelessWidget {
  const _GradeBadge({required this.grade});

  final String grade;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final g = grade.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final Color foreground;
    final Color background;
    if (g.isEmpty) {
      foreground = scheme.onSurfaceVariant;
      background = scheme.surfaceContainerHighest;
    } else if (g.contains('неуд') || g.contains('незач') || g.contains('н/я')) {
      foreground = isDark ? const Color(0xFFFF9CAA) : const Color(0xFFB9364D);
      background = foreground.withValues(alpha: isDark ? 0.18 : 0.11);
    } else if (g.contains('отл')) {
      foreground = isDark ? const Color(0xFF76D7B2) : const Color(0xFF147A62);
      background = foreground.withValues(alpha: isDark ? 0.18 : 0.11);
    } else if (g.contains('зачт') ||
        g.contains('зачет') ||
        g.contains('зачёт')) {
      foreground = isDark ? const Color(0xFF5ED9C3) : const Color(0xFF0E8678);
      background = foreground.withValues(alpha: isDark ? 0.18 : 0.11);
    } else if (g.contains('хор')) {
      foreground = isDark ? const Color(0xFFA2B9FF) : const Color(0xFF2851C0);
      background = foreground.withValues(alpha: isDark ? 0.18 : 0.11);
    } else if (g.contains('удовл')) {
      foreground = isDark ? const Color(0xFFFFC77A) : const Color(0xFFA56200);
      background = foreground.withValues(alpha: isDark ? 0.18 : 0.12);
    } else {
      foreground = scheme.onSurfaceVariant;
      background = scheme.surfaceContainerHighest;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        grade.isEmpty ? 'Нет оценки' : grade,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyScoresCard extends StatelessWidget {
  const _EmptyScoresCard({required this.recordBook});

  final String recordBook;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.search_off_rounded,
              color: scheme.primary,
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Оценок пока нет',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'В загруженных ведомостях не нашлось строки для зачётки '
            '№ $recordBook. Возможно, оценки ещё не выставлены.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
