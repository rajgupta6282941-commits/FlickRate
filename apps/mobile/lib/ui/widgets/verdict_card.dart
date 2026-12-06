import 'package:material_ui/material_ui.dart';
import '../../models/review.dart';
import '../theme.dart';

Color verdictAccentColor(ReviewVerdict verdict) => switch (verdict) {
      ReviewVerdict.goatedFr => const Color(0xFFEAB308), // Gold
      ReviewVerdict.absoluteCinema => const Color(0xFFEF4444), // Red
      ReviewVerdict.peakContent => const Color(0xFFF97316), // Orange
      ReviewVerdict.hiddenGem => const Color(0xFF8B5CF6), // Violet
      ReviewVerdict.dilSeRecommended => const Color(0xFFF43F5E), // Rose
      ReviewVerdict.worthTheHype => const Color(0xFF3B82F6), // Blue
      ReviewVerdict.timepassProMax => const Color(0xFF10B981), // Emerald
      ReviewVerdict.oneTimeWatch => const Color(0xFF64748B), // Slate
      ReviewVerdict.midAf => const Color(0xFF94A3B8), // Grey
      ReviewVerdict.overhypedBro => const Color(0xFFEC4899), // Pink
      ReviewVerdict.disappointing => const Color(0xFF991B1B), // Dark red
      ReviewVerdict.skipKarBhai => const Color(0xFF334155), // Dark slate
    };

class VerdictCard extends StatelessWidget {
  const VerdictCard({
    required this.verdict,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final ReviewVerdict verdict;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = verdictAccentColor(verdict);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected
              ? color.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.035),
          border: Border.all(
            color: selected ? color : FlickColors.line,
            width: selected ? 1.5 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      verdict.emoji,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
                const Spacer(),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: color, size: 18),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              verdict.label,
              style: TextStyle(
                color: selected ? Colors.white : FlickColors.text,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              verdict.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:
                    selected ? color.withValues(alpha: 0.9) : FlickColors.muted,
                fontSize: 10,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
