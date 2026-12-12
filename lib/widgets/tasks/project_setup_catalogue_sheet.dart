import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/syllabus.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../animations/apple_pressable.dart';
import '../curriculum/subject_sketch_icon.dart';
import 'project_setup_icon.dart';

/// Modal catalogue allowing users to create either a "Module based"
/// or "Self Study" project with progressive disclosure steps.
class ProjectSetupCatalogueSheet extends ConsumerStatefulWidget {
  const ProjectSetupCatalogueSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ProjectSetupCatalogueSheet(),
    );
  }

  @override
  ConsumerState<ProjectSetupCatalogueSheet> createState() =>
      _ProjectSetupCatalogueSheetState();
}

class _ProjectSetupCatalogueSheetState
    extends ConsumerState<ProjectSetupCatalogueSheet> {
  // Mode: null | 'module' | 'self_study'
  String? _selectedMode;
  bool _isModeExpanded = true;

  // Selections
  Subject? _selectedSubject;
  Chapter? _selectedUnit;
  DateTime? _selectedDeadline;
  int _perDayModules = 2;

  // Progressive collapsing states
  bool _isSubjectCollapsed = false;
  bool _isUnitCollapsed = false;

  // Self study specific
  bool _isGeneralStudy = false;
  final TextEditingController _customTitleController = TextEditingController();

  // Custom project tasks added during creation
  final List<({String title, DateTime? dueDate})> _initialCustomTasks = [];
  final TextEditingController _initialTaskTitleController = TextEditingController();
  DateTime? _initialTaskDueDate;

  bool _isCreating = false;

  @override
  void dispose() {
    _customTitleController.dispose();
    _initialTaskTitleController.dispose();
    super.dispose();
  }

  String _formatDynamicGuide() {
    if (_selectedMode != 'module' || _selectedUnit == null) return '';
    final videos = _selectedUnit!.videos;
    if (videos.isEmpty) return 'No video modules in this unit';
    final completed = ref.read(appStateProvider).valueOrNull?.currentEdition.completedVideos ?? const {};
    final totalModules = videos.where((video) => !completed.containsKey(video.id)).length;
    if (totalModules == 0) return 'All modules in this unit are complete';

    final dayStartHour =
        ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5;
    final today = MetricsService.studyDayDate(dayStartHour);

    if (_selectedDeadline != null) {
      final deadline = _selectedDeadline!;
      final days = DateTime.utc(deadline.year, deadline.month, deadline.day)
              .difference(DateTime.utc(today.year, today.month, today.day))
              .inDays +
          1;
      if (days <= 0) {
        return '$totalModules modules · Deadline must be in the future';
      }
      final neededPace = (totalModules / days).ceil();
      final deadlineStr = DateFormat('dd MMM').format(_selectedDeadline!);
      return '$totalModules modules across $days days · ~$neededPace per day by $deadlineStr';
    } else {
      final pace = _perDayModules > 0 ? _perDayModules : 1;
      final daysNeeded = (totalModules / pace).ceil();
      final finishDate = today.add(Duration(days: daysNeeded - 1));
      final dateStr = DateFormat('dd MMM').format(finishDate);
      return '$totalModules modules at $pace/day · Finishes in $daysNeeded days ($dateStr)';
    }
  }

  Widget _reviewDetail(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(label, style: TasksTheme.bodySmall)),
          Flexible(child: Text(value, textAlign: TextAlign.end, style: TasksTheme.bodySmall.copyWith(color: TasksTheme.textPrimary, fontWeight: FontWeight.w600))),
        ]),
      );

  Future<void> _handleConfirm() async {
    if (!_canConfirm()) return;

    final customName = _customTitleController.text.trim();
    final subjectName = _selectedSubject?.displayName ?? 'General study';
    final reviewName = _selectedMode == 'module'
        ? '$subjectName · ${_selectedUnit!.name}'
        : customName.isNotEmpty
            ? customName
            : _isGeneralStudy
                ? 'General Study'
                : _selectedUnit != null
                    ? '$subjectName · ${_selectedUnit!.name}'
                    : '$subjectName Study';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: TasksTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TasksTheme.radiusCard)),
        child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Review project', style: TasksTheme.headlineMedium),
              const SizedBox(height: 16),
              Text(reviewName, style: AppTheme.headingStyle(fontSize: 23, height: 1.1)),
              const SizedBox(height: 10),
              Text(
                _selectedMode == 'module' ? 'From library' : 'My own plan',
                style: TasksTheme.bodySmall,
              ),
              if (_selectedDeadline != null || _selectedMode == 'module' || _initialCustomTasks.isNotEmpty || (_selectedMode == 'self_study' && customName.isNotEmpty)) ...[
                const SizedBox(height: 16),
                Divider(color: TasksTheme.divider),
                const SizedBox(height: 8),
                if (_selectedMode == 'self_study' && customName.isNotEmpty)
                  _reviewDetail('Subject', _isGeneralStudy ? 'General study' : subjectName),
                if (_selectedMode == 'self_study' && customName.isNotEmpty && _selectedUnit != null)
                  _reviewDetail('Unit', _selectedUnit!.name),
                if (_selectedDeadline != null)
                  _reviewDetail('Deadline', DateFormat('d MMM yyyy').format(_selectedDeadline!)),
                if (_selectedMode == 'module' && _selectedDeadline == null)
                  _reviewDetail('Daily pace', '$_perDayModules modules'),
                if (_initialCustomTasks.isNotEmpty && _selectedMode == 'self_study')
                  _reviewDetail('Tasks', '${_initialCustomTasks.length}'),
              ],
              const SizedBox(height: 18),
              Row(children: [
                TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Back')),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppTheme.accentPrimary, foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Create project'),
                ),
              ]),
            ],
          ),
        ),
        ),
      ),
    );
    if (confirmed != true || !mounted || _isCreating) return;

    String? createdProjectId;
    try {
    if (_selectedMode == 'module') {
      if (_selectedSubject == null || _selectedUnit == null) return;
      setState(() => _isCreating = true);

      final notifier = ref.read(tasksHubProvider.notifier);
      final project = await notifier.createModuleProject(
        name: '${_selectedSubject!.displayName} · ${_selectedUnit!.name}',
        subjectId: _selectedSubject!.id,
        subjectName: _selectedSubject!.displayName,
        unitName: _selectedUnit!.name,
        videos: _selectedUnit!.videos,
        deadline: _selectedDeadline,
        perDayModules: _perDayModules,
      );
      createdProjectId = project.id;

      if (mounted) {
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        router.push('/tasks/project/${project.id}');
      }
    } else if (_selectedMode == 'self_study') {
      setState(() => _isCreating = true);

      final subjectId = _isGeneralStudy ? 'general' : (_selectedSubject?.id ?? 'general');
      final subjectName = _isGeneralStudy
          ? 'General Study'
          : (_selectedSubject?.displayName ?? 'General Study');
      final unitName = _selectedUnit?.name;

      final customName = _customTitleController.text.trim();
      final projectName = customName.isNotEmpty
          ? customName
          : (_isGeneralStudy
              ? 'General Study'
              : (unitName != null
                  ? '$subjectName · $unitName'
                  : '$subjectName Study'));

      final notifier = ref.read(tasksHubProvider.notifier);
      final project = await notifier.createSelfStudyProject(
        name: projectName,
        subjectId: subjectId,
        subjectName: subjectName,
        unitName: unitName,
        deadline: _selectedDeadline,
      );
      createdProjectId = project.id;

      // Create initial tasks if any were added
      if (_initialCustomTasks.isNotEmpty) {
        final now = DateTime.now();
        final tasks = _initialCustomTasks.asMap().entries.map((entry) {
          final idx = entry.key;
          final t = entry.value;
          return TaskItem(
            id: 'task_${now.microsecondsSinceEpoch}_$idx',
            title: t.title,
            projectId: project.id,
            dueDate: t.dueDate,
            priority: TaskItemPriority.p4low,
            createdAt: now,
            updatedAt: now,
          );
        }).toList();
        await notifier.addTasksBatch(tasks);
      }

      if (mounted) {
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        router.push('/tasks/project/${project.id}');
      }
    }
    } catch (error) {
      if (mounted) {
        setState(() => _isCreating = false);
        if (createdProjectId != null) {
          final router = GoRouter.of(context);
          final messenger = ScaffoldMessenger.of(context);
          Navigator.of(context).pop();
          router.push('/tasks/project/$createdProjectId');
          messenger.showSnackBar(
            const SnackBar(content: Text('Project created, but some tasks could not be added.')),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t create the project. Please try again.')),
        );
      }
    }
  }

  void _addInitialTask() {
    final title = _initialTaskTitleController.text.trim();
    if (title.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _initialCustomTasks.add((
        title: title,
        dueDate: _initialTaskDueDate,
      ));
      _initialTaskTitleController.clear();
      _initialTaskDueDate = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final syllabusAsync = ref.watch(activeSyllabusProvider);
    final subjects = syllabusAsync.value ?? [];
    final isDark = AppTheme.current.isDark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.10) : AppTheme.borderLight,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 12),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : AppTheme.borderLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'New project',
                    style: AppTheme.headingStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : AppTheme.inkForeground,
                    ),
                  ),
                  ApplePressable(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : AppTheme.parchmentSurface,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
                          width: 0.8,
                        ),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
            ),

            // Scrollable Content
            Flexible(
              fit: FlexFit.loose,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mode Selection
                    _buildSectionHeader('HOW WOULD YOU LIKE TO STUDY?'),
                    if (_selectedMode != null && !_isModeExpanded)
                      _buildCollapsedSummary(
                        iconAsset: _selectedMode == 'module' ? 'library' : 'custom',
                        icon: _selectedMode == 'module'
                            ? Icons.view_timeline_outlined
                            : Icons.auto_stories_outlined,
                        iconColor: AppTheme.accentPrimary,
                        title: _selectedMode == 'module'
                            ? 'From library'
                            : 'My own plan',
                        onChange: () => setState(() => _isModeExpanded = true),
                        isDark: isDark,
                      )
                    else
                    Row(
                      children: [
                        Expanded(
                          child: _buildModeCard(
                            mode: 'module',
                            title: 'From library',
                            subtitle: 'Plan a curriculum unit',
                            iconAsset: 'library',
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildModeCard(
                            mode: 'self_study',
                            title: 'My own plan',
                            subtitle: 'Create your own tasks',
                            iconAsset: 'custom',
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ),

                    if (_selectedMode != null && !_isModeExpanded) ...[
                      const SizedBox(height: 24),

                      // Step 2: Subject Selection
                      _buildSectionHeader('SUBJECT'),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: _isSubjectCollapsed && (_selectedSubject != null || _isGeneralStudy)
                            ? _buildCollapsedSummary(
                                subjectId: _isGeneralStudy ? null : _selectedSubject!.id,
                                icon: _isGeneralStudy
                                    ? Icons.menu_book_rounded
                                    : subjectMeta(_selectedSubject!.id).icon,
                                iconColor: _isGeneralStudy
                                    ? const Color(0xFF10B981)
                                    : subjectMeta(_selectedSubject!.id).accent,
                                title: _isGeneralStudy
                                    ? 'General Study'
                                    : _selectedSubject!.displayName,
                                onChange: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _isSubjectCollapsed = false);
                                },
                                isDark: isDark,
                              )
                            : _buildSubjectSelector(subjects, isDark),
                      ),

                      // Step 3: Unit Selection
                      if (_selectedSubject != null || _isGeneralStudy) ...[
                        const SizedBox(height: 24),
                        _buildSectionHeader(
                          'CHOOSE A UNIT',
                          optionalBadge: _selectedMode == 'self_study' ? 'Optional' : null,
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _isUnitCollapsed &&
                              (_selectedUnit != null ||
                                  (_selectedMode == 'self_study' && _selectedUnit == null))
                              ? _buildCollapsedSummary(
                                  icon: Icons.bookmark_outline_rounded,
                                  iconColor: AppTheme.accentPrimary,
                                  subtitle: _selectedUnit != null && _selectedMode == 'module'
                                      ? '${_selectedUnit!.videos.length} modules' : null,
                                  title: _selectedUnit != null
                                      ? _selectedUnit!.name
                                      : (_isGeneralStudy
                                          ? 'General Study Curriculum'
                                          : 'Entire Subject'),
                                  onChange: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _isUnitCollapsed = false);
                                  },
                                  isDark: isDark,
                                )
                              : _buildUnitSelector(isDark),
                        ),
                      ],

                      // Step 4: Deadline & Pace for Module Based
                      if (_selectedMode == 'module' && _selectedUnit != null) ...[
                        const SizedBox(height: 24),
                        _buildSectionHeader('YOUR SCHEDULE'),
                        _buildModulePaceControls(isDark),

                        // Dynamic Guide Text (Stationery Pacing Box)
                        Container(
                          margin: const EdgeInsets.only(top: 14),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.04) : AppTheme.parchmentSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppTheme.accentPrimary.withValues(alpha: 0.35),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentPrimary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: AppTheme.accentPrimary.withValues(alpha: 0.30),
                                    width: 0.8,
                                  ),
                                ),
                                child: Icon(
                                  Icons.auto_graph_rounded,
                                  size: 15,
                                  color: AppTheme.accentPrimary,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'YOUR STUDY PACE',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                        color: AppTheme.accentPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _formatDynamicGuide(),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: isDark ? Colors.white : AppTheme.inkForeground,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Self study options (strictly NO module numbers anywhere)
                      if (_selectedMode == 'self_study' &&
                          (_selectedSubject != null || _isGeneralStudy)) ...[
                        const SizedBox(height: 24),
                        _buildSectionHeader('PROJECT DETAILS'),
                        TextField(
                          controller: _customTitleController,
                          maxLength: 80,
                          buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                          style: TextStyle(
                            fontSize: 15,
                            color: isDark ? Colors.white : AppTheme.inkForeground,
                          ),
                          decoration: InputDecoration(
                            hintText: _isGeneralStudy
                                ? 'General Study'
                                : '${_selectedSubject?.displayName ?? "Subject"} Study',
                            hintStyle: TextStyle(
                              color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                              fontStyle: FontStyle.italic,
                            ),
                            filled: true,
                            fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: AppTheme.accentPrimary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ProjectSetupIcon(name: 'deadline', size: 18,
                                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                                const SizedBox(width: 8),
                                Text(
                                  'Deadline',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? Colors.white : AppTheme.inkForeground,
                                  ),
                                ),
                              ],
                            ),
                            GestureDetector(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _selectedDeadline ?? DateTime.now().add(const Duration(days: 7)),
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(const Duration(days: 365)),
                                );
                                if (picked != null) {
                                  setState(() => _selectedDeadline = picked);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _selectedDeadline != null
                                          ? DateFormat('dd MMM yyyy').format(_selectedDeadline!)
                                          : 'Add deadline',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: _selectedDeadline != null ? FontWeight.w600 : FontWeight.w400,
                                        color: _selectedDeadline != null
                                            ? (isDark ? Colors.white : AppTheme.inkForeground)
                                            : AppTheme.accentPrimary,
                                      ),
                                    ),
                                    if (_selectedDeadline != null) ...[
                                      const SizedBox(width: 4),
                                      GestureDetector(
                                        onTap: () => setState(() => _selectedDeadline = null),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                          color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),
                        // Initial tasks creation section (Point 7)
                        _buildSectionHeader(
                          'STARTING TASKS',
                          optionalBadge: _initialCustomTasks.isNotEmpty
                              ? '${_initialCustomTasks.length} added'
                              : 'Optional',
                        ),

                        // List of added tasks
                        if (_initialCustomTasks.isNotEmpty) ...[
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _initialCustomTasks.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final task = _initialCustomTasks[index];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.circle_outlined,
                                      size: 16,
                                      color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        task.title,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: isDark ? Colors.white : AppTheme.inkForeground,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (task.dueDate != null) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentPrimary.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          DateFormat('dd MMM').format(task.dueDate!),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.accentPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _initialCustomTasks.removeAt(index));
                                      },
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Quick-add row for initial task
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _initialTaskTitleController,
                                maxLength: 100,
                                buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _addInitialTask(),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.white : AppTheme.inkForeground,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Add an initial study task...',
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    fontStyle: FontStyle.italic,
                                    color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                                  ),
                                  filled: true,
                                  fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: AppTheme.accentPrimary),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Date selector for task
                            GestureDetector(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _initialTaskDueDate ?? DateTime.now(),
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(const Duration(days: 365)),
                                );
                                if (picked != null) {
                                  setState(() => _initialTaskDueDate = picked);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _initialTaskDueDate != null
                                      ? AppTheme.accentPrimary.withValues(alpha: 0.15)
                                      : (isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _initialTaskDueDate != null
                                        ? AppTheme.accentPrimary.withValues(alpha: 0.4)
                                        : (isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight),
                                  ),
                                ),
                                child: Icon(
                                  Icons.event_outlined,
                                  size: 18,
                                  color: _initialTaskDueDate != null
                                      ? AppTheme.accentPrimary
                                      : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Add button
                            ApplePressable(
                              onTap: _addInitialTask,
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentPrimary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 28),

                      // Confirm Button
                      ApplePressable(
                        onTap: _canConfirm() ? _handleConfirm : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: _canConfirm()
                                ? AppTheme.accentPrimary
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.06)),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: _isCreating
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    'Create project',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: _canConfirm()
                                          ? Colors.white
                                          : (isDark ? const Color(0xFF64748B) : AppTheme.mutedText),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _canConfirm() {
    if (_isCreating) return false;
    if (_selectedMode == 'module') {
      return _selectedSubject != null && _selectedUnit != null;
    }
    if (_selectedMode == 'self_study') {
      return _selectedSubject != null || _isGeneralStudy;
    }
    return false;
  }

  Widget _buildSectionHeader(String title, {String? optionalBadge}) {
    final isDark = AppTheme.current.isDark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 13,
            decoration: BoxDecoration(
              color: AppTheme.accentPrimary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
          ),
          if (optionalBadge != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.06) : AppTheme.parchmentSurface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
                ),
              ),
              child: Text(
                optionalBadge,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCollapsedSummary({
    required IconData icon,
    String? subjectId,
    String? iconAsset,
    required Color iconColor,
    required String title,
    String? subtitle,
    required VoidCallback onChange,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: iconAsset != null
                ? ProjectSetupIcon(name: iconAsset, size: 20, color: iconColor)
                : subjectId == null ? Icon(icon, color: iconColor, size: 20) : SubjectSketchIcon(subjectId: subjectId, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTheme.headingStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                    height: 1.1,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ApplePressable(
            pressedScale: 0.92,
            onTap: onChange,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.accentPrimary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTheme.accentPrimary.withValues(alpha: 0.25),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Change',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.accentPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeCard({
    required String mode,
    required String title,
    required String subtitle,
    required String iconAsset,
    required bool isDark,
  }) {
    final isSelected = _selectedMode == mode;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          if (_selectedMode == mode) {
            _isModeExpanded = false;
            return;
          }
          _selectedMode = mode;
          _isModeExpanded = false;
          if (mode == 'module' && _isGeneralStudy) {
            _isGeneralStudy = false;
            _isSubjectCollapsed = false;
            _isUnitCollapsed = false;
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.accentPrimary.withValues(alpha: 0.08)
              : (isDark ? Colors.white.withValues(alpha: 0.04) : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? AppTheme.accentPrimary
                : (isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight),
            width: isSelected ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProjectSetupIcon(
              name: iconAsset,
              size: 22,
              color: isSelected ? AppTheme.accentPrimary : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? AppTheme.accentPrimary
                    : (isDark ? Colors.white : AppTheme.inkForeground),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectSelector(List<Subject> subjects, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_selectedMode == 'self_study') ...[
          _buildChoiceChip(
            icon: Icons.menu_book_rounded,
            iconColor: AppTheme.accentPrimary,
            label: 'General study',
            isSelected: _isGeneralStudy,
            isDark: isDark,
            onTap: () => setState(() {
              _isGeneralStudy = true;
              _selectedSubject = null;
              _selectedUnit = null;
              _isSubjectCollapsed = true;
              _isUnitCollapsed = false;
            }),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: subjects.isEmpty ? null : () => _chooseSubject(subjects),
          icon: const Icon(Icons.search_rounded, size: 20),
          label: Text(subjects.isEmpty ? 'Loading subjects…' : 'Choose a subject'),
        ),
      ],
    );
  }

  Future<void> _chooseSubject(List<Subject> subjects) async {
    var query = '';
    final chosen = await showModalBottomSheet<Subject>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final matches = subjects.where((subject) =>
              subject.displayName.toLowerCase().contains(query.toLowerCase())).toList();
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
            child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            decoration: BoxDecoration(
              color: TasksTheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Choose a subject', style: TasksTheme.headlineMedium),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (value) => setSheetState(() => query = value.trim()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search subjects',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: matches.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text('No subjects found.'),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final subject = matches[index];
                              return Material(
                                color: Colors.transparent,
                                child: ListTile(
                                leading: SubjectSketchIcon(subjectId: subject.id, size: 24),
                                title: Text(subject.displayName),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => Navigator.pop(sheetContext, subject),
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
        },
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      _isGeneralStudy = false;
      _selectedSubject = chosen;
      _selectedUnit = null;
      _isSubjectCollapsed = true;
      _isUnitCollapsed = false;
    });
  }

  Widget _buildUnitSelector(bool isDark) {
    if (_isGeneralStudy) {
      return Text('You can add any topics to this project.',
          style: TextStyle(color: AppTheme.mutedText, fontSize: 13));
    }
    final chapters = _selectedSubject?.chapters ?? [];
    if (chapters.isEmpty) {
      return Text('No units available for this subject',
          style: TextStyle(color: AppTheme.mutedText, fontSize: 13));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () => _chooseUnit(chapters),
          icon: const Icon(Icons.search_rounded, size: 20),
          label: const Text('Choose a unit'),
        ),
        if (_selectedMode == 'self_study')
          TextButton(
            onPressed: () => setState(() {
              _selectedUnit = null;
              _isUnitCollapsed = true;
            }),
            child: const Text('Use entire subject'),
          ),
      ],
    );
  }

  Future<void> _chooseUnit(List<Chapter> chapters) async {
    var query = '';
    final chosen = await showModalBottomSheet<Chapter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final matches = chapters.where((chapter) =>
              chapter.name.toLowerCase().contains(query.toLowerCase())).toList();
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
            child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            decoration: BoxDecoration(
              color: TasksTheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Choose a unit', style: TasksTheme.headlineMedium),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (value) => setSheetState(() => query = value.trim()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search units',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: matches.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text('No units found.'),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final chapter = matches[index];
                              return Material(
                                color: Colors.transparent,
                                child: ListTile(
                                title: Text(chapter.name),
                                subtitle: _selectedMode == 'module'
                                    ? Text('${chapter.videos.length} videos')
                                    : null,
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => Navigator.pop(sheetContext, chapter),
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
        },
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      _selectedUnit = chosen;
      _isUnitCollapsed = true;
    });
  }

  Widget _buildChoiceChip({
    IconData? icon,
    Color? iconColor,
    required String label,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : AppTheme.inkForeground)
              : (isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? (isDark ? Colors.white : AppTheme.inkForeground)
                : (isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                    : (iconColor ?? (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText)),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                    : (isDark ? Colors.white : AppTheme.inkForeground),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModulePaceControls(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Daily modules stepper
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Per day video modules',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : AppTheme.inkForeground,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline_rounded, size: 22),
                  color: _perDayModules > 1
                      ? (isDark ? Colors.white : AppTheme.inkForeground)
                      : (isDark ? Colors.white24 : AppTheme.borderLight),
                  onPressed: _perDayModules > 1
                      ? () => setState(() => _perDayModules--)
                      : null,
                ),
                Text(
                  '$_perDayModules',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
                  color: _perDayModules < 10
                      ? (isDark ? Colors.white : AppTheme.inkForeground)
                      : (isDark ? Colors.white24 : AppTheme.borderLight),
                  onPressed: _perDayModules < 10
                      ? () => setState(() => _perDayModules++)
                      : null,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Inline completion target
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProjectSetupIcon(name: 'deadline', size: 18,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                const SizedBox(width: 8),
                Text(
                  'Deadline',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDeadline ?? DateTime.now().add(const Duration(days: 7)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) {
                  setState(() => _selectedDeadline = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.parchmentSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _selectedDeadline != null
                          ? DateFormat('dd MMM yyyy').format(_selectedDeadline!)
                          : 'Add deadline',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: _selectedDeadline != null ? FontWeight.w600 : FontWeight.w400,
                        color: _selectedDeadline != null
                            ? (isDark ? Colors.white : AppTheme.inkForeground)
                            : AppTheme.accentPrimary,
                      ),
                    ),
                    if (_selectedDeadline != null) ...[
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => setState(() => _selectedDeadline = null),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
