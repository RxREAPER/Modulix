import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/task_project.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../curriculum/subject_sketch_icon.dart';

/// Solid, animated obsidian-accent project card shared by Home, Projects, and
/// project detail. Harmonizes with the flagship Focus and Subjects cards while
/// preserving each project's unique color, progress semantics, and artwork.
class ProjectOverviewCard extends StatefulWidget {
  const ProjectOverviewCard({
    super.key,
    required this.project,
    required this.state,
    this.onOpen,
    this.accent,
    this.embedded = false,
    this.showPace = false,
  });

  final TaskProject project;
  final TasksHubState state;
  final VoidCallback? onOpen;
  final Color? accent;
  final bool embedded;
  final bool showPace;

  // Assign colors in creation order so reordering the cards preserves their accents.
  static Map<String, Color> accentsFor(List<TaskProject> projects) {
    const palette = [
      Color(0xFF38BDF8),
      Color(0xFFC084FC),
      Color(0xFF2DD4BF),
      Color(0xFFFB923C),
      Color(0xFF818CF8),
      Color(0xFFFB7185),
      Color(0xFFA3E635),
      Color(0xFFFBBF24),
    ];
    final ordered = [...projects]..sort((first, second) {
        final date = first.createdAt.compareTo(second.createdAt);
        return date == 0 ? first.id.compareTo(second.id) : date;
      });
    final used = <Color>{};
    final accents = <String, Color>{};
    for (final project in ordered) {
      final hex = project.colorHex.replaceFirst('#', '');
      final rgb = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
      final preferred =
          rgb == null || rgb == 0x6b7280 ? null : Color(0xff000000 | rgb);
      var index = project.id.codeUnits
          .fold(0, (hash, unit) => (31 * hash + unit) % palette.length);
      final initial = index;
      while (used.contains(palette[index])) {
        index = (index + 1) % palette.length;
        if (index == initial) break;
      }
      final accent = preferred != null && !used.contains(preferred)
          ? preferred
          : palette[index];
      used.add(accent);
      accents[project.id] = accent;
    }
    return accents;
  }

  @override
  State<ProjectOverviewCard> createState() => _ProjectOverviewCardState();
}

class _ProjectOverviewCardState extends State<ProjectOverviewCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final state = widget.state;
    final color = widget.accent ??
        ProjectOverviewCard.accentsFor([
          ...state.activeProjects,
          if (project.isArchived) project,
        ])[project.id] ??
        AppTheme.accentPrimary;
    final title = project.displayName;
    final subject = project.subjectName?.trim();
    final initials = title
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final subjectId = project.subjectId;
    final completed = state.completedTasksForProject(project.id).length;
    final total = completed + state.activeTasksForProject(project.id).length;
    final ratio = total > 0 ? (completed / total).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();
    final metadata = [
      if (total > 0) '$completed of $total complete',
      if (project.deadline case final deadline?)
        'Due ${DateFormat.MMMd().format(deadline)}',
      if (widget.showPace && project.isModuleBased)
        '${project.perDayModules ?? 2} modules/day',
    ];
    final glowColor = Color.lerp(color, Colors.white, 0.25)!;
    final deepStart = Color.lerp(const Color(0xFF0F172A), color, 0.26)!;
    const deepEnd = Color(0xFF090D16);

    final content = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onOpen,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [deepStart, deepEnd],
            ),
            border: widget.embedded
                ? Border(
                    bottom: BorderSide(
                      color: color.withValues(alpha: 0.28),
                      width: 1.0,
                    ),
                  )
                : null,
          ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
              final sweepX = -1.6 + t * 3.2;

              return Stack(
                children: [
                  // Breathing project-accent ambient glow orb
                  Positioned(
                    right: -30,
                    top: -36,
                    child: IgnorePointer(
                      child: Container(
                        width: 156 + pulse * 14,
                        height: 156 + pulse * 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              color.withValues(alpha: 0.30 + pulse * 0.08),
                              glowColor.withValues(alpha: 0.08),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Rotating orbital halo behind the medallion
                  Positioned(
                    right: widget.onOpen != null ? 44 : 12,
                    top: 10,
                    width: 68,
                    height: 68,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ProjectOrbitPainter(
                          t: t,
                          accent: color,
                          glow: glowColor,
                        ),
                      ),
                    ),
                  ),

                  // Subtle diagonal glass sheen sweep
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(sweepX - 0.5, -1.0),
                            end: Alignment(sweepX + 0.5, 1.0),
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.055),
                              Colors.transparent,
                            ],
                            stops: const [0.35, 0.5, 0.65],
                          ),
                        ),
                      ),
                    ),
                  ),

                  child!,
                ],
              );
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 17, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.headingStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: widget.embedded ? 21 : 23,
                                letterSpacing: -0.35,
                                height: 1.15,
                              ),
                            ),
                            if (subject != null &&
                                subject.isNotEmpty &&
                                subject != title) ...[
                              const SizedBox(height: 3),
                              Text(
                                subject,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.66),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ExcludeSemantics(
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    color.withValues(alpha: 0.34),
                                    const Color(0xFF0F172A),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: glowColor.withValues(alpha: 0.45),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.24),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: subjectId == null || subjectId == 'general'
                                  ? Icon(
                                      Icons.folder_open_rounded,
                                      color: Colors.white.withValues(alpha: 0.94),
                                      size: 24,
                                    )
                                  : SubjectSketchIcon(
                                      subjectId: subjectId,
                                      size: 28,
                                      color:
                                          Colors.white.withValues(alpha: 0.94),
                                    ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(7),
                                  bottomRight: Radius.circular(10),
                                ),
                              ),
                              child: Text(
                                initials,
                                style: TextStyle(
                                  color: color.computeLuminance() > 0.35
                                      ? const Color(0xFF0F172A)
                                      : Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.onOpen != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.11),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (metadata.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              for (final item in metadata)
                                Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.68),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (total > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '$pct%',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: glowColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  if (total > 0) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      label: 'Project progress',
                      value: '$pct%',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 5.5,
                          color: Colors.white.withValues(alpha: 0.12),
                          alignment: Alignment.centerLeft,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: ratio),
                            duration: const Duration(milliseconds: 520),
                            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                            builder: (_, value, __) => FractionallySizedBox(
                              widthFactor: value,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [color, glowColor],
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                  boxShadow: [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.55),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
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
        ),
      ),
    );

    if (widget.embedded) return content;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: color.withValues(alpha: 0.38),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.22),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: content,
        ),
      ),
    );
  }
}

class _ProjectOrbitPainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color glow;

  const _ProjectOrbitPainter({
    required this.t,
    required this.accent,
    required this.glow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = accent.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final start = t * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      math.pi * 0.5,
      false,
      Paint()
        ..color = glow.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ProjectOrbitPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.accent != accent;
}
