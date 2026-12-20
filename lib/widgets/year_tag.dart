import 'package:flutter/material.dart';
import '../models/app_state.dart';
import '../theme/app_theme.dart';

/// Compact editorial tag displaying a user's selected MBBS year.
/// Renders nothing when [year] is null so unset profiles stay clean.
class YearTag extends StatelessWidget {
  final MbbsYear? year;
  final double fontSize;
  final bool onDark;

  const YearTag({
    super.key,
    required this.year,
    this.fontSize = 10.0,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final selected = year;
    if (selected == null) return const SizedBox.shrink();

    final fg = onDark
        ? Colors.white.withValues(alpha: 0.9)
        : AppTheme.inkForeground.withValues(alpha: 0.78);
    final bg = onDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppTheme.accentPrimary.withValues(alpha: 0.08);
    final border = onDark
        ? Colors.white.withValues(alpha: 0.24)
        : AppTheme.accentPrimary.withValues(alpha: 0.24);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.0),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border, width: 0.75),
        borderRadius: BorderRadius.circular(5.0),
      ),
      child: Text(
        selected.tagLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: fg,
        ),
      ),
    );
  }
}
