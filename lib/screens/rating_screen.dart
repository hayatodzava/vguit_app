import 'package:flutter/material.dart';

import '../models/rating.dart';
import '../services/net.dart';
import '../services/rating_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dropdown_field.dart';
import '../widgets/error_banner.dart';
import '../widgets/error_dialog.dart';
import 'rating_my_scores_screen.dart';
import 'rating_vedomost_screen.dart';
import 'search_picker_dialog.dart';

class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key, this.bottomInset = 0});

  final double bottomInset;

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  final RatingService _service = RatingService();

  List<Faculty> _faculties = const <Faculty>[];
  List<Group> _groups = const <Group>[];
  List<Subject> _subjects = const <Subject>[];

  Faculty? _selectedFaculty;
  Group? _selectedGroup;

  bool _loadingFaculties = false;
  bool _loadingGroups = false;
  bool _loadingSubjects = false;

  AppException? _error;
  DateTime? _lastUpdated;
  String? _recordBook;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  bool get _anyLoading =>
      _loadingFaculties || _loadingGroups || _loadingSubjects;

  Future<void> _bootstrap() async {
    setState(() {
      _loadingFaculties = true;
      _error = null;
    });

    // 1. Факультеты: сначала кэш, потом сеть.
    if (!await _loadFaculties()) {
      if (mounted) setState(() => _loadingFaculties = false);
      return;
    }

    // 2. Восстанавливаем факультет.
    try {
      final savedFacultyId = await _service.loadSelectedFacultyId();
      if (savedFacultyId != null) {
        for (final faculty in _faculties) {
          if (faculty.id == savedFacultyId) _selectedFaculty = faculty;
        }
      }
    } catch (error) {
      _handleError(
        error,
        'Не удалось восстановить факультет',
        showDialog: false,
      );
    }

    // 3. Группы и предметы. Каждый шаг отдельно: если сети нет, но кэш
    //    есть, покажем то, что сохранено, вместо пустого экрана.
    final faculty = _selectedFaculty;
    if (faculty != null) {
      try {
        await _loadGroups(faculty);
      } catch (error) {
        _handleError(error, 'Не удалось загрузить группы', showDialog: false);
      }
      try {
        await _restoreGroup();
        final group = _selectedGroup;
        if (group != null) {
          _recordBook = await _service.loadSelectedRecordBook(group.id);
        }
      } catch (error) {
        _handleError(error, 'Не удалось загрузить предметы', showDialog: false);
      }
    }

    if (mounted) setState(() => _loadingFaculties = false);
  }

  /// Факультеты из кэша или с сайта. false — показать нечего.
  Future<bool> _loadFaculties({bool force = false}) async {
    if (!force) {
      final cached = await _service.loadFacultiesFromCache();
      if (cached != null && cached.data.isNotEmpty) {
        _faculties = cached.data;
        _lastUpdated = cached.updatedAt;
        return true;
      }
    }
    try {
      _faculties = await _service.init();
      await _service.saveFacultiesToCache(_faculties);
      _lastUpdated = DateTime.now();
      return true;
    } catch (error) {
      _handleError(error, 'Не удалось загрузить факультеты');
      return false;
    }
  }

  Future<void> _restoreGroup() async {
    final savedGroupId = await _service.loadSelectedGroupId();
    if (savedGroupId == null) return;
    for (final group in _groups) {
      if (group.id != savedGroupId) continue;
      _selectedGroup = group;
      await _loadSubjects(group);
      return;
    }
  }

  Future<void> _loadGroups(Faculty faculty, {bool force = false}) async {
    if (!force) {
      final cached = await _service.loadGroupsFromCache(faculty.id);
      if (cached != null && cached.data.isNotEmpty) {
        _groups = cached.data;
        _lastUpdated = cached.updatedAt;
        return;
      }
    }
    final result = await _service.selectFaculty(faculty.id);
    _groups = result.groups;
    await _service.saveGroupsToCache(faculty.id, _groups);
  }

  Future<void> _loadSubjects(Group group, {bool force = false}) async {
    if (!force) {
      final cached = await _service.loadSubjectsFromCache(group.id);
      if (cached != null && cached.data.isNotEmpty) {
        _subjects = cached.data;
        _lastUpdated = cached.updatedAt;
        return;
      }
    }
    _subjects = await _service.selectGroup(group.id);
    await _service.saveSubjectsToCache(group.id, _subjects);
  }

  // ─── Действия пользователя ───

  /// Обновление с сервера.
  ///
  /// Кэш заранее не чистим: каждый раздел перезаписывается только после
  /// успешного ответа сайта. Если сети нет, экран остаётся с тем, что
  /// уже сохранено, а не с пустотой.
  Future<void> _refreshAll() async {
    setState(() {
      _loadingFaculties = true;
      _error = null;
    });
    try {
      // 1. Факультеты — обязательно с сервера.
      if (!await _loadFaculties(force: true)) return;
      if (!mounted) return;

      final facultyId = _selectedFaculty?.id;
      if (facultyId != null) {
        Faculty? match;
        for (final faculty in _faculties) {
          if (faculty.id == facultyId) match = faculty;
        }
        if (match == null) {
          // Факультет исчез из списка — сбрасываем выбор, иначе выпадающий
          // список упадёт на значении, которого нет среди пунктов.
          setState(() {
            _selectedFaculty = null;
            _selectedGroup = null;
            _groups = const <Group>[];
            _subjects = const <Subject>[];
            _recordBook = null;
          });
        } else {
          setState(() => _selectedFaculty = match);
        }
      }

      // 2. Группы выбранного факультета.
      final faculty = _selectedFaculty;
      if (faculty == null) return;
      setState(() => _loadingGroups = true);
      await _loadGroups(faculty, force: true);
      if (!mounted) return;
      setState(() {});

      // 3. Предметы выбранной группы.
      final selected = _selectedGroup;
      if (selected != null) {
        // Группа могла исчезнуть из списка (новый учебный год) —
        // тогда сбрасываем выбор вместо запроса, который вернёт ошибку.
        if (_groups.any((group) => group.id == selected.id)) {
          await _loadSubjects(selected, force: true);
        } else {
          await _service.clearSelectedGroup();
          if (mounted) {
            setState(() {
              _selectedGroup = null;
              _recordBook = null;
            });
          }
        }
      }
      if (mounted) setState(() => _lastUpdated = DateTime.now());
    } catch (error) {
      _handleError(error, 'Не удалось обновить рейтинг');
    } finally {
      if (mounted) {
        setState(() {
          _loadingFaculties = false;
          _loadingGroups = false;
        });
      }
    }
  }

  Future<void> _selectFaculty(Faculty? faculty) async {
    if (faculty == null) return;
    setState(() {
      _selectedFaculty = faculty;
      _selectedGroup = null;
      _groups = const <Group>[];
      _subjects = const <Subject>[];
      _recordBook = null;
      _error = null;
      _loadingGroups = true;
    });
    try {
      await _service.saveSelectedFacultyId(faculty.id);
      await _service.clearSelectedGroup();
      await _loadGroups(faculty);
    } catch (error) {
      _handleError(error, 'Не удалось загрузить группы');
    } finally {
      if (mounted) setState(() => _loadingGroups = false);
    }
  }

  Future<void> _selectGroup(Group group) async {
    setState(() {
      _selectedGroup = group;
      _subjects = const <Subject>[];
      _recordBook = null;
      _error = null;
      _loadingSubjects = true;
    });
    try {
      await _service.saveSelectedGroupId(group.id);
      await _loadSubjects(group);
      final savedRecordBook = await _service.loadSelectedRecordBook(group.id);
      if (mounted) setState(() => _recordBook = savedRecordBook);
    } catch (error) {
      _handleError(error, 'Не удалось загрузить предметы');
    } finally {
      if (mounted) setState(() => _loadingSubjects = false);
    }
  }

  void _openVedomost(Subject subject) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RatingVedomostScreen(
          service: _service,
          subject: subject,
          highlightRecordBook: _recordBook,
        ),
      ),
    );
  }

  Future<void> _openMyScores({bool forcePicker = false}) async {
    if (_selectedGroup == null || _subjects.isEmpty) return;

    setState(() => _loadingSubjects = true);
    List<String> recordBooks = const <String>[];
    try {
      final first = await _loadOrFetchVedomost(_subjects.first.id);
      recordBooks = first.students
          .map((student) => student.recordBook)
          .where((book) => book.isNotEmpty)
          .toList(growable: false);
    } catch (error) {
      if (mounted) {
        _handleError(error, 'Не удалось получить список зачёток');
        setState(() => _loadingSubjects = false);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _loadingSubjects = false);

    String? chosen;
    final saved = _recordBook;
    if (!forcePicker && saved != null && recordBooks.contains(saved)) {
      chosen = saved;
    } else {
      chosen = await showSearchPickerDialog<String>(
        context: context,
        title: 'Выберите номер зачётки',
        items: recordBooks,
        hint: 'Введите номер зачётки',
        selected: saved,
      );
    }
    final group = _selectedGroup;
    if (!mounted || chosen == null || group == null) return;
    final recordBook = chosen;

    await _service.saveSelectedRecordBook(group.id, recordBook);

    if (!mounted) return;
    setState(() => _recordBook = recordBook);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RatingMyScoresScreen(
          service: _service,
          subjects: _subjects,
          recordBook: recordBook,
          groupName: group.name,
        ),
      ),
    );
  }

  Future<Vedomost> _loadOrFetchVedomost(String subjectId) async {
    final cached = await _service.loadVedomostFromCache(subjectId);
    if (cached != null) return cached.data;
    final fresh = await _service.fetchVedomost(subjectId);
    await _service.saveVedomostToCache(fresh);
    return fresh;
  }

  /// Показывает ошибку плашкой и, если нужно, диалогом.
  ///
  /// Для второстепенных шагов (группы, предметы) хватает плашки: экран
  /// уже что-то показывает из кэша, и закрывать его диалогом не надо.
  void _handleError(Object error, String title, {bool showDialog = true}) {
    final exception = AppException.from(error);
    if (!mounted) return;
    setState(() => _error = exception);
    if (showDialog) {
      showErrorDialog(context, title: title, error: exception);
    }
  }

  // ─── UI ───

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Рейтинг'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить с сервера',
            onPressed: _anyLoading ? null : _refreshAll,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildHeader(),
          if (_error != null) ErrorBanner(error: _error!, onRetry: _refreshAll),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppDropdownField<Faculty>(
            value: _selectedFaculty,
            items: _faculties,
            label: 'Факультет',
            leadingIcon: Icons.school_outlined,
            labelBuilder: (faculty) => faculty.name,
            onChanged: _anyLoading ? null : _selectFaculty,
          ),
          const SizedBox(height: 8),
          AppPickerField(
            label: 'Группа',
            value: _selectedGroup?.name,
            placeholder: 'Выбрать группу',
            leadingIcon: Icons.groups_2_outlined,
            onTap: _groups.isEmpty || _anyLoading
                ? null
                : () async {
                    final chosen = await showSearchPickerDialog<Group>(
                      context: context,
                      title: 'Выберите группу',
                      items: _groups,
                      hint: 'Поиск группы',
                      labelBuilder: (group) => group.name,
                      selected: _selectedGroup,
                    );
                    if (chosen != null) await _selectGroup(chosen);
                  },
          ),
          const SizedBox(height: 8),
          if (_subjects.isNotEmpty) _buildRecordBookCard(),
          const SizedBox(height: 6),
          if (_lastUpdated != null)
            Text(
              'Обновлено: ${_formatDt(_lastUpdated!)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _buildRecordBookCard() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = AccentPalette.fromColor(scheme.primary)
        .forHero(theme.brightness);
    final hasRecordBook = _recordBook != null;
    final radius = BorderRadius.circular(24);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.gradientStart, palette.gradientEnd],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  key: const ValueKey('open-my-record-book'),
                  onTap: _anyLoading ? null : _openMyScores,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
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
                                hasRecordBook
                                    ? '№ ${_recordBook!}'
                                    : 'Открыть свои оценки',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hasRecordBook
                                    ? 'Все предметы и контрольные точки'
                                    : 'Выберите свой номер один раз',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.80),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Icon(
                            hasRecordBook
                                ? Icons.arrow_forward_rounded
                                : Icons.search_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (hasRecordBook) ...[
                  Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  InkWell(
                    key: const ValueKey('change-record-book'),
                    onTap: _anyLoading
                        ? null
                        : () => _openMyScores(forcePicker: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.swap_horiz_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Выбрать другой номер зачётки',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.94),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildBody() {
    if (_anyLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_selectedFaculty == null) {
      return const Center(
        child: Text('Выберите факультет', style: TextStyle(fontSize: 16)),
      );
    }
    if (_selectedGroup == null) {
      return const Center(
        child: Text('Выберите группу', style: TextStyle(fontSize: 16)),
      );
    }
    if (_subjects.isEmpty) {
      return const Center(
        child: Text('У группы нет предметов', style: TextStyle(fontSize: 16)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Text(
            'Ведомости группы',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(12, 0, 12, 26 + widget.bottomInset),
            itemCount: _subjects.length,
            separatorBuilder: (_, _) => const SizedBox(height: 9),
            itemBuilder: (context, index) {
              final subject = _subjects[index];
              final scheme = Theme.of(context).colorScheme;
              final isExam = subject.type.toLowerCase().contains('экзамен');
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openVedomost(subject),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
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
                            isExam
                                ? Icons.assignment_outlined
                                : Icons.fact_check_outlined,
                            color: scheme.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subject.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                subject.type,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (subject.closed)
                          Tooltip(
                            message: 'Ведомость закрыта',
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          )
                        else
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 22,
                            color: scheme.onSurfaceVariant,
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
    );
  }

  String _formatDt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year} '
        '${two(d.hour)}:${two(d.minute)}';
  }
}
