import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../theme/app_theme.dart';

/// WhatsApp-style top-right overflow popup menu.
/// Houses account, study preferences, and settings controls without consuming
/// a primary bottom navigation tab.
class AppOverflowMenu extends StatelessWidget {
  final Widget? child;
  final double iconSize;

  const AppOverflowMenu({
    super.key,
    this.child,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;

    return Theme(
      data: Theme.of(context).copyWith(
        popupMenuTheme: PopupMenuThemeData(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          elevation: 12,
        ),
      ),
      child: PopupMenuButton<String>(
        tooltip: 'More options',
        offset: const Offset(0, 48),
        onSelected: (value) {
          HapticFeedback.selectionClick();
          switch (value) {
            case 'auth':
              context.push('/settings/auth');
              break;
            case 'study_pref':
              context.push('/settings/notifications');
              break;
            case 'privacy':
              context.push('/settings/data-privacy');
              break;
            case 'settings':
              context.push('/settings');
              break;
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: 'auth',
            height: 44,
            child: Row(
              children: [
                Icon(
                  Icons.person_outline_rounded,
                  size: 19,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                const SizedBox(width: 12),
                Text(
                  'account and login',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'study_pref',
            height: 44,
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 19,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                const SizedBox(width: 12),
                Text(
                  'study preferences',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'privacy',
            height: 44,
            child: Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 19,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                const SizedBox(width: 12),
                Text(
                  'Data & Privacy',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(
            height: 1,
          ),
          PopupMenuItem<String>(
            value: 'settings',
            height: 44,
            child: Row(
              children: [
                Icon(
                  Icons.settings_outlined,
                  size: 19,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                const SizedBox(width: 12),
                Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
        child: child ??
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Icon(
                Icons.more_vert_rounded,
                size: iconSize,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
      ),
    );
  }
}
