import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// A name-only decorative community strip, separate from leaderboard data.
class CommunityNamesStrip extends StatefulWidget {
  const CommunityNamesStrip({super.key});

  @override
  State<CommunityNamesStrip> createState() => _CommunityNamesStripState();
}

class _CommunityNamesStripState extends State<CommunityNamesStrip> {
  late final List<String> _names = [
    'Aarav',
    'Aditi',
    'Anika',
    'Arjun',
    'Avani',
    'Diya',
    'Ishaan',
    'Isha',
    'Kabir',
    'Kavya',
    'Kiran',
    'Kiara',
    'Maya',
    'Meera',
    'Mira',
    'Neel',
    'Nisha',
    'Nitya',
    'Rhea',
    'Rishi',
    'Rohan',
    'Sana',
    'Sanjay',
    'Sara',
    'Shaurya',
    'Tanvi',
    'Tara',
    'Veer',
    'Vihaan',
    'Zara',
  ]..shuffle(Random());

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'SAMPLE STUDY COMMUNITY',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: AppTheme.mutedText,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _names.length,
            separatorBuilder: (context, index) => const SizedBox(width: 7),
            itemBuilder: (context, index) => Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: AppTheme.inkForeground
                    .withValues(alpha: isDark ? 0.07 : 0.04),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppTheme.inkForeground
                      .withValues(alpha: isDark ? 0.09 : 0.06),
                  width: 0.75,
                ),
              ),
              child: Text(
                _names[index],
                style: TextStyle(
                  color: AppTheme.inkForeground.withValues(alpha: 0.80),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
