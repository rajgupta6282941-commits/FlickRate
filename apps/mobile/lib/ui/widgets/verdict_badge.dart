import 'package:material_ui/material_ui.dart';

import '../../models/review.dart';
import '../theme.dart';

Color verdictColor(ReviewVerdict verdict) => switch (verdict) {
      ReviewVerdict.goatedFr ||
      ReviewVerdict.absoluteCinema ||
      ReviewVerdict.peakContent =>
        FlickColors.gold,
      ReviewVerdict.hiddenGem ||
      ReviewVerdict.dilSeRecommended =>
        FlickColors.mint,
      ReviewVerdict.worthTheHype ||
      ReviewVerdict.timepassProMax =>
        FlickColors.lavenderBright,
      ReviewVerdict.oneTimeWatch ||
      ReviewVerdict.midAf =>
        const Color(0xFFD5D1E5),
      ReviewVerdict.overhypedBro => FlickColors.rose,
      ReviewVerdict.disappointing ||
      ReviewVerdict.skipKarBhai =>
        const Color(0xFFFF8190),
    };

class VerdictBadge extends StatelessWidget {
  const VerdictBadge({required this.verdict, super.key, this.compact = false});
  final ReviewVerdict verdict;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = verdictColor(verdict);
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 11, vertical: compact ? 6 : 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(verdict.emoji, style: TextStyle(fontSize: compact ? 12 : 14)),
        const SizedBox(width: 6),
        Text(verdict.label,
            style: TextStyle(
                color: color,
                fontSize: compact ? 9 : 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.45)),
      ]),
    );
  }
}
