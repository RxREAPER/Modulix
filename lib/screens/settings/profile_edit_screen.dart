import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/app_state.dart';
import '../../providers/app_state_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/profile/profile_customization.dart';

/// Full-page Profile Edit Sub-page.
/// Allows doctor name editing and avatar/palette customization with a top-bar Save action.
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  late final TextEditingController _nameController;
  late String _selectedColorId;
  late String _selectedIconId;
  MbbsYear? _selectedYear;
  TargetExam? _selectedExam;
  String? _selectedExamDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final appState = ref.read(appStateProvider).valueOrNull ?? AppState.empty;
    _nameController = TextEditingController(text: appState.doctorName);
    _selectedColorId = appState.avatarColorId;
    _selectedIconId = appState.avatarIconId;
    _selectedYear = appState.mbbsYear;
    _selectedExam = appState.targetExam;
    _selectedExamDate = appState.targetExamDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickExamDate() async {
    final now = DateTime.now();
    final initial = (_selectedExamDate != null
            ? DateTime.tryParse(_selectedExamDate!)
            : null) ??
        DateTime(now.year + 1, now.month, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (picked == null || !mounted) return;
    final y = picked.year.toString().padLeft(4, '0');
    final m = picked.month.toString().padLeft(2, '0');
    final d = picked.day.toString().padLeft(2, '0');
    setState(() => _selectedExamDate = '$y-$m-$d');
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    try {
      final inputName = _nameController.text.trim();
      await ref.read(appStateProvider.notifier).saveProfile(
            doctorName: inputName,
            avatarColorId: _selectedColorId,
            avatarIconId: _selectedIconId,
            updateAcademicProfile: true,
            mbbsYear: _selectedYear,
            targetExam: _selectedExam,
            targetExamDate: _selectedExamDate,
          );

      if (mounted) {
        ModulixToast.showSuccess(
          context,
          message: 'Profile saved successfully',
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/settings');
        }
      }
    } catch (_) {
      if (mounted) {
        ModulixToast.showError(
          context,
          message: 'Failed to save profile changes',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTheme = context.modulixTheme;

    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        try {
          context.go('/settings');
        } catch (_) {}
      },
      child: Scaffold(
        backgroundColor: activeTheme.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: activeTheme.scaffoldBackground,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: activeTheme.inkForeground),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/settings');
            }
          },
        ),
        title: Text(
          'Profile',
          style: AppTheme.headingStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: activeTheme.inkForeground,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: ApplePressable(
                onTap: _isSaving ? null : _handleSave,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.accentPrimary,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentPrimary.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Save',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 80),
        children: [
          // Centered Live Avatar Preview
          Center(
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: activeTheme.borderSubtle,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ProfileAvatar(
                size: 96,
                colorId: _selectedColorId,
                iconId: _selectedIconId,
                doctorName: _nameController.text.trim().isNotEmpty
                    ? _nameController.text.trim()
                    : 'Doctor',
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Doctor Name Input Field
          Text(
            'DOCTOR NAME',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: activeTheme.mutedText,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: activeTheme.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: activeTheme.borderSubtle,
                width: 1.2,
              ),
            ),
            child: TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: activeTheme.inkForeground,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'e.g. Safi or Dr. House',
                hintStyle: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: activeTheme.mutedText.withValues(alpha: 0.6),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 24),

          // MBBS Year Selector (also shown beside name on Leaderboard)
          Row(
            children: [
              Text(
                'MBBS YEAR',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: activeTheme.mutedText,
                ),
              ),
              const Spacer(),
              if (_selectedYear != null)
                GestureDetector(
                  onTap: () => setState(() => _selectedYear = null),
                  child: Text(
                    'Clear',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Shown as a tag beside your name on the leaderboard.',
            style: TextStyle(
              fontSize: 12,
              color: activeTheme.mutedText,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final year in MbbsYear.values)
                ChoiceChip(
                  label: Text(year.label),
                  selected: _selectedYear == year,
                  onSelected: (selected) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedYear = selected ? year : null);
                  },
                  selectedColor: AppTheme.accentPrimary.withValues(alpha: 0.16),
                  backgroundColor: activeTheme.cardBackground,
                  side: BorderSide(
                    color: _selectedYear == year
                        ? AppTheme.accentPrimary
                        : activeTheme.borderSubtle,
                    width: _selectedYear == year ? 1.4 : 1.0,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: _selectedYear == year
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: _selectedYear == year
                        ? AppTheme.accentPrimary
                        : activeTheme.inkForeground,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Target Exam Selector (MBBS exams only)
          Row(
            children: [
              Text(
                'TARGET EXAM',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: activeTheme.mutedText,
                ),
              ),
              const Spacer(),
              if (_selectedExam != null)
                GestureDetector(
                  onTap: () => setState(() => _selectedExam = null),
                  child: Text(
                    'Clear',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final exam in TargetExam.values)
                ChoiceChip(
                  label: Text(exam.label),
                  selected: _selectedExam == exam,
                  onSelected: (selected) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedExam = selected ? exam : null);
                  },
                  selectedColor: AppTheme.accentPrimary.withValues(alpha: 0.16),
                  backgroundColor: activeTheme.cardBackground,
                  side: BorderSide(
                    color: _selectedExam == exam
                        ? AppTheme.accentPrimary
                        : activeTheme.borderSubtle,
                    width: _selectedExam == exam ? 1.4 : 1.0,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: _selectedExam == exam
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: _selectedExam == exam
                        ? AppTheme.accentPrimary
                        : activeTheme.inkForeground,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Optional Target Exam Date
          ApplePressable(
            onTap: _pickExamDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: activeTheme.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: activeTheme.borderSubtle,
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.event_outlined,
                    size: 19,
                    color: AppTheme.accentPrimary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Exam Date (Optional)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: activeTheme.inkForeground,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedExamDate ?? 'Not set',
                          style: TextStyle(
                            fontSize: 12,
                            color: activeTheme.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_selectedExamDate != null)
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: activeTheme.mutedText,
                      ),
                      onPressed: () => setState(() => _selectedExamDate = null),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: activeTheme.mutedText,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Avatar Character Grid
          Text(
            'AVATAR CHARACTER',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: activeTheme.mutedText,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.9,
            ),
            itemCount: kProfileAvatars.length,
            itemBuilder: (context, index) {
              final item = kProfileAvatars[index];
              final isSelected = item.id == _selectedIconId;
              final selectedHighlight = AppTheme.accentPrimary;

              return ApplePressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedIconId = item.id);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? selectedHighlight.withValues(alpha: 0.08)
                        : activeTheme.cardBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? selectedHighlight : activeTheme.borderSubtle,
                      width: isSelected ? 2.0 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ProfileAvatar(
                        size: 48,
                        colorId: _selectedColorId,
                        iconId: item.id,
                        doctorName: _nameController.text.trim().isNotEmpty
                            ? _nameController.text.trim()
                            : 'Doctor',
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? selectedHighlight : activeTheme.inkForeground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
}
