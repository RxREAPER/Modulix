import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/timer_theme.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/app_state_provider.dart';
import '../../widgets/timer/ambient_sound_sheet.dart';
import '../../widgets/timer/timer_background_picker.dart';
import '../../widgets/timer/task_picker_sheet.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'fullscreen_timer_screen.dart';
import '../../theme/app_theme.dart';
import '../../models/daily_desk_task.dart';
import '../../providers/daily_tasks_provider.dart';
import '../../widgets/animations/animated_check_stroke.dart';
import '../../widgets/animations/animated_strike_text.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/in_situ_hint_pill.dart';
import '../../widgets/discovery_pulse.dart';
import '../../widgets/timer/medical_wave_visualizer.dart';
import '../../services/study_presence_service.dart';
import '../../services/battery_optimization_service.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/timer/battery_optimization_sheet.dart';

class FocusTimerScreen extends ConsumerStatefulWidget {
  final String? initialSubjectId;
  final String? initialSubjectName;
  final String? initialTopicId;
  final String? initialTopicTitle;
  final String? initialChapterName;
  final String initialTopicType;
  final int? initialDurationMins;

  const FocusTimerScreen({
    super.key,
    this.initialSubjectId,
    this.initialSubjectName,
    this.initialTopicId,
    this.initialTopicTitle,
    this.initialChapterName,
    this.initialTopicType = 'standalone',
    this.initialDurationMins,
  });

  @override
  ConsumerState<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends ConsumerState<FocusTimerScreen> with WidgetsBindingObserver {
  bool _initialized = false;
  VideoPlayerController? _videoCtrl;
  String? _currentVideoPath;
  bool _isBatteryOptimizedExempt = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Enter fullscreen automatically
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Keep screen awake if enabled
    final keepAwake = ref.read(focusTimerProvider).keepScreenAwake;
    if (keepAwake) {
      WakelockPlus.enable();
    }
    _checkBatteryOptimization();
    // Seed task from external caller (e.g. module timeline)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeSetTask();
      _syncBackgroundVideo();
    });
  }

  Future<void> _checkBatteryOptimization() async {
    final exempt = await BatteryOptimizationService.instance.isIgnoringBatteryOptimizations();
    if (mounted) {
      setState(() => _isBatteryOptimizedExempt = exempt);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ensureVideoPlaying();
      _checkBatteryOptimization();
    }
  }

  void _ensureVideoPlaying() {
    final ctrl = _videoCtrl;
    if (ctrl != null && ctrl.value.isInitialized && !ctrl.value.isPlaying) {
      ctrl.play();
    }
  }

  void _syncBackgroundVideo() {
    final theme = ref.read(focusTimerProvider).theme;
    if (theme.videoAssetPath != _currentVideoPath) {
      _currentVideoPath = theme.videoAssetPath;
      if (_videoCtrl != null) {
        _videoCtrl!.dispose();
        _videoCtrl = null;
      }

      if (theme.videoAssetPath != null) {
        final ctrl = VideoPlayerController.asset(
          theme.videoAssetPath!,
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
        );
        _videoCtrl = ctrl;
        ctrl.initialize().then((_) {
          if (!mounted) return;
          ctrl.setLooping(true);
          ctrl.setVolume(0.0);
          ctrl.play();
          setState(() {});
        }).catchError((e, st) {
          debugPrint('FocusTimer video initialization failed: $e\n$st');
        });
      } else {
        setState(() {});
      }
    } else {
      _ensureVideoPlaying();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    _videoCtrl?.dispose();
    _videoCtrl = null;
    // Restore system UI only when leaving the timer
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _maybeSetTask() {
    if (_initialized) return;
    _initialized = true;
    if (widget.initialSubjectId != null) {
      ref.read(focusTimerProvider.notifier).setTask(
        subjectId: widget.initialSubjectId!,
        subjectName: widget.initialSubjectName ?? widget.initialSubjectId!,
        topicId: widget.initialTopicId,
        topicTitle: widget.initialTopicTitle ?? 'Study Session',
        chapterName: widget.initialChapterName ?? '',
        topicType: widget.initialTopicType,
        durationMins: widget.initialDurationMins,
      );
    }
  }

  String _fmtFull(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    final s = secs % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _handleFinish(BuildContext ctx) async {
    final notifier = ref.read(focusTimerProvider.notifier);
    final timerState = ref.read(focusTimerProvider);

    if (!timerState.sessionActive || timerState.focusSecondsElapsed == 0) {
      if (timerState.focusSecondsElapsed == 0 && timerState.sessionActive) {
        notifier.reset();
        ModulixToast.showInfo(
          ctx,
          message: 'No focus time elapsed to record',
        );
      } else {
        ModulixToast.showInfo(
          ctx,
          message: 'Start a focus session before finishing',
        );
      }
      return;
    }

    final log = await notifier.finishSession();

    if (!mounted || !ctx.mounted) return;

    if (log == null) {
      ModulixToast.showInfo(
        ctx,
        message: 'No focus time elapsed to record',
      );
      return;
    }

    // Show session summary dialog
    await showDialog(
      context: ctx,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      barrierDismissible: false,
      builder: (dCtx) => _SessionDoneDialog(
        subjectName: timerState.hasTarget ? timerState.subjectName : 'General Focus',
        topicTitle: timerState.hasTarget ? timerState.topicTitle : 'Study Session',
        focusSecs: timerState.focusSecondsElapsed,
        breakSecs: timerState.breakSecondsElapsed,
        modeName: _modeName(timerState.mode),
        theme: timerState.theme,
        isLight: timerState.theme.isLight,
        onDone: () {
          Navigator.of(dCtx).pop();
          notifier.reset();
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/');
          }
          ModulixToast.showSuccess(
            context,
            message: 'Focus session recorded',
            actionLabel: 'View Stats',
            onAction: () => context.go('/analytics'),
          );
        },
        onViewAnalytics: () {
          Navigator.of(dCtx).pop();
          notifier.reset();
          if (timerState.subjectId.isNotEmpty &&
              timerState.subjectId != 'general' &&
              timerState.subjectId != 'tasks') {
            context.go('/curriculum/${timerState.subjectId}/analytics');
          } else {
            context.go('/analytics');
          }
        },
        onStartAnother: () {
          Navigator.of(dCtx).pop();
          notifier.resetSessionForSameTask();
        },
      ),
    );
  }

  Widget _buildPomodoroCycleRow(FocusTimerState timer, bool isLight, Color accent) {
    final total = timer.pomodoroTotalCycles;
    final completed = timer.pomodoroCompletedCycles;
    final current = timer.pomodoroCurrentCycle;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isLight
            ? const Color(0xFFF1F5F9).withValues(alpha: 0.9)
            : Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLight ? const Color(0xFFE2E8F0) : Colors.white.withValues(alpha: 0.15),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'CYCLE $current OF $total',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: isLight ? const Color(0xFF475569) : Colors.white70,
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(total, (i) {
              final cycleNum = i + 1;
              final isCompleted = cycleNum <= completed;
              final isActive = cycleNum == current && !timer.isBreak;
              final isIntervalBreak = (cycleNum % timer.pomodoroLongBreakInterval == 0);

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? const Color(0xFF10B981)
                      : (isActive ? accent : (isLight ? const Color(0xFFCBD5E1) : Colors.white24)),
                  border: isIntervalBreak
                      ? Border.all(color: const Color(0xFFF59E0B), width: 1.2)
                      : null,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  void _showCustomMinutesDialog({
    required BuildContext context,
    required String title,
    required int currentMins,
    required int minMins,
    required int maxMins,
    required ValueChanged<int> onSave,
  }) {
    showDialog(
      context: context,
      builder: (dCtx) => _CustomMinutesDialog(
        title: title,
        currentMins: currentMins,
        minMins: minMins,
        maxMins: maxMins,
        onSave: onSave,
      ),
    );
  }

  String _modeName(TimerMode m) {
    switch (m) {
      case TimerMode.pomodoro: return 'Pomodoro';
      case TimerMode.countUp: return 'Count-Up';
      case TimerMode.moduleLinked: return 'Pomodoro';
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    ref.listen<bool>(
      focusTimerProvider.select((s) => s.keepScreenAwake),
      (prev, next) {
        if (next) {
          WakelockPlus.enable();
        } else {
          WakelockPlus.disable();
        }
      },
    );

    ref.listen<String?>(
      focusTimerProvider.select((s) => s.theme.videoAssetPath),
      (prev, next) {
        if (prev != next) {
          _syncBackgroundVideo();
        }
      },
    );

    final timer = ref.watch(focusTimerProvider);
    final notifier = ref.read(focusTimerProvider.notifier);
    final theme = timer.theme;
    final isLight = theme.isLight;
    final sndActive = timer.activeSoundId != 'none' || AmbientAudioService.instance.isPlaying;

    final displaySecs = timer.regularDisplaySeconds;

    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        try {
          context.go('/');
        } catch (_) {}
      },
      child: Scaffold(
        backgroundColor: theme.backgroundColor,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // ── LIVE VIDEO / ASSET BACKGROUND ──────────────────────────
            if (theme.hasVideo && _videoCtrl != null && _videoCtrl!.value.isInitialized)
              Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _videoCtrl!.value.size.width,
                    height: _videoCtrl!.value.size.height,
                    child: VideoPlayer(_videoCtrl!),
                  ),
                ),
              )
            else if (theme.thumbnailAssetPath != null)
              Positioned.fill(
                child: Image.asset(
                  theme.thumbnailAssetPath!,
                  fit: BoxFit.cover,
                ),
              ),

            // Subtle dark overlay ONLY when live video/custom background is active
            if (theme.hasVideo || theme.thumbnailAssetPath != null)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.52),
                        Colors.black.withValues(alpha: 0.20),
                        Colors.black.withValues(alpha: 0.68),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),

            // ── ABSOLUTE CENTERPIECE (DEAD-CENTER OF THE SCREEN) ─────────
            // From Unit heading to Phase badge, centered vertically & horizontally
            // ZERO drop shadows as requested
            Positioned.fill(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 1 & 2. Subject & Topic (Tappable to configure or active bound task card)
                    if (timer.isTaskBound) ...[
                      _BoundTaskHeaderCard(
                        isLight: isLight,
                        theme: theme,
                      ),
                    ] else ...[
                      ApplePressable(
                        onTap: () => _SessionConfigSheet.show(
                          context,
                          onShowCustomDialog: _showCustomMinutesDialog,
                        ),
                        pressedScale: 0.97,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                timer.hasTarget
                                    ? timer.subjectName
                                    : 'NO TARGET SELECTED',
                                textAlign: TextAlign.center,
                                style: AppTheme.headingStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: isLight ? theme.accentColor : Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 28),
                              child: Text(
                                timer.hasTarget
                                    ? (timer.chapterName.isNotEmpty
                                        ? '${timer.chapterName} · ${timer.topicTitle}'
                                        : timer.topicTitle)
                                    : 'Select a study target & mode to start',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    // 3. Study Time: Heading
                    Text(
                      'Study Time:',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: isLight ? const Color(0xFF0F172A) : Colors.white,
                      ),
                    ),

                    const SizedBox(height: 6),

                    // 4. BIG TIMER DISPLAY (00:00:00) — Dead-Center, Monospace, No Shadows
                    Text(
                        _fmtFull(displaySecs),
                        style: TextStyle(
                          fontSize: 66,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'monospace',
                          color: isLight ? const Color(0xFF0F172A) : Colors.white,
                          letterSpacing: -1,
                          height: 1.0,
                        ),
                      ),

                    const SizedBox(height: 10),

                    // Acoustic ECG / Frequency Waveform Visualizer
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 52),
                      child: MedicalWaveVisualizer(
                        height: 22,
                        color: isLight ? theme.accentColor : Colors.tealAccent.shade200,
                        showBaseline: true,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 5. Total Break Readout
                    Text(
                      'Total Break: ${_fmtFull(timer.breakSecondsElapsed)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 4),

                    // 6. Total Time Readout
                    Text(
                      'Total Time (Current): ${_fmtFull(timer.focusSecondsElapsed + timer.breakSecondsElapsed)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.9),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Pomodoro Integrated Cycle Indicator
                    if (timer.mode == TimerMode.pomodoro && timer.hasTarget) ...[
                      _buildPomodoroCycleRow(timer, isLight, theme.accentColor),
                      const SizedBox(height: 12),
                    ],

                    // 7. Phase Label Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: (!timer.hasTarget
                                ? const Color(0xFF64748B)
                                : (timer.isBreak
                                    ? const Color(0xFFF59E0B)
                                    : (timer.isRunning
                                        ? const Color(0xFF10B981)
                                        : theme.accentColor)))
                            .withValues(alpha: isLight ? 0.12 : 0.20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        !timer.hasTarget
                            ? '○  AWAITING TARGET'
                            : (timer.isBreak
                                ? (timer.isLongBreak ? '●  LONG BREAK' : '●  BREAK')
                                : (timer.isRunning ? '●  FOCUSING' : '○  READY')),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: !timer.hasTarget
                              ? (isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.70))
                              : (timer.isBreak
                                  ? (isLight ? const Color(0xFFD97706) : Colors.orange.shade300)
                                  : (timer.isRunning
                                      ? (isLight ? const Color(0xFF059669) : Colors.green.shade300)
                                      : (isLight ? theme.accentColor : Colors.white))),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── TOP CONTROLS: CENTER-UP PILL & RIGHT VERTICAL ACTIONS DOCK ─
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Stack(
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.none,
                    children: [
                      // ── TOP-LEFT: Active Peer Count (Subtle Live Indicator)
                      Align(
                        alignment: Alignment.topLeft,
                        child: Consumer(
                          builder: (context, ref, _) {
                            final presence = ref.watch(studyPresenceProvider);
                            final count = presence.activeDoctorsCount;
                            if (count <= 0) return const SizedBox.shrink();
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: isLight
                                    ? Colors.white.withValues(alpha: 0.92)
                                    : Colors.black.withValues(alpha: 0.38),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isLight
                                      ? const Color(0xFFE2E8F0)
                                      : Colors.white.withValues(alpha: 0.20),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$count in focus',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isLight
                                          ? const Color(0xFF047857)
                                          : Colors.white.withValues(alpha: 0.9),
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),

                      // ── CENTER-UP: "SET-UP" Config Pill (True Horizontal Center)
                      Align(
                        alignment: Alignment.topCenter,
                        child: ApplePressable(
                          onTap: () => _SessionConfigSheet.show(
                            context,
                            onShowCustomDialog: _showCustomMinutesDialog,
                          ),
                          pressedScale: 0.94,
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            decoration: BoxDecoration(
                              color: isLight ? Colors.white : Colors.black.withValues(alpha: 0.38),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: isLight ? const Color(0xFFE2E8F0) : Colors.white.withValues(alpha: 0.35),
                                width: 1.3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isLight ? const Color(0x14000000) : Colors.black.withValues(alpha: 0.30),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 16,
                                  color: theme.accentColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'SET-UP',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                    color: isLight ? const Color(0xFF0F172A) : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // ── RIGHT VERTICAL DOCK: X, Palette, Sound, Fullscreen ─
                      Align(
                        alignment: Alignment.topRight,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            // 1. Close "X" Button (topmost)
                            _GlassBtn(
                              icon: Icons.close_rounded,
                              isLight: isLight,
                              color: isLight ? const Color(0xFF0F172A) : Colors.white,
                              onTap: () {
                                if (context.canPop()) {
                                  context.pop();
                                } else {
                                  context.go('/');
                                }
                              },
                            ),
                            const SizedBox(height: 10),

                            // 2. Background Theme Palette Button (below X)
                            _GlassBtn(
                              icon: Icons.palette_outlined,
                              isLight: isLight,
                              color: isLight ? const Color(0xFF0F172A) : theme.inkColor,
                              onTap: () => TimerBackgroundPicker.show(
                                context,
                                activeTheme: theme,
                                onSelectTheme: (newTheme) {
                                  notifier.setTheme(newTheme);
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    _syncBackgroundVideo();
                                  });
                                },
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 3. Ambient Sound Button (below Palette)
                            _GlassBtn(
                              icon: sndActive ? Icons.graphic_eq_rounded : Icons.volume_off_rounded,
                              isLight: isLight,
                              color: sndActive
                                  ? const Color(0xFF6C3BAA)
                                  : (isLight ? const Color(0xFF0F172A) : theme.inkColor),
                              pulsing: sndActive,
                              onTap: () => AmbientSoundSheet.show(
                                context,
                                activeSoundId: timer.activeSoundId,
                                onSelectSound: (id) {
                                  notifier.setSound(AmbientAudioService.instance.activeId);
                                },
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 4. Fullscreen Flip Clock Button (below Sound)
                            DiscoveryPulse(
                              prefKey: 'pulse_flip_clock_seen',
                              pulseColor: isLight ? AppTheme.primaryBlue : theme.accentColor,
                              borderRadius: 14,
                              child: _GlassBtn(
                                icon: Icons.fullscreen_rounded,
                                isLight: isLight,
                                color: isLight ? const Color(0xFF0F172A) : theme.inkColor,
                                onTap: () => Navigator.push(
                                  context,
                                  PageRouteBuilder(
                                    opaque: true,
                                    transitionDuration: const Duration(milliseconds: 340),
                                    reverseTransitionDuration: const Duration(milliseconds: 240),
                                    pageBuilder: (_, __, ___) => const FullscreenTimerScreen(),
                                    transitionsBuilder: (_, anim, __, child) {
                                      final curved = CurvedAnimation(
                                        parent: anim,
                                        curve: Curves.easeOutCubic,
                                        reverseCurve: Curves.easeInCubic,
                                      );
                                      return ScaleTransition(
                                        scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
                                        child: FadeTransition(opacity: curved, child: child),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            if (!_isBatteryOptimizedExempt) ...[
                              const SizedBox(height: 10),
                              Tooltip(
                                message: 'Set up uninterrupted focus',
                                child: _GlassBtn(
                                  icon: Icons.battery_alert_rounded,
                                  isLight: isLight,
                                  color: isLight
                                      ? const Color(0xFFD97706)
                                      : Colors.amber,
                                  pulsing: true,
                                  onTap: () async {
                                    await BatteryOptimizationSheet.show(
                                        context);
                                    if (mounted) _checkBatteryOptimization();
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── IN-SITU HINT PILL: DOCKING & FLIP CLOCK ───────────────────
            Positioned(
              bottom: 84,
              left: 20,
              right: 20,
              child: Center(
                child: InSituHintPill(
                  prefKey: 'hint_focus_timer_dock_seen',
                  message: 'Tap (X) to dock into a floating mini-timer, or tap Fullscreen for bedside flip clock',
                  icon: Icons.picture_in_picture_alt_rounded,
                  backgroundColor: isLight ? Colors.white.withValues(alpha: 0.92) : Colors.black.withValues(alpha: 0.65),
                  borderColor: isLight ? const Color(0xFFCBD5E1) : Colors.white.withValues(alpha: 0.35),
                  textColor: isLight ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
            ),

            // ── BOTTOM CONTROLS (BALANCED & ERGONOMIC) ────────────────────
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
                  child: Row(
                      children: [
                        // Break toggle
                        _ControlBtn(
                          icon: timer.isBreak ? Icons.coffee_rounded : Icons.coffee_outlined,
                          label: timer.isBreak ? 'End Break' : 'Break',
                          isLight: isLight,
                          color: timer.isBreak
                              ? theme.accentColor
                              : (isLight ? const Color(0xFF0F172A) : Colors.white),
                          bg: isLight ? Colors.white : Colors.white.withValues(alpha: 0.12),
                          borderColor: isLight ? const Color(0xFFE2E8F0) : Colors.white.withValues(alpha: 0.30),
                          onTap: () {
                            final willBeBreak = !timer.isBreak;
                            notifier.toggleBreak();
                            if (willBeBreak) {
                              ModulixToast.showInfo(
                                context,
                                message: 'Break time started · Take a breath',
                                icon: Icons.coffee_rounded,
                              );
                            } else {
                              ModulixToast.showInfo(
                                context,
                                message: 'Break ended · Ready to focus',
                                icon: Icons.fitness_center_rounded,
                              );
                            }
                          },
                        ),
                        const SizedBox(width: 12),

                        // Main Play/Pause Button (48 height, dynamic theme accent or slate)
                        Expanded(
                          child: ApplePressable(
                            pressedScale: 0.95,
                            borderRadius: BorderRadius.circular(24),
                            onTap: () {
                              if (!timer.hasTarget && !timer.isRunning) {
                                _SessionConfigSheet.show(
                                  context,
                                  onShowCustomDialog: _showCustomMinutesDialog,
                                );
                                return;
                              }
                              final wasRunning = timer.isRunning;
                              notifier.startOrPause();
                              if (wasRunning) {
                                ModulixToast.showInfo(
                                  context,
                                  message: timer.isBreak ? 'Break timer paused' : 'Focus paused · Break started',
                                  icon: Icons.pause_rounded,
                                );
                              } else {
                                final label = timer.hasTarget ? timer.topicTitle : '${timer.pomodoroMinutes}m Focus';
                                ModulixToast.showInfo(
                                  context,
                                  message: 'Focus session active · $label',
                                  icon: Icons.play_arrow_rounded,
                                );
                              }
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: timer.isRunning
                                    ? const Color(0xFF0F172A)
                                    : theme.accentColor,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: (timer.isRunning
                                            ? const Color(0xFF0F172A)
                                            : theme.accentColor)
                                        .withValues(alpha: 0.28),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    timer.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    timer.isRunning ? 'PAUSE' : (timer.sessionActive ? 'RESUME' : 'START'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 12),

                        // Finish Button
                        _ControlBtn(
                          icon: Icons.check_rounded,
                          label: 'Finish',
                          isLight: isLight,
                          color: (timer.sessionActive || timer.focusSecondsElapsed > 0)
                              ? theme.accentColor
                              : (isLight ? const Color(0xFF94A3B8) : Colors.white.withValues(alpha: 0.4)),
                          bg: isLight ? Colors.white : Colors.white.withValues(alpha: 0.12),
                          borderColor: isLight ? const Color(0xFFE2E8F0) : Colors.white.withValues(alpha: 0.30),
                          onTap: () => _handleFinish(context),
                        ),
                      ],
                    ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Unified Session Config Bottom Sheet ───────────────────────────────────────
class _SessionConfigSheet extends ConsumerWidget {
  final BuildContext parentContext;
  final Function({
    required BuildContext context,
    required String title,
    required int currentMins,
    required int minMins,
    required int maxMins,
    required ValueChanged<int> onSave,
  }) onShowCustomDialog;

  const _SessionConfigSheet({
    required this.parentContext,
    required this.onShowCustomDialog,
  });

  static void show(
    BuildContext context, {
    required Function({
      required BuildContext context,
      required String title,
      required int currentMins,
      required int minMins,
      required int maxMins,
      required ValueChanged<int> onSave,
    }) onShowCustomDialog,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 300),
        reverseDuration: Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      ),
      builder: (_) => _SessionConfigSheet(
        parentContext: context,
        onShowCustomDialog: onShowCustomDialog,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(focusTimerProvider);
    final notifier = ref.read(focusTimerProvider.notifier);
    final hasStudyTarget = timer.subjectId.isNotEmpty ||
        (timer.topicId?.isNotEmpty ?? false) ||
        (timer.boundTaskId?.isNotEmpty ?? false);
    final accent = timer.theme.accentColor;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;
    final surface = AppTheme.cardWhite;
    final line = AppTheme.borderLight;

    void chooseTarget() {
      if (timer.sessionActive || timer.isRunning || timer.isAutoBreak) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Finish your current session before choosing another task.'),
        ));
        return;
      }
      Navigator.pop(context);
      if (!parentContext.mounted) return;
      TaskPickerSheet.show(parentContext, theme: timer.theme, onSelect: (task) {
        notifier.setTask(subjectId: task.subjectId, subjectName: task.subjectName,
          topicId: task.topicId, topicTitle: task.topicTitle,
          chapterName: task.chapterName, topicType: task.topicType,
          durationMins: task.presetDurationMins);
      });
    }

    Widget modeCard(TimerMode mode, String asset, String title, String detail) {
      final selected = timer.mode == mode;
      return Expanded(child: Semantics(
        button: true, selected: selected, label: '$title. $detail',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => notifier.changeMode(mode),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 130),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: selected ? accent.withValues(alpha: .13) : surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selected ? accent : line, width: selected ? 1.5 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 37, height: 37, decoration: BoxDecoration(
                  color: selected ? accent : AppTheme.parchmentSurface,
                  borderRadius: BorderRadius.circular(12)),
                  child: Padding(padding: const EdgeInsets.all(7), child: Image.asset(asset, color: mode == TimerMode.pomodoro ? null : (selected ? Colors.white : muted)))),
                const Spacer(),
                Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected ? accent : line, size: 20),
              ]),
              const SizedBox(height: 12),
              Text(title, style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(detail, style: TextStyle(color: muted, fontSize: 11, height: 1.3)),
            ]),
          ),
        ),
      ));
    }

    Widget settingRow({required String asset, required String title,
      required String detail, required int value, required String unit,
      required VoidCallback decrease, required VoidCallback increase,
      required VoidCallback edit}) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(
          color: accent.withValues(alpha: .09), borderRadius: BorderRadius.circular(11)),
          child: Padding(padding: const EdgeInsets.all(9), child: Image.asset(asset, color: accent))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 13)),
          Text(detail, style: TextStyle(color: muted, fontSize: 10.5)),
        ])),
        IconButton(visualDensity: VisualDensity.compact, tooltip: 'Decrease $title',
          onPressed: decrease, icon: Icon(Icons.remove_circle_outline_rounded, color: muted, size: 22)),
        InkWell(onTap: edit, borderRadius: BorderRadius.circular(10), child: Container(
          constraints: const BoxConstraints(minWidth: 46),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(color: accent.withValues(alpha: .10), borderRadius: BorderRadius.circular(10)),
          child: Text('$value $unit', textAlign: TextAlign.center,
            style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 12)))),
        IconButton(visualDensity: VisualDensity.compact, tooltip: 'Increase $title',
          onPressed: increase, icon: Icon(Icons.add_circle_rounded, color: accent, size: 22)),
      ]));
    }

    Widget section(String title, String subtitle) => Padding(
      padding: const EdgeInsets.only(bottom: 10), child: Row(children: [
        Expanded(child: Text(title, style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w800))),
        Text(subtitle, style: TextStyle(color: muted, fontSize: 11)),
      ]));

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .90),
      decoration: BoxDecoration(color: AppTheme.paperBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
      child: SafeArea(top: false, child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 38, height: 4, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('YOUR FOCUS PLAN', style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1.3)),
              const SizedBox(height: 4),
              Text('Set up your session', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -.5)),
              const SizedBox(height: 3),
              Text('A little structure, more room to focus.', style: TextStyle(color: muted, fontSize: 12)),
            ])),
            IconButton.filledTonal(tooltip: 'Close', onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded, size: 19)),
          ]),
          const SizedBox(height: 18),
          Flexible(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            section('Study target', hasStudyTarget ? 'Ready' : 'Choose one'),
            Material(color: surface, borderRadius: BorderRadius.circular(20), child: InkWell(
              onTap: chooseTarget, borderRadius: BorderRadius.circular(20),
              child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                child: Row(children: [
                  Container(width: 44, height: 44, decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(15)),
                    child: Icon(hasStudyTarget ? Icons.auto_stories_rounded : Icons.add_rounded, color: accent)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(hasStudyTarget ? timer.subjectName : 'Choose what to study',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 14)),
                    const SizedBox(height: 3),
                    Text(hasStudyTarget ? timer.topicTitle : 'Pick a task or topic',
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: muted, fontSize: 11.5)),
                  ])),
                  Icon(Icons.arrow_forward_rounded, color: accent, size: 19),
                ])),
            )),
            const SizedBox(height: 22),
            section('How will you focus?', 'Select a timer'),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              modeCard(TimerMode.pomodoro, 'assets/icons/focus_setup/pomodoro.png', 'Pomodoro', 'Focus in timed cycles'),
              const SizedBox(width: 10),
              modeCard(TimerMode.countUp, 'assets/icons/focus_setup/timer.png', 'Count up', 'Go at your own pace'),
            ]),
            if (timer.mode == TimerMode.pomodoro) ...[
              const SizedBox(height: 22),
              section('Your rhythm', 'Tap a value to edit'),
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                child: Column(children: [
                  settingRow(asset: 'assets/icons/focus_setup/timer.png', title: 'Focus', detail: 'Time per session', value: timer.pomodoroMinutes, unit: 'min',
                    decrease: () => notifier.adjustPomodoroMinutes(-1), increase: () => notifier.adjustPomodoroMinutes(1),
                    edit: () => onShowCustomDialog(context: context, title: 'Focus duration', currentMins: timer.pomodoroMinutes, minMins: 1, maxMins: 180, onSave: notifier.setPomodoroMinutes)),
                  Divider(height: 1, color: line),
                  settingRow(asset: 'assets/icons/focus_setup/break.png', title: 'Short break', detail: 'Between sessions', value: timer.pomodoroBreakMins, unit: 'min',
                    decrease: () => notifier.adjustPomodoroBreakMinutes(-1), increase: () => notifier.adjustPomodoroBreakMinutes(1),
                    edit: () => onShowCustomDialog(context: context, title: 'Short break', currentMins: timer.pomodoroBreakMins, minMins: 1, maxMins: 30, onSave: notifier.setPomodoroBreakMinutes)),
                  Divider(height: 1, color: line),
                  settingRow(asset: 'assets/icons/focus_setup/break.png', title: 'Long break', detail: 'After a full set', value: timer.pomodoroLongBreakMins, unit: 'min',
                    decrease: () => notifier.adjustPomodoroLongBreakMinutes(-1), increase: () => notifier.adjustPomodoroLongBreakMinutes(1),
                    edit: () => onShowCustomDialog(context: context, title: 'Long break', currentMins: timer.pomodoroLongBreakMins, minMins: 1, maxMins: 60, onSave: notifier.setPomodoroLongBreakMinutes)),
                  Divider(height: 1, color: line),
                  settingRow(asset: 'assets/icons/focus_setup/break.png', title: 'Sessions', detail: 'Focus cycles in your set', value: timer.pomodoroTotalCycles, unit: '',
                    decrease: () => notifier.adjustPomodoroTotalCycles(-1), increase: () => notifier.adjustPomodoroTotalCycles(1),
                    edit: () => onShowCustomDialog(context: context, title: 'Sessions', currentMins: timer.pomodoroTotalCycles, minMins: 1, maxMins: 12, onSave: notifier.setPomodoroTotalCycles)),
                ])),
            ],
            const SizedBox(height: 14),
          ]))),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w800)))),
        ]),
      )),
    );
  }
}

class _GlassBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool pulsing;
  final bool isLight;

  const _GlassBtn({
    required this.icon,
    required this.color,
    this.onTap,
    this.pulsing = false,
    this.isLight = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget iconW = Icon(icon, color: color, size: 20);
    if (pulsing) {
      iconW = SoundHumIcon(isActive: true, color: color, size: 20);
    }
    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.90,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isLight ? Colors.white : Colors.white.withValues(alpha: 0.08),
          shape: BoxShape.circle,
          border: Border.all(
            color: isLight ? const Color(0xFFE2E8F0) : Colors.white.withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isLight ? const Color(0x0A0F172A) : Colors.black.withValues(alpha: 0.18),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Center(child: iconW),
      ),
    );
  }
}

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bg;
  final Color borderColor;
  final VoidCallback? onTap;
  final bool isLight;

  const _ControlBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.bg,
    required this.borderColor,
    this.onTap,
    this.isLight = true,
  });

  @override
  Widget build(BuildContext context) => ApplePressable(
    onTap: onTap,
    pressedScale: 0.92,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      width: 72,
      height: 48,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: isLight ? const Color(0x0A0F172A) : Colors.black.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 1),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    ),
  );
}





class _SessionDoneDialog extends StatelessWidget {
  final String subjectName;
  final String topicTitle;
  final int focusSecs;
  final int breakSecs;
  final String modeName;
  final TimerThemeData theme;
  final bool isLight;
  final VoidCallback onDone;
  final VoidCallback onViewAnalytics;
  final VoidCallback onStartAnother;

  const _SessionDoneDialog({
    required this.subjectName,
    required this.topicTitle,
    required this.focusSecs,
    required this.breakSecs,
    required this.modeName,
    required this.theme,
    required this.isLight,
    required this.onDone,
    required this.onViewAnalytics,
    required this.onStartAnother,
  });

  String _fmt(int s) {
    final m = s ~/ 60;
    final sec = s % 60;
    return '${m}m ${sec}s';
  }

  @override
  Widget build(BuildContext context) {
    final accent = theme.accentColor;
    final textPrimary = isLight ? const Color(0xFF0F172A) : Colors.white;
    final textSecondary = isLight ? const Color(0xFF64748B) : Colors.white.withValues(alpha: 0.70);
    final border = isLight ? const Color(0xFFE2E8F0) : Colors.white.withValues(alpha: 0.14);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: isLight
                  ? Colors.white.withValues(alpha: 0.82)
                  : const Color(0xFF14141E).withValues(alpha: 0.48),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isLight ? const Color(0x22000000) : Colors.white.withValues(alpha: 0.18),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Clean session completion badge
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.check_rounded,
                    color: accent,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Session Complete!',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: textPrimary,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withValues(alpha: 0.22), width: 1.0),
                  ),
                  child: Text(
                    subjectName.isNotEmpty ? subjectName.toUpperCase() : 'FOCUS SESSION',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: isLight ? accent : Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  topicTitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 18),

                // Translucent Stat tiles
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isLight ? const Color(0xFFF8FAFC) : Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'FOCUS TIME',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                color: textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _fmt(focusSecs),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                                color: isLight ? accent : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isLight ? const Color(0xFFF8FAFC) : Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'BREAK TIME',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                color: textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _fmt(breakSecs),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'monospace',
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Refined semi-translucent "Done" Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: onDone,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isLight ? accent : accent.withValues(alpha: 0.75),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isLight ? Colors.transparent : Colors.white.withValues(alpha: 0.20),
                          width: 1.0,
                        ),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_rounded, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Done',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 0.4),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Secondary Actions
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onViewAnalytics,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          backgroundColor: isLight ? Colors.white : Colors.white.withValues(alpha: 0.06),
                          side: BorderSide(
                            color: border,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Analytics', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onStartAnother,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          backgroundColor: isLight ? Colors.white : Colors.white.withValues(alpha: 0.06),
                          side: BorderSide(
                            color: border,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Again', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomMinutesDialog extends StatefulWidget {
  final String title;
  final int currentMins;
  final int minMins;
  final int maxMins;
  final ValueChanged<int> onSave;

  const _CustomMinutesDialog({
    required this.title,
    required this.currentMins,
    required this.minMins,
    required this.maxMins,
    required this.onSave,
  });

  @override
  State<_CustomMinutesDialog> createState() => _CustomMinutesDialogState();
}

class _CustomMinutesDialogState extends State<_CustomMinutesDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentMins.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _validateAndSubmit() {
    final val = int.tryParse(_controller.text.trim());
    if (val == null) {
      HapticFeedback.lightImpact();
      setState(() => _errorText = 'Enter a valid number');
      return;
    }
    if (val < widget.minMins || val > widget.maxMins) {
      HapticFeedback.lightImpact();
      setState(() => _errorText = 'Must be between ${widget.minMins} and ${widget.maxMins} mins');
      return;
    }
    widget.onSave(val);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppTheme.borderLight),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AppTheme.inkForeground,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter exact duration in minutes:',
            style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkForeground,
            ),
            decoration: InputDecoration(
              suffixText: 'mins',
              suffixStyle: TextStyle(
                fontSize: 14,
                color: AppTheme.mutedText,
                fontWeight: FontWeight.w600,
              ),
              errorText: _errorText,
              filled: true,
              fillColor: AppTheme.parchmentSurface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.borderLight),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.borderLight),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.primaryBlue, width: 1.8),
              ),
            ),
            onSubmitted: (_) => _validateAndSubmit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: TextStyle(color: AppTheme.mutedText, fontWeight: FontWeight.w600),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _validateAndSubmit,
          child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

class _BoundTaskHeaderCard extends ConsumerWidget {
  final bool isLight;
  final TimerThemeData theme;

  const _BoundTaskHeaderCard({
    required this.isLight,
    required this.theme,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(focusTimerProvider);
    final deskState = ref.watch(dailyTasksProvider);
    final taskId = timer.boundTaskId ?? '';
    final isDone = deskState.completedIds.contains(taskId);

    final task = deskState.tasks.firstWhere(
      (t) => t.id == taskId,
      orElse: () => DailyDeskTask(
        id: taskId,
        title: timer.topicTitle,
        subject: MedicalSubject.fromString(timer.subjectName),
      ),
    );

    final displaySubject = (timer.subjectName.isNotEmpty
            ? timer.subjectName
            : task.subject.label)
        .toUpperCase();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 1. Subject Header (Exact same typography as standard timer)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            displaySubject,
            textAlign: TextAlign.center,
            style: AppTheme.headingStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: isLight ? theme.accentColor : Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 4),

        // 2. Bound Task Topic & Controls (Exact same body text styling)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Inline check toggle
              ApplePressable(
                onTap: () {
                  HapticFeedback.heavyImpact();
                  ref.read(focusTimerProvider.notifier).toggleBoundTaskCompleted();
                },
                pressedScale: 0.9,
                child: Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: isDone ? AppTheme.accentPrimary : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isDone
                          ? AppTheme.accentPrimary
                          : (isLight ? AppTheme.sketchBorderColor : Colors.white54),
                      width: 1.6,
                    ),
                  ),
                  child: Center(
                    child: AnimatedCheckStroke(
                      checked: isDone,
                      size: 13,
                      color: AppTheme.onAccent,
                      strokeWidth: 2.0,
                    ),
                  ),
                ),
              ),

              // Title with optional strikethrough
              Flexible(
                child: AnimatedStrikeText(
                  text: task.title,
                  isStruck: isDone,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isLight
                        ? const Color(0xFF64748B)
                        : Colors.white.withValues(alpha: 0.85),
                  ),
                  strikeColor: isLight ? AppTheme.mutedText : Colors.white60,
                  strikeThickness: 2.0,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),

              // Unbind / detach button
              const SizedBox(width: 8),
              ApplePressable(
                onTap: () {
                  HapticFeedback.lightImpact();
                  ref.read(focusTimerProvider.notifier).unbindTask();
                },
                pressedScale: 0.85,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isLight ? Colors.black.withValues(alpha: 0.05) : Colors.white10,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: isLight ? AppTheme.mutedText : Colors.white70,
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


