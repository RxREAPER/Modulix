import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'animations/apple_pressable.dart';

/// Elevated Modulix Feature Hint Box.
///
/// Features two fluid states:
/// 1. **Expanded Box**: An elegant, frosted stationery box with accent badge,
///    concise guidance, and a collapse toggle button [X].
/// 2. **Collapsed Capsule**: Tapping [X] smoothly morphs the card into a
///    minimalist floating chip `[ Hint Tip v ]` that re-expands on tap.
class InSituHintPill extends StatefulWidget {
  final String prefKey;
  final String message;
  final IconData icon;
  final String? title;
  final EdgeInsetsGeometry? margin;
  final Color? textColor;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool tapToDismiss;

  const InSituHintPill({
    super.key,
    required this.prefKey,
    required this.message,
    required this.icon,
    this.title,
    this.margin,
    this.textColor,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.tapToDismiss = true,
  });

  @override
  State<InSituHintPill> createState() => _InSituHintPillState();
}

class _InSituHintPillState extends State<InSituHintPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  bool _isSeen = true; // Default to true while loading prefs
  bool _isCollapsed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 240),
    );

    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ));

    _checkPreference();
  }

  Future<void> _checkPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('${widget.prefKey}_dismissed') ??
        prefs.getBool(widget.prefKey) ??
        false;
    final collapsed = prefs.getBool('${widget.prefKey}_collapsed') ?? false;
    if (!mounted) return;

    if (seen) {
      setState(() => _isSeen = true);
    } else {
      setState(() {
        _isSeen = false;
        _isCollapsed = collapsed;
      });
      _controller.forward();
    }
  }

  Future<void> _toggleCollapse() async {
    HapticFeedback.lightImpact();
    final nextState = !_isCollapsed;
    setState(() => _isCollapsed = nextState);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${widget.prefKey}_collapsed', nextState);
  }

  Future<void> _permanentlyDismiss() async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${widget.prefKey}_dismissed', true);
    await prefs.setBool(widget.prefKey, true);

    if (!mounted) return;
    await _controller.reverse();
    if (mounted) {
      setState(() => _isSeen = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isSeen) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark || AppTheme.current.isDark;
    final accent = widget.textColor ?? (isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary);
    final bg = widget.backgroundColor ??
        (isDark ? const Color(0xFF1E293B).withValues(alpha: 0.90) : AppTheme.cardWhite);
    final border = widget.borderColor ??
        (isDark ? Colors.white.withValues(alpha: 0.12) : AppTheme.sketchBorderColor);

    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) => FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: child,
        ),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        child: _isCollapsed
            ? _buildCollapsedCapsule(accent, bg, border, isDark)
            : _buildExpandedBox(accent, bg, border, isDark),
      ),
    );
  }

  /// Minimized floating chip: [ Quick Tip ▾ ]
  Widget _buildCollapsedCapsule(Color accent, Color bg, Color border, bool isDark) {
    return Padding(
      padding: widget.margin ?? const EdgeInsets.symmetric(vertical: 4),
      child: Center(
        child: ApplePressable(
          pressedScale: 0.94,
          onTap: _toggleCollapse,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border, width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 13, color: accent),
                const SizedBox(width: 5),
                Text(
                  widget.title ?? 'Feature Tip',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 13,
                  color: isDark ? Colors.white70 : AppTheme.mutedText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Expanded Modulix stationery box
  Widget _buildExpandedBox(Color accent, Color bg, Color border, bool isDark) {
    return Container(
      margin: widget.margin ?? const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Accent Icon Badge
          Container(
            padding: const EdgeInsets.all(7.5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: accent.withValues(alpha: 0.35),
                width: 1.0,
              ),
            ),
            child: Icon(widget.icon, size: 16, color: accent),
          ),
          const SizedBox(width: 12),

          // Message & Title Content
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (widget.onTap != null) {
                  widget.onTap!();
                } else if (widget.tapToDismiss) {
                  _permanentlyDismiss();
                } else {
                  _toggleCollapse();
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.title != null) ...[
                    Text(
                      widget.title!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                  Text(
                    widget.message,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      height: 1.38,
                      color: isDark ? const Color(0xFFE2E8F0) : AppTheme.inkForeground,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Action Buttons: Collapse [—] and Close [X]
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Collapse toggle button
              ApplePressable(
                pressedScale: 0.88,
                onTap: _toggleCollapse,
                child: Container(
                  padding: const EdgeInsets.all(4.5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.expand_less_rounded,
                    size: 14,
                    color: isDark ? Colors.white70 : AppTheme.mutedText,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // Close button [X]
              ApplePressable(
                pressedScale: 0.88,
                onTap: _permanentlyDismiss,
                child: Container(
                  padding: const EdgeInsets.all(4.5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: isDark ? Colors.white70 : AppTheme.mutedText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
