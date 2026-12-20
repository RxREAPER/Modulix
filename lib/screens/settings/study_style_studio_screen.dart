import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/personalization_profile.dart';
import '../../providers/personalization_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/feedback/modulix_toast.dart';

/// Pure Study Orientation showcase — focused exclusively on selecting how
/// Modulix orients your Home workspace with living animated previews and
/// ambient-reactive depth. No extra configuration clutter.
class StudyStyleStudioScreen extends ConsumerStatefulWidget {
  const StudyStyleStudioScreen({super.key});

  @override
  ConsumerState<StudyStyleStudioScreen> createState() =>
      _StudyStyleStudioScreenState();
}

class _StudyStyleStudioScreenState extends ConsumerState<StudyStyleStudioScreen>
    with SingleTickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _ambientController;
  double _currentPage = 0.0;
  int _focusedIndex = 0;
  bool _seededFromProfile = false;
  bool _justApplied = false;

  static const List<StudyStyle> _styles = StudyStyle.values;

  @override
  void initState() {
    super.initState();
    final initialProfile = ref.read(personalizationProvider).valueOrNull;
    final initialIdx = initialProfile != null
        ? _styles.indexOf(initialProfile.studyStyle).clamp(0, _styles.length - 1)
        : 0;
    _focusedIndex = initialIdx;
    _currentPage = initialIdx.toDouble();
    _seededFromProfile = initialProfile != null;

    _pageController = PageController(
      initialPage: initialIdx,
      viewportFraction: 0.78,
    )..addListener(_onScroll);

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
  }

  void _onScroll() {
    if (!_pageController.hasClients) return;
    final page = _pageController.page ?? _focusedIndex.toDouble();
    if ((page - _currentPage).abs() > 0.002) {
      setState(() {
        _currentPage = page;
        final rounded = page.round().clamp(0, _styles.length - 1);
        if (rounded != _focusedIndex) {
          _focusedIndex = rounded;
          _justApplied = false;
        }
      });
    }
  }

  @override
  void dispose() {
    _pageController.removeListener(_onScroll);
    _pageController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  void _jumpToStyle(int index) {
    HapticFeedback.selectionClick();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 420),
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
    );
  }

  Future<void> _applyFocused(StudyStyle style) async {
    HapticFeedback.mediumImpact();
    await ref.read(personalizationProvider.notifier).setStudyStyle(style);
    if (!mounted) return;
    setState(() => _justApplied = true);
    ModulixToast.showSuccess(
      context,
      message: 'Orientation set to ${style.label}',
    );
  }

  static _OrientationVisual _visualFor(StudyStyle style) => switch (style) {
        StudyStyle.balanced => const _OrientationVisual(
            shortLabel: 'Balanced',
            tagline: 'All essentials in harmony',
            accent: Color(0xFF2563EB),
            secondary: Color(0xFF0EA5E9),
            icon: Icons.dashboard_customize_rounded,
            focusWeight: 0.62,
            plannerWeight: 0.66,
            syllabusWeight: 0.56,
          ),
        StudyStyle.focusGoal => const _OrientationVisual(
            shortLabel: 'Focus',
            tagline: 'Zero friction, pure momentum',
            accent: Color(0xFFF97316),
            secondary: Color(0xFFEF4444),
            icon: Icons.bolt_rounded,
            focusWeight: 0.96,
            plannerWeight: 0.38,
            syllabusWeight: 0.34,
          ),
        StudyStyle.planner => const _OrientationVisual(
            shortLabel: 'Planner',
            tagline: 'Tasks & projects take command',
            accent: Color(0xFF0D9488),
            secondary: Color(0xFF10B981),
            icon: Icons.checklist_rounded,
            focusWeight: 0.44,
            plannerWeight: 0.96,
            syllabusWeight: 0.48,
          ),
        StudyStyle.syllabus => const _OrientationVisual(
            shortLabel: 'Atlas',
            tagline: 'Built around your MBBS subjects',
            accent: Color(0xFF6366F1),
            secondary: Color(0xFF8B5CF6),
            icon: Icons.auto_stories_rounded,
            focusWeight: 0.46,
            plannerWeight: 0.42,
            syllabusWeight: 0.96,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final activeTheme = context.modulixTheme;
    final profile = ref.watch(personalizationProvider).valueOrNull ??
        PersonalizationProfile.defaults();

    // Sync initial page once provider resolves asynchronously on first frame.
    if (!_seededFromProfile &&
        ref.watch(personalizationProvider).hasValue) {
      _seededFromProfile = true;
      final targetIdx = _styles.indexOf(profile.studyStyle).clamp(0, _styles.length - 1);
      if (targetIdx != _focusedIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(targetIdx);
          }
        });
      }
    }

    final focusedStyle = _styles[_focusedIndex];
    final visual = _visualFor(focusedStyle);
    final isCurrentActive = profile.studyStyle == focusedStyle;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = textScale > 1.35
        ? 290.0
        : (screenHeight * 0.36).clamp(250.0, 325.0);

    return Scaffold(
      backgroundColor: activeTheme.scaffoldBackground,
      body: Stack(
        children: [
          // Dynamic Ambient Reactive Aura Backdrop
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) {
                final drift = math.sin(_ambientController.value * 2 * math.pi);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.18 * drift, -0.58 + 0.06 * drift),
                      radius: 1.15,
                      colors: [
                        visual.accent
                            .withValues(alpha: activeTheme.isDark ? 0.24 : 0.14),
                        visual.secondary
                            .withValues(alpha: activeTheme.isDark ? 0.10 : 0.06),
                        activeTheme.scaffoldBackground,
                      ],
                      stops: const [0.0, 0.42, 1.0],
                    ),
                  ),
                );
              },
            ),
          ),

          // Main Content
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Editorial Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: activeTheme.inkForeground,
                        ),
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/settings');
                          }
                        },
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Study Style',
                              style: AppTheme.headingStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: activeTheme.inkForeground,
                              ),
                            ),
                            Text(
                              'Choose how your workspace orients itself',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: activeTheme.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: visual.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: visual.accent.withValues(alpha: 0.32),
                          ),
                        ),
                        child: Text(
                          '${_focusedIndex + 1}/${_styles.length}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: visual.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Body for small phones & 2x text scale safety
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      children: [
                        const SizedBox(height: 10),

                        // Kinetic 3D Parallax Showcase Carousel
                        SizedBox(
                          height: heroHeight,
                          child: PageView.builder(
                            controller: _pageController,
                            physics: const BouncingScrollPhysics(),
                            itemCount: _styles.length,
                            itemBuilder: (context, index) {
                              final style = _styles[index];
                              final itemVisual = _visualFor(style);
                              final delta = _currentPage - index;
                              final absDelta = delta.abs().clamp(0.0, 1.0);
                              final scale = 1.0 - (absDelta * 0.10);
                              final tiltY = (delta * 0.22).clamp(-0.28, 0.28);
                              final lift = absDelta * 14.0;
                              final opacity = (1.0 - (absDelta * 0.32)).clamp(0.55, 1.0);

                              return Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0012)
                                  ..rotateY(tiltY)
                                  ..translateByDouble(0.0, lift, 0.0, 1.0)
                                  ..scaleByDouble(scale, scale, 1.0, 1.0),
                                child: Opacity(
                                  opacity: opacity,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 8,
                                    ),
                                    child: GestureDetector(
                                      onTap: () {
                                        if (index != _focusedIndex) {
                                          _jumpToStyle(index);
                                        }
                                      },
                                      child: _OrientationHeroCard(
                                        style: style,
                                        visual: itemVisual,
                                        isActive: profile.studyStyle == style,
                                        isCentered: index == _focusedIndex,
                                        ambient: _ambientController,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Precision Animated Dock Rail
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _OrientationDockRail(
                            styles: _styles,
                            focusedIndex: _focusedIndex,
                            activeStyle: profile.studyStyle,
                            visualOf: _visualFor,
                            onTap: _jumpToStyle,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Bold Kinetic Orientation Spec Panel
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _OrientationSpecPanel(
                            style: focusedStyle,
                            visual: visual,
                            isCurrentActive: isCurrentActive,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          decoration: BoxDecoration(
            color: activeTheme.scaffoldBackground.withValues(alpha: 0.92),
            border: Border(
              top: BorderSide(
                color: activeTheme.borderSubtle.withValues(alpha: 0.65),
              ),
            ),
          ),
          child: ApplePressable(
            onTap: isCurrentActive ? null : () => _applyFocused(focusedStyle),
            pressedScale: 0.97,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: isCurrentActive
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [visual.accent, visual.secondary],
                      ),
                color: isCurrentActive
                    ? visual.accent.withValues(alpha: 0.12)
                    : null,
                borderRadius: BorderRadius.circular(18),
                border: isCurrentActive
                    ? Border.all(
                        color: visual.accent.withValues(alpha: 0.40),
                        width: 1.4,
                      )
                    : null,
                boxShadow: isCurrentActive
                    ? null
                    : [
                        BoxShadow(
                          color: visual.accent.withValues(alpha: 0.34),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: isCurrentActive || _justApplied
                    ? Row(
                        key: const ValueKey('active_btn'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 19,
                            color: visual.accent,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Active Orientation',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: visual.accent,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        key: ValueKey('apply_${focusedStyle.id}'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Apply ${focusedStyle.label}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 19,
                            color: Colors.white,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrientationVisual {
  final String shortLabel;
  final String tagline;
  final Color accent;
  final Color secondary;
  final IconData icon;
  final double focusWeight;
  final double plannerWeight;
  final double syllabusWeight;

  const _OrientationVisual({
    required this.shortLabel,
    required this.tagline,
    required this.accent,
    required this.secondary,
    required this.icon,
    required this.focusWeight,
    required this.plannerWeight,
    required this.syllabusWeight,
  });
}

class _OrientationHeroCard extends StatelessWidget {
  final StudyStyle style;
  final _OrientationVisual visual;
  final bool isActive;
  final bool isCentered;
  final Animation<double> ambient;

  const _OrientationHeroCard({
    required this.style,
    required this.visual,
    required this.isActive,
    required this.isCentered,
    required this.ambient,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: theme.isDark
              ? [
                  Color.lerp(const Color(0xFF0F172A), visual.accent, 0.22)!,
                  const Color(0xFF0B1120),
                ]
              : [
                  Colors.white,
                  Color.lerp(Colors.white, visual.accent, 0.08)!,
                ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isCentered
              ? visual.accent.withValues(alpha: 0.65)
              : theme.borderSubtle,
          width: isCentered ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: isCentered ? 0.24 : 0.06),
            blurRadius: isCentered ? 28 : 14,
            offset: Offset(0, isCentered ? 14 : 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            // Soft corner glowing orb
            Positioned(
              top: -40,
              right: -30,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      visual.accent.withValues(alpha: 0.24),
                      visual.accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top pill row
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [visual.accent, visual.secondary],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          visual.icon,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          style.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: theme.inkForeground,
                          ),
                        ),
                      ),
                      if (isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: visual.accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'ACTIVE',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: visual.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Living Animated Mini Home Blueprint
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.isDark
                            ? Colors.black.withValues(alpha: 0.28)
                            : theme.scaffoldBackground.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: visual.accent.withValues(alpha: 0.16),
                        ),
                      ),
                      child: AnimatedBuilder(
                        animation: ambient,
                        builder: (context, _) {
                          final t = ambient.value;
                          return switch (style) {
                            StudyStyle.balanced => _BalancedLivingMock(
                                t: t,
                                accent: visual.accent,
                                secondary: visual.secondary,
                              ),
                            StudyStyle.focusGoal => _FocusGoalLivingMock(
                                t: t,
                                accent: visual.accent,
                                secondary: visual.secondary,
                              ),
                            StudyStyle.planner => _PlannerLivingMock(
                                t: t,
                                accent: visual.accent,
                                secondary: visual.secondary,
                              ),
                            StudyStyle.syllabus => _SyllabusLivingMock(
                                t: t,
                                accent: visual.accent,
                                secondary: visual.secondary,
                              ),
                          };
                        },
                      ),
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

class _BalancedLivingMock extends StatelessWidget {
  final double t;
  final Color accent;
  final Color secondary;
  const _BalancedLivingMock({
    required this.t,
    required this.accent,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
    return Column(
      children: [
        // Mini Clock Card
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.18),
                  secondary.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _mockBar(44, 6, theme.mutedText.withValues(alpha: 0.35)),
                      const SizedBox(height: 5),
                      _mockBar(66, 12, theme.inkForeground.withValues(alpha: 0.78)),
                    ],
                  ),
                ),
                SizedBox(
                  width: 42,
                  height: 42,
                  child: CustomPaint(
                    painter: _MiniClockPainter(t: t, accent: accent),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 7),
        // Mini Goal Pill
        Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: theme.cardBackground,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: accent.withValues(alpha: 0.22 + 0.18 * pulse),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.flag_rounded, size: 11, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: _mockBar(double.infinity, 5, accent.withValues(alpha: 0.35)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        // Mini Agenda + Project Row
        Expanded(
          flex: 4,
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: theme.cardBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _mockBar(36, 5, accent.withValues(alpha: 0.55)),
                      const SizedBox(height: 5),
                      _mockBar(double.infinity, 4, theme.borderSubtle),
                      const SizedBox(height: 4),
                      _mockBar(42, 4, theme.borderSubtle),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: theme.cardBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _mockBar(32, 5, secondary.withValues(alpha: 0.65)),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: 0.45 + 0.35 * pulse,
                          minHeight: 5,
                          backgroundColor: theme.borderSubtle,
                          valueColor: AlwaysStoppedAnimation<Color>(secondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FocusGoalLivingMock extends StatelessWidget {
  final double t;
  final Color accent;
  final Color secondary;
  const _FocusGoalLivingMock({
    required this.t,
    required this.accent,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Pulsing Hero Focus Stage
        Expanded(
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 82 + 16 * pulse,
                  height: 82 + 16 * pulse,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.08 + 0.06 * pulse),
                  ),
                ),
                SizedBox(
                  width: 78,
                  height: 78,
                  child: CustomPaint(
                    painter: _OrbitalSweepPainter(
                      t: t,
                      accent: accent,
                      secondary: secondary,
                    ),
                  ),
                ),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent, secondary],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.42),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Active Study Goal Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: theme.cardBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.flag_rounded, size: 12, color: accent),
                  const SizedBox(width: 5),
                  _mockBar(66, 6, theme.inkForeground.withValues(alpha: 0.78)),
                  const Spacer(),
                  _mockBar(24, 5, accent.withValues(alpha: 0.65)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: 0.35 + 0.55 * t,
                  minHeight: 4.5,
                  backgroundColor: theme.borderSubtle,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlannerLivingMock extends StatelessWidget {
  final double t;
  final Color accent;
  final Color secondary;
  const _PlannerLivingMock({
    required this.t,
    required this.accent,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final step = (t * 3).floor();
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    return Column(
      children: [
        // Command Header
        Row(
          children: [
            _mockBar(58, 9, theme.inkForeground.withValues(alpha: 0.80)),
            const Spacer(),
            Container(
              width: 34,
              height: 16,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Animated Checklist Tasks
        for (var i = 0; i < 3; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
            decoration: BoxDecoration(
              color: theme.cardBackground,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: i == step
                    ? accent.withValues(alpha: 0.5)
                    : theme.borderSubtle.withValues(alpha: 0.65),
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= step ? accent : Colors.transparent,
                    border: Border.all(color: accent, width: 1.5),
                  ),
                  child: i <= step
                      ? const Icon(Icons.check_rounded,
                          size: 9, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _mockBar(
                    double.infinity,
                    5,
                    theme.inkForeground
                        .withValues(alpha: i <= step ? 0.35 : 0.65),
                  ),
                ),
              ],
            ),
          ),
        const Spacer(),
        // Dual Project Bars
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: theme.cardBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: 0.45 + 0.40 * pulse,
                  minHeight: 5,
                  backgroundColor: theme.borderSubtle,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: 0.72 - 0.32 * pulse,
                  minHeight: 5,
                  backgroundColor: theme.borderSubtle,
                  valueColor: AlwaysStoppedAnimation<Color>(secondary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SyllabusLivingMock extends StatelessWidget {
  final double t;
  final Color accent;
  final Color secondary;
  const _SyllabusLivingMock({
    required this.t,
    required this.accent,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final colors = [accent, secondary, const Color(0xFF0EA5E9)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // MBBS Year Spotlight Ribbon
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'MBBS ATLAS',
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: accent,
                ),
              ),
            ),
            const Spacer(),
            Icon(Icons.auto_stories_rounded, size: 14, color: accent),
          ],
        ),
        const SizedBox(height: 10),
        // Floating Subject Deck Stack
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      math.sin((t + i * 0.25) * 2 * math.pi) * 4.0,
                    ),
                    child: Container(
                      margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            colors[i].withValues(alpha: 0.24),
                            theme.cardBackground,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors[i].withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: colors[i].withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const Spacer(),
                          _mockBar(double.infinity, 5, colors[i].withValues(alpha: 0.6)),
                          const SizedBox(height: 4),
                          _mockBar(24, 4, theme.borderSubtle),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        // Module Queue Pill
        Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: theme.cardBackground,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
              ),
              const SizedBox(width: 6),
              Expanded(child: _mockBar(double.infinity, 4.5, theme.borderSubtle)),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _mockBar(double width, double height, Color color) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
      ),
    );

class _MiniClockPainter extends CustomPainter {
  final double t;
  final Color accent;
  const _MiniClockPainter({required this.t, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = accent.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    final angle = (t * 2 * math.pi) - math.pi / 2;
    final tip = Offset(c.dx + math.cos(angle) * (r - 5), c.dy + math.sin(angle) * (r - 5));
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = accent
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 2.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _MiniClockPainter old) =>
      old.t != t || old.accent != accent;
}

class _OrbitalSweepPainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color secondary;
  const _OrbitalSweepPainter({
    required this.t,
    required this.accent,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 3;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = accent.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    final start = t * 2 * math.pi - math.pi / 2;
    canvas.drawArc(
      rect,
      start,
      math.pi * 0.9,
      false,
      Paint()
        ..shader = SweepGradient(
          colors: [secondary.withValues(alpha: 0.2), accent],
          transform: GradientRotation(start),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitalSweepPainter old) =>
      old.t != t || old.accent != accent;
}

class _OrientationDockRail extends StatelessWidget {
  final List<StudyStyle> styles;
  final int focusedIndex;
  final StudyStyle activeStyle;
  final _OrientationVisual Function(StudyStyle) visualOf;
  final ValueChanged<int> onTap;

  const _OrientationDockRail({
    required this.styles,
    required this.focusedIndex,
    required this.activeStyle,
    required this.visualOf,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: theme.cardBackground.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.borderSubtle),
      ),
      child: Row(
        children: [
          for (var i = 0; i < styles.length; i++) ...[
            Builder(
              builder: (_) {
                final s = styles[i];
                final v = visualOf(s);
                final focused = i == focusedIndex;
                return Expanded(
                  flex: focused ? 14 : 10,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: focused
                            ? v.accent.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                        border: focused
                            ? Border.all(
                                color: v.accent.withValues(alpha: 0.42),
                              )
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            v.icon,
                            size: 16,
                            color: focused ? v.accent : theme.mutedText,
                          ),
                          if (focused) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                v.shortLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: v.accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _OrientationSpecPanel extends StatelessWidget {
  final StudyStyle style;
  final _OrientationVisual visual;
  final bool isCurrentActive;

  const _OrientationSpecPanel({
    required this.style,
    required this.visual,
    required this.isCurrentActive,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final topThree = style.defaultOrder.take(3).toList();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardBackground.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: visual.accent.withValues(alpha: 0.24),
        ),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        ),
        child: Column(
          key: ValueKey(style.id),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              visual.tagline.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.15,
                color: visual.accent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              style.label,
              style: AppTheme.headingStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: theme.inkForeground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              style.description,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: theme.mutedText,
              ),
            ),
            const SizedBox(height: 16),

            // Orientation Layout Emphasis Meters (preset weighting, not tracking)
            _EmphasisMeter(
              label: 'Focus & Goal',
              weight: visual.focusWeight,
              color: const Color(0xFFF97316),
            ),
            const SizedBox(height: 8),
            _EmphasisMeter(
              label: 'Tasks & Projects',
              weight: visual.plannerWeight,
              color: const Color(0xFF0D9488),
            ),
            const SizedBox(height: 8),
            _EmphasisMeter(
              label: 'MBBS Syllabus',
              weight: visual.syllabusWeight,
              color: const Color(0xFF6366F1),
            ),
            const SizedBox(height: 16),

            // Top 3 Home Priority Stack
            Text(
              'OPENING HOME STACK',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: theme.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < topThree.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: i == 0
                          ? visual.accent.withValues(alpha: 0.14)
                          : theme.scaffoldBackground,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: i == 0
                            ? visual.accent.withValues(alpha: 0.42)
                            : theme.borderSubtle,
                      ),
                    ),
                    child: Text(
                      '0${i + 1} · ${topThree[i].label}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: i == 0 ? visual.accent : theme.inkForeground,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmphasisMeter extends StatelessWidget {
  final String label;
  final double weight;
  final Color color;

  const _EmphasisMeter({
    required this.label,
    required this.weight,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    return Row(
      children: [
        SizedBox(
          width: 116,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.inkForeground,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Container(
              height: 7,
              color: color.withValues(alpha: 0.12),
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: weight.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 420),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                builder: (context, value, _) => FractionallySizedBox(
                  widthFactor: value,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
