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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'SAMPLE STUDY COMMUNITY',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppTheme.mutedText,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _names.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) => Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppTheme.accentSubtle,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(_names[index],
                  style: TextStyle(
                    color: AppTheme.inkForeground,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  )),
            ),
          ),
        ),
      ],
    );
  }
}
