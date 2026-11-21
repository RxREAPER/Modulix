import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sync_provider.dart';
import '../../services/auth_service.dart';
import '../../services/sync_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/profile/profile_customization.dart';

/// Minimalist, modern Account Settings sub-page.
/// Shows account email, sync status, tactile Sync Now, and clean Sign Out.
class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  ConsumerState<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends ConsumerState<AccountSettingsScreen> {
  bool _isManualSyncing = false;
  bool _isClaimingDevice = false;

  Future<void> _handleClaimDevice() async {
    if (_isClaimingDevice) return;
    setState(() => _isClaimingDevice = true);
    HapticFeedback.mediumImpact();

    try {
      final success = await SyncService.instance.claimActiveDevice(ref);
      if (mounted) {
        if (success) {
          ModulixToast.showSuccess(
            context,
            message: 'This device is now active for cloud sync',
          );
        } else {
          ModulixToast.showError(
            context,
            message: 'Failed to claim active device',
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ModulixToast.showError(
          context,
          message: 'Failed to claim active device',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isClaimingDevice = false);
      }
    }
  }

  Future<void> _handleSyncNow() async {
    if (_isManualSyncing) return;
    if (!SyncService.instance.isCurrentDeviceActive) {
      ModulixToast.showInfo(
        context,
        message: 'Device in standby. Tap "Make This Device Active" below to sync.',
      );
      return;
    }
    setState(() => _isManualSyncing = true);
    HapticFeedback.lightImpact();

    try {
      await SyncService.instance.syncFull(ref, forceFull: true);
      if (mounted) {
        ModulixToast.showSuccess(
          context,
          message: 'Cloud sync completed',
        );
      }
    } catch (_) {
      if (mounted) {
        ModulixToast.showError(
          context,
          message: 'Failed to sync with cloud',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isManualSyncing = false);
      }
    }
  }

  void _confirmSignOut(BuildContext context) {
    HapticFeedback.selectionClick();
    final activeTheme = context.modulixTheme;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: activeTheme.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: activeTheme.borderSubtle, width: 1.2),
        ),
        title: Text(
          'Sign Out',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: activeTheme.inkForeground,
          ),
        ),
        content: Text(
          'Are you sure you want to sign out? Your study progress on this device will remain safely stored locally.',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: activeTheme.mutedText,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: activeTheme.mutedText,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthService.instance.signOut();
              if (context.mounted) {
                ModulixToast.showSuccess(
                  context,
                  message: 'Signed out successfully',
                );
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/settings');
                }
              }
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    HapticFeedback.heavyImpact();
    final activeTheme = context.modulixTheme;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: activeTheme.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFEF4444), width: 1.4),
        ),
        title: const Text(
          'Delete Account & Wipe Device Data?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Color(0xFFEF4444),
          ),
        ),
        content: Text(
          'This will permanently delete your cloud account and all remote records. In compliance with data privacy regulations, all local study databases, time logs, and progress on this device will also be completely wiped.',
          style: TextStyle(
            fontSize: 13,
            color: activeTheme.mutedText,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: activeTheme.mutedText,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              ModulixToast.showInfo(
                context,
                message: 'Deleting cloud account...',
              );
              final success =
                  await AuthService.instance.purgeRemoteDataAndAccount();
              if (context.mounted) {
                if (success) {
                  ModulixToast.showSuccess(
                    context,
                    message: 'Cloud account deleted successfully',
                  );
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/settings');
                  }
                } else {
                  ModulixToast.showError(
                    context,
                    message:
                        'Failed to delete cloud account. Check your network connection.',
                  );
                }
              }
            },
            child: const Text(
              'Delete Account',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatRelativeTime(DateTime? timestamp) {
    if (timestamp == null) return 'Never';
    final now = DateTime.now();
    final diff = now.difference(timestamp);

    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final activeTheme = context.modulixTheme;
    final isAuthenticated = ref.watch(isAuthenticatedProvider);
    final user = ref.watch(currentUserProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final lastSyncedAt = ref.watch(lastSyncedAtProvider);
    final appState = ref.watch(appStateProvider).valueOrNull;
    final isDeviceActive = ref.watch(isCurrentDeviceActiveProvider);
    final activeDeviceName = ref.watch(activeDeviceNameProvider);

    final isSyncing = _isManualSyncing || syncStatus == SyncStatus.syncing;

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
          'Account',
          style: AppTheme.headingStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: activeTheme.inkForeground,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 80),
        children: [
          // ── Cloud Sync Beta Informational Reassurance Banner ─────────────
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'BETA PREVIEW',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cloud Sync (In Active Development)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: activeTheme.inkForeground,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Modulix is built offline-first. All your study desk tasks, timers, and syllabus progress live safely in local SQLite on this phone. Multi-device sync is in active Beta development.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: activeTheme.mutedText,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 14, color: activeTheme.mutedText),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Local JSON Backups available in Settings > Data & Privacy',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: activeTheme.mutedText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (isAuthenticated && user != null) ...[
            // Authenticated Account Details Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: activeTheme.cardBackground,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: activeTheme.borderSubtle,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.accentPrimary.withValues(alpha: 0.3),
                            width: 1.5,
                          ),
                        ),
                        child: ProfileAvatar(
                          size: 52,
                          colorId: appState?.avatarColorId ?? 'indigo',
                          iconId: appState?.avatarIconId ?? 'letter',
                          doctorName: appState?.doctorName ?? 'Doctor',
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.email ?? 'Connected Account',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: activeTheme.inkForeground,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              appState?.publicDisplayName ?? 'Doctor',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: activeTheme.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Divider(
                    height: 1,
                    thickness: 0.8,
                    color: activeTheme.borderSubtle,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Last Synced',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: activeTheme.mutedText,
                        ),
                      ),
                      Text(
                        _formatRelativeTime(lastSyncedAt),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: activeTheme.inkForeground,
                        ),
                      ),
                    ],
                  ),
                  if (isDeviceActive) ...[
                    const SizedBox(height: 14),
                    Divider(
                      height: 1,
                      thickness: 0.8,
                      color: activeTheme.borderSubtle,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Sync Device',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: activeTheme.mutedText,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: const Text(
                            'Active (This Phone)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!isDeviceActive) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.devices_other_rounded,
                          color: Color(0xFFF59E0B),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Synced to Another Device',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: activeTheme.inkForeground,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Account active on ${activeDeviceName ?? "another device"}. To prevent progress overwrites, cloud pushing is paused on this device.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: activeTheme.mutedText,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ApplePressable(
                      onTap: _isClaimingDevice ? null : _handleClaimDevice,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: _isClaimingDevice
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Text(
                                  'Make This Device Active',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),

            // Primary Sync Now Action Button
            ApplePressable(
              onTap: isSyncing ? null : _handleSyncNow,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: isDeviceActive ? AppTheme.accentPrimary : activeTheme.borderSubtle,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isDeviceActive
                      ? [
                          BoxShadow(
                            color: AppTheme.accentPrimary.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isSyncing) ...[
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.0,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Syncing Cloud Parity...',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ] else ...[
                      Icon(
                        isDeviceActive ? Icons.sync_rounded : Icons.pause_circle_outline_rounded,
                        color: isDeviceActive ? Colors.white : activeTheme.mutedText,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isDeviceActive ? 'Sync Now (Beta Preview)' : 'Sync Standby (Paused)',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: isDeviceActive ? Colors.white : activeTheme.mutedText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Clean Sign Out Button
            ApplePressable(
              onTap: () => _confirmSignOut(context),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                ),
                child: const Center(
                  child: Text(
                    'Sign Out',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ApplePressable(
              onTap: () => _confirmDeleteAccount(context),
              pressedScale: 0.98,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    'Delete Cloud Account & Data',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: activeTheme.mutedText,
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            // Guest Mode Card
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: activeTheme.cardBackground,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: activeTheme.borderSubtle,
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.accentPrimary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.cloud_off_rounded,
                          color: AppTheme.accentPrimary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local Storage Mode',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: activeTheme.inkForeground,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Guest Account',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: activeTheme.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Your study data and timers are saved safely on this device. Sign in to sync across devices and enter the community leaderboard.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: activeTheme.mutedText,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ApplePressable(
                    onTap: () => context.push('/settings/auth'),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: AppTheme.accentPrimary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: Text(
                          'Sign In / Register',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
}
