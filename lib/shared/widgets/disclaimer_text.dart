import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

const String kDisclaimer =
    'NETA KHEL is a work of fictional satire for fun only. All characters, '
    'names, parties and events are imaginary — any resemblance to real '
    'persons or political parties is purely coincidental. No real votes '
    'were harmed in the making of these games.';

/// Small disclaimer line used on the title screen, settings and about areas.
class DisclaimerText extends StatelessWidget {
  final TextAlign textAlign;
  final double fontSize;

  const DisclaimerText({
    super.key,
    this.textAlign = TextAlign.center,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      kDisclaimer,
      textAlign: textAlign,
      style: TextStyle(
        fontSize: fontSize,
        height: 1.35,
        color: AppColors.ink.withValues(alpha: 0.65),
      ),
    );
  }
}

/// Card version with an icon, for the title screen.
class DisclaimerCard extends StatelessWidget {
  const DisclaimerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.7)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, size: 18, color: AppColors.secondary),
          SizedBox(width: 10),
          Expanded(child: DisclaimerText(textAlign: TextAlign.left)),
        ],
      ),
    );
  }
}
