import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/personalization_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import 'goal_target_dial.dart';

/// Ultra-clean, tagless Daily Study Goal popup.
/// Only displays "Set in your daily study target!", the full-circle draggable
/// radial dial, and a single primary save button.
class StudyGoalSheet extends ConsumerStatefulWidget {
  const StudyGoalSheet({super.key});

  static Future<int?> show(BuildContext context) {
    return showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const StudyGoalSheet(),
    );
  }

  @override
  ConsumerState<StudyGoalSheet> createState() => _StudyGoalSheetState();
}

class _StudyGoalSheetState extends ConsumerState<StudyGoalSheet> {
  int? _targetMinutes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _targetMinutes =
        ref.read(personalizationProvider).valueOrNull?.dailyFocusTargetMins;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    try {
      await ref
          .read(personalizationProvider.notifier)
          .setDailyFocusTargetMins(_targetMinutes);
      if (mounted) Navigator.pop(context, _targetMinutes);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final accent = AppTheme.accentPrimary;
    final opaqueBase = theme.scaffoldBackground.withValues(alpha: 1.0);
    final radialTint = Color.lerp(
      opaqueBase,
      accent,
      theme.isDark ? 0.18 : 0.10,
    )!;

    return Material(
      color: opaqueBase,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.85),
            radius: 1.25,
            colors: [radialTint, opaqueBase],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border(
            top: BorderSide(color: accent.withValues(alpha: 0.25), width: 1.0),
          ),
        ),
        child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.borderSubtle,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Set in your daily study target!',
                textAlign: TextAlign.center,
                style: AppTheme.headingStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: theme.inkForeground,
                ),
              ),
              const SizedBox(height: 22),
              GoalTargetDial(
                targetMinutes: _targetMinutes,
                accent: accent,
                onChanged: (mins) => setState(() => _targetMinutes = mins),
              ),
              const SizedBox(height: 24),
              ApplePressable(
                onTap: _saving ? null : _save,
                pressedScale: 0.97,
                child: Container(
                  width: double.infinity,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accent,
                        Color.lerp(accent, const Color(0xFF0F172A), 0.16)!,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.30),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Save',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
