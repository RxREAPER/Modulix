import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../theme/app_theme.dart';
import '../../services/metrics_service.dart';
import '../../models/focus_analytics.dart';
import '../animations/apple_pressable.dart';

enum ConsistencyMetric {
  videos,
  qbanks,
  notes,
  focusTime,
  tasks,
}

/// A GitHub-style calendar consistency heatmap matrix showing study hours,
/// video count, and streak density across the NEET-PG preparation cycle.
class NeetConsistencyMatrix extends StatefulWidget {
  final Map<String, int>? dailyVideos;
  final Map<String, int>? dailyQBanks;
  final Map<String, int>? dailyNotes;
  final Map<String, int>? dailyFocusSecs;
  final Map<String, int>? dailyTasks;
  final Color? accentColor;
  final int dayStartHour;
  final int weeksCount; // 12, 16, 26, or 52 weeks
  final ConsistencyMetric initialMetric;
  final Set<int>? preferredStudyDays;
  final bool isSelfStudyEdition;
  final int? dailyTargetMins;
  final String title;

  const NeetConsistencyMatrix({
    super.key,
    this.dailyVideos,
    this.dailyQBanks,
    this.dailyNotes,
    this.dailyFocusSecs,
    this.dailyTasks,
    this.accentColor,
    this.dayStartHour = 5,
    this.weeksCount = 14,
    this.initialMetric = ConsistencyMetric.videos,
    this.preferredStudyDays,
    this.isSelfStudyEdition = false,
    this.dailyTargetMins,
    this.title = 'Study Matrix',
  });

  @override
  State<NeetConsistencyMatrix> createState() => _NeetConsistencyMatrixState();
}

class _NeetConsistencyMatrixState extends State<NeetConsistencyMatrix> {
  late ConsistencyMetric _currentMetric;
  late int _selectedWeeksCount;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _currentMetric = _resolveInitialMetric();
    _selectedWeeksCount = widget.weeksCount;
    _scrollController = ScrollController();
    // Automatically scroll to the most recent week on the right
    _scrollToEnd();
  }

  ConsistencyMetric _resolveInitialMetric() {
    if (widget.isSelfStudyEdition &&
        (widget.initialMetric == ConsistencyMetric.videos ||
            widget.initialMetric == ConsistencyMetric.qbanks ||
            widget.initialMetric == ConsistencyMetric.notes)) {
      if (widget.dailyFocusSecs != null) return ConsistencyMetric.focusTime;
      if (widget.dailyTasks != null) return ConsistencyMetric.tasks;
    }
    return widget.initialMetric;
  }

  bool _isRestDay(DateTime day) =>
      widget.preferredStudyDays != null &&
      widget.preferredStudyDays!.isNotEmpty &&
      !widget.preferredStudyDays!.contains(day.weekday);

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _scrollController.hasClients &&
          _scrollController.position.hasContentDimensions) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void didUpdateWidget(covariant NeetConsistencyMatrix oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.weeksCount != oldWidget.weeksCount) {
      setState(() {
        _selectedWeeksCount = widget.weeksCount;
      });
      _scrollToEnd();
    }
    if (widget.isSelfStudyEdition &&
        !oldWidget.isSelfStudyEdition &&
        (_currentMetric == ConsistencyMetric.videos ||
            _currentMetric == ConsistencyMetric.qbanks ||
            _currentMetric == ConsistencyMetric.notes)) {
      setState(() => _currentMetric = _resolveInitialMetric());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Map<String, int> get _activeData {
    switch (_currentMetric) {
      case ConsistencyMetric.videos:
        return widget.dailyVideos ?? const {};
      case ConsistencyMetric.qbanks:
        return widget.dailyQBanks ?? const {};
      case ConsistencyMetric.notes:
        return widget.dailyNotes ?? const {};
      case ConsistencyMetric.focusTime:
        return widget.dailyFocusSecs ?? const {};
      case ConsistencyMetric.tasks:
        return widget.dailyTasks ?? const {};
    }
  }

  String _formatMetricValue(int value) {
    switch (_currentMetric) {
      case ConsistencyMetric.videos:
        return '$value video${value == 1 ? '' : 's'}';
      case ConsistencyMetric.qbanks:
        return '$value MCQ${value == 1 ? '' : 's'}';
      case ConsistencyMetric.notes:
        return '$value note${value == 1 ? '' : 's'}';
      case ConsistencyMetric.focusTime:
        return FocusAnalytics.formatDuration(value);
      case ConsistencyMetric.tasks:
        return '$value task${value == 1 ? '' : 's'}';
    }
  }

  Color _getMetricAccentColor(ConsistencyMetric m) {
    if (widget.accentColor != null) return widget.accentColor!;
    switch (m) {
      case ConsistencyMetric.videos:
        return const Color(0xFF007AFF); // Apple Blue
      case ConsistencyMetric.qbanks:
        return const Color(0xFF10B981); // Clinical Emerald
      case ConsistencyMetric.notes:
        return const Color(0xFFF59E0B); // Warm Amber
      case ConsistencyMetric.focusTime:
        return const Color(0xFF6366F1); // Deep Indigo
      case ConsistencyMetric.tasks:
        return const Color(0xFF8B5CF6); // Royal Violet
    }
  }

  Color _getCellColor(int value, int maxValue, Color accent, bool isDark) {
    if (value <= 0 || maxValue <= 0) {
      return isDark
          ? const Color(0xFF334155).withValues(alpha: 0.35)
          : const Color(0xFFF1F5F9);
    }
    final ratio = (value / maxValue).clamp(0.0, 1.0);
    if (ratio < 0.25) return accent.withValues(alpha: 0.28);
    if (ratio < 0.50) return accent.withValues(alpha: 0.52);
    if (ratio < 0.75) return accent.withValues(alpha: 0.76);
    return accent;
  }

  void _showDayDetails(BuildContext context, DateTime day, int value) {
    HapticFeedback.selectionClick();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateStr = DateFormat('EEEE, MMM d, yyyy').format(day);
    final ink = AppTheme.inkForeground;
    final secondary = AppTheme.mutedText;
    final accent = _getMetricAccentColor(_currentMetric);

    final isRestDay = _isRestDay(day);
    final metTarget = _currentMetric == ConsistencyMetric.focusTime &&
        widget.dailyTargetMins != null &&
        widget.dailyTargetMins! > 0 &&
        value >= widget.dailyTargetMins! * 60;
    final statusLabel = metTarget
        ? 'Target met'
        : value > 0
            ? 'Active Day'
            : isRestDay
                ? 'Scheduled rest'
                : 'No activity';

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sheetBase = AppTheme.cardBackground;
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            decoration: BoxDecoration(
              color: Color.lerp(sheetBase, accent, isDark ? 0.08 : 0.02)!,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(
                color: AppTheme.inkForeground
                    .withValues(alpha: isDark ? 0.12 : 0.08),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.mutedText.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dateStr,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Daily Study Consistency Record',
                            style: TextStyle(fontSize: 11.5, color: secondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: value > 0
                            ? accent.withValues(alpha: 0.14)
                            : AppTheme.inkForeground
                                .withValues(alpha: isDark ? 0.08 : 0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: value > 0
                              ? accent.withValues(alpha: 0.32)
                              : AppTheme.inkForeground
                                  .withValues(alpha: isDark ? 0.12 : 0.08),
                        ),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: value > 0 ? accent : secondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F172A)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _metricIcon(_currentMetric),
                          size: 22,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _metricCategoryTitle(_currentMetric),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: secondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              value > 0
                                  ? _formatMetricValue(value)
                                  : 'No study logged',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  IconData _metricIcon(ConsistencyMetric m) {
    switch (m) {
      case ConsistencyMetric.videos:
        return Icons.play_circle_outline_rounded;
      case ConsistencyMetric.qbanks:
        return Icons.quiz_outlined;
      case ConsistencyMetric.notes:
        return Icons.description_outlined;
      case ConsistencyMetric.focusTime:
        return Icons.timer_outlined;
      case ConsistencyMetric.tasks:
        return Icons.checklist_rounded;
    }
  }

  String _metricCategoryTitle(ConsistencyMetric m) {
    switch (m) {
      case ConsistencyMetric.videos:
        return 'Modules & Video Lessons';
      case ConsistencyMetric.qbanks:
        return 'Clinical Q-Bank MCQs';
      case ConsistencyMetric.notes:
        return 'High-Yield Clinical Notes';
      case ConsistencyMetric.focusTime:
        return 'Focus Timer Deep Work';
      case ConsistencyMetric.tasks:
        return 'Daily Desk Tasks';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeAccent = _getMetricAccentColor(_currentMetric);
    final ink = AppTheme.inkForeground;
    final secondary = AppTheme.mutedText;

    final data = _activeData;
    final maxCount = data.values.fold(0, (a, b) => a > b ? a : b);

    // Compute strictly Monday-aligned calendar weeks
    final today = MetricsService.studyDayDate(widget.dayStartHour);
    // Align current week start to Monday (weekday 1=Monday ... 7=Sunday)
    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    final startMonday =
        thisMonday.subtract(Duration(days: (_selectedWeeksCount - 1) * 7));

    final weeks = List.generate(_selectedWeeksCount, (w) {
      final weekStart = startMonday.add(Duration(days: w * 7));
      return List.generate(7, (d) => weekStart.add(Duration(days: d)));
    });

    final showMarrowMetrics = !widget.isSelfStudyEdition;
    final availableMetrics = <ConsistencyMetric>[
      if (showMarrowMetrics && widget.dailyVideos != null)
        ConsistencyMetric.videos,
      if (showMarrowMetrics && widget.dailyQBanks != null)
        ConsistencyMetric.qbanks,
      if (showMarrowMetrics && widget.dailyNotes != null)
        ConsistencyMetric.notes,
      if (widget.dailyFocusSecs != null) ConsistencyMetric.focusTime,
      if (widget.dailyTasks != null) ConsistencyMetric.tasks,
    ];
    final hasMultipleMetrics = availableMetrics.length > 1;
    final baseCard = AppTheme.cardBackground;
    final surfaceTop =
        Color.lerp(baseCard, activeAccent, isDark ? 0.08 : 0.03)!;
    final surfaceBottom =
        isDark ? Color.lerp(baseCard, Colors.black, 0.08)! : baseCard;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [surfaceTop, surfaceBottom],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color:
              AppTheme.inkForeground.withValues(alpha: isDark ? 0.10 : 0.07),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Title and Minimal Duration Switcher
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                widget.title,
                style: AppTheme.headingStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(2.0),
                decoration: BoxDecoration(
                  color: AppTheme.inkForeground
                      .withValues(alpha: isDark ? 0.08 : 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _durationChip(14, '3M', activeAccent, isDark),
                    _durationChip(26, '6M', activeAccent, isDark),
                    _durationChip(52, '1Y', activeAccent, isDark),
                  ],
                ),
              ),
            ],
          ),

          if (hasMultipleMetrics) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  for (var i = 0; i < availableMetrics.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    _metricChip(
                      availableMetrics[i],
                      switch (availableMetrics[i]) {
                        ConsistencyMetric.videos => 'Videos',
                        ConsistencyMetric.qbanks => 'Q-Banks',
                        ConsistencyMetric.notes => 'Notes',
                        ConsistencyMetric.focusTime => 'Time',
                        ConsistencyMetric.tasks => 'Tasks',
                      },
                      activeAccent,
                      isDark,
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Scrollable Matrix Grid with Weekday Labels
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Weekday indicators column strictly matching cell rows 0 to 6 (21.0 height per row)
              Padding(
                padding: const EdgeInsets.only(top: 24.0, right: 6.0),
                child: Column(
                  children: [
                    _weekdayLabel('Mon', 21.0),
                    _weekdayLabel('Tue', 21.0),
                    _weekdayLabel('Wed', 21.0),
                    _weekdayLabel('Thu', 21.0),
                    _weekdayLabel('Fri', 21.0),
                    _weekdayLabel('Sat', 21.0),
                    _weekdayLabel('Sun', 21.0),
                  ],
                ),
              ),

              // Horizontal Scrollable Matrix Grid
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Month labels row
                      Row(
                        children: _buildMonthLabels(weeks),
                      ),
                      const SizedBox(height: 6),

                      // Day cell columns (16x16 squircles with 2.5px margins)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: weeks.map((week) {
                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 2.5),
                            child: Column(
                              children: week.map((day) {
                                final isFuture = day.isAfter(today);
                                final key =
                                    DateFormat('yyyy-MM-dd').format(day);
                                final count = isFuture ? 0 : (data[key] ?? 0);
                                final isToday = _isSameDay(day, today);
                                final isRest = !isFuture &&
                                    count == 0 &&
                                    _isRestDay(day);
                                final cellColor = isFuture
                                    ? Colors.transparent
                                    : isRest
                                        ? Colors.transparent
                                        : _getCellColor(count, maxCount,
                                            activeAccent, isDark);

                                return Tooltip(
                                  message: isFuture
                                      ? ''
                                      : (count > 0
                                          ? '${_formatMetricValue(count)} on ${DateFormat('d MMM').format(day)}'
                                          : isRest
                                              ? '${DateFormat('d MMM').format(day)} · Rest day'
                                              : DateFormat('d MMM').format(day)),
                                  child: GestureDetector(
                                    onTap: isFuture
                                        ? null
                                        : () => _showDayDetails(
                                            context, day, count),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                          vertical: 2.5),
                                      width: 16.0,
                                      height: 16.0,
                                      decoration: BoxDecoration(
                                        color: cellColor,
                                        borderRadius:
                                            BorderRadius.circular(4.0),
                                        border: isToday
                                            ? Border.all(
                                                color: activeAccent, width: 1.8)
                                            : isRest
                                                ? Border.all(
                                                    color: AppTheme.mutedText
                                                        .withValues(
                                                            alpha: 0.30),
                                                    width: 0.85,
                                                  )
                                                : (isFuture
                                                    ? Border.all(
                                                        color: isDark
                                                            ? Colors.white
                                                                .withValues(
                                                                    alpha: 0.05)
                                                            : Colors.black
                                                                .withValues(
                                                                    alpha: 0.05),
                                                        width: 0.5,
                                                      )
                                                    : null),
                                        boxShadow: isToday
                                            ? [
                                                BoxShadow(
                                                  color: activeAccent
                                                      .withValues(alpha: 0.4),
                                                  blurRadius: 4,
                                                ),
                                              ]
                                            : null,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (_selectedWeeksCount > 14) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                    child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: activeAccent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: activeAccent.withValues(alpha: 0.22),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.swap_horiz_rounded,
                          size: 14, color: activeAccent),
                      const SizedBox(width: 4),
                      Flexible(
                          child: Text(
                        'Slide horizontally to explore full $_selectedWeeksCount-week timeline',
                        style: TextStyle(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w600,
                          color: activeAccent,
                        ),
                      )),
                    ],
                  ),
                )),
              ],
            ),
          ],

          const SizedBox(height: 12),

          // Legend Footer
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Tap any square to inspect day',
                style: TextStyle(fontSize: 10.5, color: secondary),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Less',
                      style: TextStyle(fontSize: 10.5, color: secondary)),
                  const SizedBox(width: 5),
                  ...List.generate(5, (i) {
                    final color = i == 0
                        ? (isDark
                            ? const Color(0xFF334155).withValues(alpha: 0.35)
                            : const Color(0xFFF1F5F9))
                        : activeAccent.withValues(alpha: 0.25 * i);
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3.0),
                      ),
                    );
                  }),
                  const SizedBox(width: 5),
                  Text('More',
                      style: TextStyle(fontSize: 10.5, color: secondary)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _weekdayLabel(String label, double height) {
    return SizedBox(
      height: height,
      width: 25.0,
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.0,
            fontWeight: FontWeight.w700,
            color: AppTheme.inkForeground.withValues(alpha: 0.65),
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }

  Widget _durationChip(int weeks, String label, Color accent, bool isDark) {
    final isSelected = _selectedWeeksCount == weeks;

    return ApplePressable(
      pressedScale: 0.94,
      onTap: () {
        if (_selectedWeeksCount != weeks) {
          setState(() {
            _selectedWeeksCount = weeks;
          });
          _scrollToEnd();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? Color.lerp(AppTheme.cardBackground, accent, isDark ? 0.24 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.0,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? accent : AppTheme.mutedText,
          ),
        ),
      ),
    );
  }

  Widget _metricChip(
      ConsistencyMetric metric, String label, Color activeAccent, bool isDark) {
    final isSelected = _currentMetric == metric;
    final metricColor = _getMetricAccentColor(metric);

    return ApplePressable(
      pressedScale: 0.94,
      onTap: () {
        setState(() => _currentMetric = metric);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? metricColor.withValues(alpha: 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? metricColor.withValues(alpha: 0.40)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFE2E8F0)),
            width: 0.75,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.0,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? metricColor : AppTheme.mutedText,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMonthLabels(List<List<DateTime>> weeks) {
    final labels = <Widget>[];
    if (weeks.isEmpty) return labels;

    // Subpixel-perfect column width: 16.0 cell + 2.5*2 margin = 21.0
    const columnWidth = 21.0;
    // Anchor week month attribution to Thursday (index 3) per ISO-8601 majority rule
    String currentMonth = DateFormat('MMM').format(weeks.first[3]);
    int weekSpanCount = 0;

    for (int i = 0; i < weeks.length; i++) {
      final m = DateFormat('MMM').format(weeks[i][3]);
      if (m == currentMonth) {
        weekSpanCount++;
      } else {
        final shouldShow =
            labels.isEmpty ? weekSpanCount >= 3 : weekSpanCount >= 2;
        labels.add(
          SizedBox(
            width: weekSpanCount * columnWidth,
            height: 18,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                shouldShow ? currentMonth : '',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.inkForeground.withValues(alpha: 0.70),
                ),
              ),
            ),
          ),
        );
        currentMonth = m;
        weekSpanCount = 1;
      }
    }
    if (weekSpanCount > 0) {
      labels.add(
        SizedBox(
          width: weekSpanCount * columnWidth,
          height: 18,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              currentMonth,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontSize: 10.0,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkForeground.withValues(alpha: 0.70),
              ),
            ),
          ),
        ),
      );
    }
    return labels;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
