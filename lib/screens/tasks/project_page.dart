import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/task_item.dart';
import '../../models/task_project.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../widgets/tasks/task_row.dart';
import '../../widgets/tasks/inline_task_entry.dart';
import '../../widgets/tasks/tasks_theme_wrapper.dart';
import '../../widgets/timer/task_timer_launcher.dart';

class ProjectPage extends ConsumerStatefulWidget {
  final String projectId;

  const ProjectPage({super.key, required this.projectId});

  @override
  ConsumerState<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends ConsumerState<ProjectPage> {
  final Set<String> _animatingTaskIds = {};

  Future<void> _handleToggle(String taskId) async {
    setState(() => _animatingTaskIds.add(taskId));
    await Future.delayed(const Duration(milliseconds: 280));
    if (mounted) {
      await ref.read(tasksHubProvider.notifier).toggleComplete(taskId);
      if (mounted) {
        setState(() => _animatingTaskIds.remove(taskId));
      }
    }
  }

  void _showEditProjectDialog(TaskProject project) {
    final titleController = TextEditingController(text: project.displayName);
    DateTime? deadline = project.deadline;
    int pace = project.perDayModules ?? 2;
    bool showNameError = false;
    bool reschedule = false;
    final isDark = AppTheme.current.isDark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottom = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            decoration: BoxDecoration(
              color: TasksTheme.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : AppTheme.borderLight,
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
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottom),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 18),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.2)
                              : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                            child: Text('Edit project',
                                style: TasksTheme.headlineMedium)),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: titleController,
                      onChanged: (_) {
                        if (showNameError) {
                          setSheetState(() => showNameError = false);
                        }
                      },
                      maxLength: 80,
                      buildCounter: (_,
                              {required currentLength,
                              required isFocused,
                              required maxLength}) =>
                          null,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white : AppTheme.inkForeground,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Project name',
                        errorText:
                            showNameError ? 'Enter a project name' : null,
                        labelStyle: TextStyle(
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : AppTheme.mutedText,
                        ),
                        filled: true,
                        fillColor: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : AppTheme.parchmentSurface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : AppTheme.borderLight,
                            width: 0.8,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : AppTheme.borderLight,
                            width: 0.8,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AppTheme.accentPrimary,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                    if (project.isModuleBased) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.04)
                              : AppTheme.parchmentSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppTheme.borderLight,
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Daily pace',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white
                                        : AppTheme.inkForeground,
                                  ),
                                ),
                                Text(
                                  'Syllabus modules per day',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : AppTheme.mutedText,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                ApplePressable(
                                  onTap: pace > 1
                                      ? () => setSheetState(() => pace--)
                                      : null,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : AppTheme.cardWhite,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.1)
                                            : AppTheme.borderLight,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.remove_rounded,
                                      size: 18,
                                      color: pace > 1
                                          ? (isDark
                                              ? Colors.white
                                              : AppTheme.inkForeground)
                                          : (isDark
                                              ? Colors.white24
                                              : Colors.black26),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                  child: Text(
                                    '$pace/day',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : AppTheme.inkForeground,
                                    ),
                                  ),
                                ),
                                ApplePressable(
                                  onTap: pace < 10
                                      ? () => setSheetState(() => pace++)
                                      : null,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : AppTheme.cardWhite,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.1)
                                            : AppTheme.borderLight,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                      color: pace < 10
                                          ? (isDark
                                              ? Colors.white
                                              : AppTheme.inkForeground)
                                          : (isDark
                                              ? Colors.white24
                                              : Colors.black26),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.04)
                            : AppTheme.parchmentSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : AppTheme.borderLight,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Deadline',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? Colors.white
                                      : AppTheme.inkForeground,
                                ),
                              ),
                              Text(
                                deadline != null
                                    ? DateFormat('EEE, dd MMM yyyy')
                                        .format(deadline!)
                                    : 'No deadline set',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: deadline != null
                                      ? AppTheme.accentPrimary
                                      : (isDark
                                          ? const Color(0xFF94A3B8)
                                          : AppTheme.mutedText),
                                  fontWeight: deadline != null
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                          ApplePressable(
                            onTap: () async {
                              final now = DateTime.now();
                              final today =
                                  DateTime(now.year, now.month, now.day);
                              final lastDate =
                                  today.add(const Duration(days: 365));
                              final initialDate =
                                  deadline == null || deadline!.isBefore(today)
                                      ? today.add(const Duration(days: 7))
                                      : deadline!.isAfter(lastDate)
                                          ? lastDate
                                          : deadline!;
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: initialDate,
                                firstDate: today,
                                lastDate: lastDate,
                              );
                              if (picked != null) {
                                setSheetState(() => deadline = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : AppTheme.cardWhite,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.1)
                                      : AppTheme.borderLight,
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.calendar_today_rounded,
                                    size: 14,
                                    color: AppTheme.accentPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    deadline != null ? 'Change' : 'Set date',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.accentPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (project.isModuleBased &&
                        pace != (project.perDayModules ?? 2))
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: reschedule,
                        onChanged: (value) =>
                            setSheetState(() => reschedule = value ?? false),
                        title: Text('Reschedule remaining modules',
                            style: TasksTheme.bodySmall),
                        subtitle: Text(
                            'Updates their dates using the new daily pace.',
                            style: TasksTheme.bodySmall),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ApplePressable(
                        onTap: () async {
                          final newName = titleController.text.trim();
                          if (newName.isEmpty) {
                            setSheetState(() => showNameError = true);
                            return;
                          }
                          final updated = project.copyWith(
                            name: newName,
                            deadline: deadline,
                            perDayModules: pace,
                          );
                          final notifier = ref.read(tasksHubProvider.notifier);
                          if (reschedule &&
                              project.isModuleBased &&
                              pace != (project.perDayModules ?? 2)) {
                            await notifier.updateProjectAndReschedule(updated);
                          } else {
                            await notifier.updateProject(updated);
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.accentPrimary,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.accentPrimary
                                    .withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Save changes',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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
        },
      ),
    );
  }

  void _showDeleteConfirmation(String projectId) {
    final isDark = AppTheme.current.isDark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TasksTheme.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TasksTheme.radiusCard)),
        title: Text(
          'Delete project',
          style: AppTheme.headingStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : AppTheme.inkForeground,
          ),
        ),
        content: Text(
          'Delete this project and all its tasks? This action cannot be undone.',
          style: TextStyle(
            fontSize: 13.5,
            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
          ),
          ApplePressable(
            onTap: () async {
              Navigator.of(ctx).pop();
              await ref
                  .read(tasksHubProvider.notifier)
                  .deleteProject(projectId);
              if (mounted) Navigator.of(context).maybePop();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: const Text(
                'Delete',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFEF4444),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;
    final dayStartHour =
        ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5;

    return TasksThemeWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: FilmicMetalMeshBackground(
          child: SafeArea(
            bottom: false,
            child: tasksAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: AppTheme.accentPrimary),
              ),
              error: (err, _) => Center(
                child: Text('Error: $err',
                    style: TextStyle(color: AppTheme.mutedText)),
              ),
              data: (state) {
                final project = state.projects
                    .where((p) => p.id == widget.projectId)
                    .firstOrNull;
                final title = project?.name ?? 'Project';
                final meta = project?.subjectId != null
                    ? subjectMeta(project!.subjectId!)
                    : const SubjectMeta(
                        accent: Color(0xFF10B981),
                        bgLight: Color(0xFFECFDF5),
                        bgDark: Color(0xFF064E3B),
                        icon: Icons.menu_book_rounded,
                        displayName: 'General Study',
                      );
                final activeTasks =
                    state.activeTasksForProject(widget.projectId);
                final completedTasks =
                    state.completedTasksForProject(widget.projectId);
                final totalTasks = activeTasks.length + completedTasks.length;
                final progressRatio =
                    totalTasks > 0 ? completedTasks.length / totalTasks : 0.0;

                return Column(
                  children: [
                    _buildHeader(context, isDark, project, title, dayStartHour),
                    Expanded(
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          if (project != null)
                            SliverToBoxAdapter(
                              child: Container(
                                margin:
                                    const EdgeInsets.fromLTRB(16, 6, 16, 16),
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: TasksTheme.surface,
                                  borderRadius: BorderRadius.circular(
                                      TasksTheme.radiusCard),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : AppTheme.borderLight,
                                    width: 0.8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                          alpha: isDark ? 0.25 : 0.04),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Subject & Unit Row (Tagless)
                                    Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: meta.accent
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(11),
                                            border: Border.all(
                                              color: meta.accent
                                                  .withValues(alpha: 0.25),
                                              width: 0.8,
                                            ),
                                          ),
                                          child: project.subjectId == null ||
                                                  project.subjectId == 'general'
                                              ? Icon(meta.icon,
                                                  size: 19, color: meta.accent)
                                              : Center(
                                                  child: SubjectSketchIcon(
                                                      subjectId:
                                                          project.subjectId!,
                                                      size: 22)),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            project.subjectName ??
                                                'Personal project',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: isDark
                                                  ? const Color(0xFFCBD5E1)
                                                  : AppTheme.inkForeground,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),

                                    // Project Title
                                    Text(
                                      project.displayName,
                                      style: AppTheme.headingStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.4,
                                        color: isDark
                                            ? Colors.white
                                            : AppTheme.inkForeground,
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Progress bar & text
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '$totalTasks ${totalTasks == 1 ? 'task' : 'tasks'} · ${completedTasks.length} done',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: isDark
                                                ? const Color(0xFF94A3B8)
                                                : AppTheme.mutedText,
                                          ),
                                        ),
                                        Text(
                                          '${(progressRatio * 100).round()}%',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: meta.accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: progressRatio,
                                        minHeight: 6,
                                        backgroundColor: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.08)
                                            : AppTheme.parchmentSurface,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                meta.accent),
                                      ),
                                    ),
                                    const SizedBox(height: 16),

                                    // Inset Metrics Strip
                                    _buildMetricsStrip(project),
                                    if (activeTasks.isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      Text('NEXT UP',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.6,
                                            color: AppTheme.mutedText,
                                          )),
                                      const SizedBox(height: 6),
                                      Text(
                                        activeTasks.first.title,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.inkForeground,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),

                          if (project != null && !project.isArchived)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 8),
                                child: InlineTaskEntry(
                                  projectId: project.id,
                                  projectName: project.displayName,
                                ),
                              ),
                            ),
                          // Active Tasks
                          if (activeTasks.isEmpty && completedTasks.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child:
                                  _buildEmptyState(title, isDark, dayStartHour),
                            )
                          else ...[
                            if (activeTasks.isNotEmpty) ...[
                              _buildSectionHeader(
                                  'TO DO (${activeTasks.length})', isDark),
                              SliverPadding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                sliver: SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final task = activeTasks[index];
                                      final isAnimating =
                                          _animatingTaskIds.contains(task.id);

                                      return TweenAnimationBuilder<double>(
                                        key: ValueKey(task.id),
                                        duration:
                                            const Duration(milliseconds: 260),
                                        tween: Tween<double>(
                                          begin: 0.0,
                                          end: isAnimating ? 1.0 : 0.0,
                                        ),
                                        builder: (context, value, child) {
                                          return Transform.translate(
                                            offset: Offset(
                                                value * 30.0, value * 15.0),
                                            child: Opacity(
                                              opacity: (1.0 - value * 0.6)
                                                  .clamp(0.0, 1.0),
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: _buildDismissibleTaskCard(
                                          task: isAnimating
                                              ? task.copyWith(isCompleted: true)
                                              : task,
                                          projectTitle: project?.name,
                                          isDark: isDark,
                                          onToggle: () =>
                                              _handleToggle(task.id),
                                          onPlay: () =>
                                              TaskTimerLauncher.prepare(
                                                  context, ref, task),
                                        ),
                                      );
                                    },
                                    childCount: activeTasks.length,
                                  ),
                                ),
                              ),
                            ],
                            if (completedTasks.isNotEmpty) ...[
                              _buildSectionHeader(
                                  'COMPLETED (${completedTasks.length})',
                                  isDark),
                              SliverPadding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                sliver: SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final task = completedTasks[index];
                                      return _buildDismissibleTaskCard(
                                        task: task,
                                        projectTitle: project?.name,
                                        isDark: isDark,
                                        onToggle: () => ref
                                            .read(tasksHubProvider.notifier)
                                            .toggleComplete(task.id),
                                      );
                                    },
                                    childCount: completedTasks.length,
                                  ),
                                ),
                              ),
                            ],
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 80),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark, TaskProject? project,
      String title, int dayStartHour) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ApplePressable(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).maybePop();
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.cardWhite,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color:
                    isDark ? const Color(0xFFE2E8F0) : AppTheme.inkForeground,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Project',
                  style: AppTheme.headingStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  project?.subjectName ?? 'Study plan',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color:
                        isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (project != null) ...[
            Theme(
              data: Theme.of(context).copyWith(
                cardColor: TasksTheme.surface,
              ),
              child: PopupMenuButton<String>(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : AppTheme.cardWhite,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppTheme.borderLight,
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: isDark ? Colors.white70 : AppTheme.inkForeground,
                  ),
                ),
                onSelected: (val) {
                  if (val == 'edit') {
                    _showEditProjectDialog(project);
                  } else if (val == 'archive') {
                    ref
                        .read(tasksHubProvider.notifier)
                        .toggleArchiveProject(widget.projectId);
                  } else if (val == 'delete') {
                    _showDeleteConfirmation(widget.projectId);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined,
                            size: 17, color: AppTheme.accentPrimary),
                        const SizedBox(width: 10),
                        const Text('Edit project',
                            style: TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'archive',
                    child: Row(
                      children: [
                        Icon(
                          project.isArchived
                              ? Icons.unarchive_outlined
                              : Icons.check_circle_outline_rounded,
                          size: 17,
                          color: const Color(0xFF10B981),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          project.isArchived
                              ? 'Restore project'
                              : 'Mark Completed',
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded,
                            size: 17, color: Color(0xFFEF4444)),
                        SizedBox(width: 10),
                        Text('Delete project',
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFFEF4444))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(String title, bool isDark, int dayStartHour) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppTheme.borderLight,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : AppTheme.parchmentSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
              ),
              child: Icon(
                Icons.folder_open_outlined,
                size: 26,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No tasks in $title',
              style: AppTheme.headingStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontStyle: FontStyle.italic,
                color: isDark ? Colors.white : AppTheme.inkForeground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your project tasks will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricsStrip(TaskProject project) {
    Widget detail(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: AppTheme.parchmentSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: TasksTheme.border, width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: TasksTheme.textSecondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(text,
                    style:
                        TextStyle(fontSize: 12, color: TasksTheme.textPrimary)),
              ),
            ],
          ),
        );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        detail(
            Icons.speed_rounded,
            project.isModuleBased
                ? '${project.perDayModules ?? 2} modules/day'
                : 'Personal project'),
        detail(
            Icons.event_outlined,
            project.deadline != null
                ? 'Due ${DateFormat('dd MMM yyyy').format(project.deadline!)}'
                : 'No deadline'),
      ],
    );
  }

  Widget _buildDismissibleTaskCard({
    required TaskItem task,
    required String? projectTitle,
    required bool isDark,
    required VoidCallback onToggle,
    VoidCallback? onPlay,
  }) {
    return Dismissible(
      key: ValueKey('project_dismiss_${task.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.lightImpact();
        final taskToDelete = task;
        ref.read(tasksHubProvider.notifier).deleteTask(task.id);
        ModulixToast.showUndo(
          context,
          message: 'Task removed',
          onUndo: () {
            ref.read(tasksHubProvider.notifier).addTask(taskToDelete);
          },
        );
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          size: 22,
          color: Color(0xFFEF4444),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppTheme.borderLight,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: TaskRow(
          task: task,
          projectTitle: projectTitle,
          onToggle: onToggle,
          onPlay: onPlay,
        ),
      ),
    );
  }
}
