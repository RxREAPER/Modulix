import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../curriculum/subject_sketch_icon.dart';

/// Clean editorial navigation card linking directly to the Subjects page.
/// Replaces the previous MBBS snapshot box.
class HomeSyllabusPulseModule extends ConsumerWidget {
  const HomeSyllabusPulseModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.modulixTheme;
    final appState = ref.watch(appStateProvider).valueOrNull;
    final subjectCount =
        ref.watch(activeSyllabusProvider).valueOrNull?.length ?? 19;
    final accent = AppTheme.accentPrimary;

    final editionSubtitle = (appState?.isSelfStudyEdition ?? false)
        ? 'Self-Study · $subjectCount subjects'
        : appState?.activeEdition == 'marrow_6_5'
            ? 'Edition 6.5 · $subjectCount subjects'
            : 'Edition 8 · $subjectCount subjects';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ApplePressable(
        onTap: () => context.go('/curriculum'),
        pressedScale: 0.985,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: theme.cardBackground,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: theme.borderSubtle),
          ),
          child: Row(
            children: [
              // Layered medical-atlas icon trio
              SizedBox(
                width: 62,
                height: 44,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Positioned(
                      left: 26,
                      child: _SubjectMedallion(
                        subjectId: 'medicine',
                        accent: const Color(0xFF0EA5E9),
                        theme: theme,
                      ),
                    ),
                    Positioned(
                      left: 13,
                      child: _SubjectMedallion(
                        subjectId: 'pathology',
                        accent: const Color(0xFFEF4444),
                        theme: theme,
                      ),
                    ),
                    const Positioned(
                      left: 0,
                      child: _SubjectMedallionBase(
                        subjectId: 'anatomy',
                        accent: Color(0xFF3B82F6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Subjects',
                      style: AppTheme.headingStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: theme.inkForeground,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      editionSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.10),
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectMedallion extends StatelessWidget {
  final String subjectId;
  final Color accent;
  final ModulixThemeExtension theme;

  const _SubjectMedallion({
    required this.subjectId,
    required this.accent,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.cardBackground,
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
          width: 1.4,
        ),
      ),
      alignment: Alignment.center,
      child: SubjectSketchIcon(subjectId: subjectId, size: 17, color: accent),
    );
  }
}

class _SubjectMedallionBase extends StatelessWidget {
  final String subjectId;
  final Color accent;

  const _SubjectMedallionBase({
    required this.subjectId,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.isDark ? const Color(0xFF1E3A5F) : const Color(0xFFEFF6FF),
        border: Border.all(
          color: theme.cardBackground,
          width: 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: SubjectSketchIcon(subjectId: subjectId, size: 18, color: accent),
    );
  }
}
