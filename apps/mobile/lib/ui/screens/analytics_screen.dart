import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/review.dart';
import '../../state/app_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/verdict_badge.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final reviews = state.reviews.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final providerReviews = state.providerReviews.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final catalog = ref.watch(catalogProvider).value ?? const [];
    final movieById = {
      for (final movie in catalog)
        if (movie.identity == null) movie.id: movie,
    };
    final reviewCount = reviews.length + providerReviews.length;
    final allRatings = [
      ...reviews.map((review) => review.rating),
      ...providerReviews.map((review) => review.rating),
    ];
    final average = allRatings.isEmpty
        ? 0.0
        : allRatings.reduce((a, b) => a + b) / allRatings.length;
    final verdictCounts = <ReviewVerdict, int>{
      for (final verdict in ReviewVerdict.values) verdict: 0
    };
    for (final review in reviews) {
      verdictCounts[review.verdict] = (verdictCounts[review.verdict] ?? 0) + 1;
    }
    for (final review in providerReviews) {
      verdictCounts[review.verdict] = (verdictCounts[review.verdict] ?? 0) + 1;
    }
    final topVerdicts = verdictCounts.entries
        .where((entry) => entry.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final genreCounts = <String, int>{};
    for (final review in reviews) {
      final movie = movieById[review.titleId];
      for (final genre in movie?.genres.take(2) ?? const <String>[]) {
        genreCounts[genre] = (genreCounts[genre] ?? 0) + 1;
      }
    }
    final topGenres = genreCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final monthReviews = reviews
            .where((review) =>
                review.createdAt.month == DateTime.now().month &&
                review.createdAt.year == DateTime.now().year)
            .length +
        providerReviews
            .where((review) =>
                review.createdAt.month == DateTime.now().month &&
                review.createdAt.year == DateTime.now().year)
            .length;

    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(slivers: [
          SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              sliver: SliverToBoxAdapter(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('YOUR TASTE, IN DATA',
                        style: TextStyle(
                            fontSize: 9,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w900,
                            color: FlickColors.lavenderBright
                                .withValues(alpha: 0.9))),
                    const SizedBox(height: 8),
                    Text('Your Pulse.',
                        style: Theme.of(context).textTheme.headlineLarge),
                    const SizedBox(height: 8),
                    Text('A little self-awareness for your watch habits.',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 22),
                    Row(children: [
                      Expanded(
                          child: _MetricCard(
                              label: 'REVIEWS',
                              value: '$reviewCount',
                              icon: Icons.rate_review_rounded,
                              color: FlickColors.lavenderBright)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _MetricCard(
                              label: 'AVG. SCORE',
                              value: reviews.isEmpty
                                  ? '—'
                                  : average.toStringAsFixed(1),
                              suffix: '/ 5',
                              icon: Icons.star_rounded,
                              color: FlickColors.gold)),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                          child: _MetricCard(
                              label: 'WATCHLIST',
                              value:
                                  '${state.watchlistIds.length + state.providerWatchlist.length}',
                              icon: Icons.bookmark_rounded,
                              color: FlickColors.mint)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _MetricCard(
                              label: 'THIS MONTH',
                              value: '$monthReviews',
                              icon: Icons.local_fire_department_rounded,
                              color: FlickColors.rose)),
                    ]),
                    const SizedBox(height: 22),
                    GlassPanel(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SectionHeading('Your verdict mix',
                                  subtitle: 'What your taste has been saying'),
                              if (reviews.isEmpty)
                                const _EmptyAnalytics(
                                    message:
                                        'Your verdict breakdown will appear after your first review.')
                              else ...[
                                SizedBox(
                                    height: 165,
                                    child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Expanded(
                                              child: CustomPaint(
                                                  size: const Size(
                                                      double.infinity, 145),
                                                  painter: _MiniDonutPainter(
                                                      counts: verdictCounts))),
                                          const SizedBox(width: 12),
                                          Expanded(
                                              child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: topVerdicts
                                                      .take(4)
                                                      .map((entry) => Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .only(
                                                                  bottom: 9),
                                                          child: Row(children: [
                                                            Container(
                                                                width: 7,
                                                                height: 7,
                                                                decoration: BoxDecoration(
                                                                    color: verdictColor(
                                                                        entry
                                                                            .key),
                                                                    shape: BoxShape
                                                                        .circle)),
                                                            const SizedBox(
                                                                width: 7),
                                                            Expanded(
                                                                child: Text(
                                                                    entry.key
                                                                        .label,
                                                                    style: const TextStyle(
                                                                        color: FlickColors
                                                                            .muted,
                                                                        fontSize:
                                                                            9,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .w700),
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis)),
                                                            Text(
                                                                '${entry.value}',
                                                                style: const TextStyle(
                                                                    color:
                                                                        FlickColors
                                                                            .text,
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w900))
                                                          ])))
                                                      .toList())),
                                        ])),
                              ],
                            ])),
                    const SizedBox(height: 16),
                    GlassPanel(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SectionHeading('Your taste DNA',
                                  subtitle:
                                      'Genres showing up in your reviews'),
                              if (topGenres.isEmpty)
                                const _EmptyAnalytics(
                                    message:
                                        'Rate a few titles to see your genre personality.')
                              else
                                ...topGenres.take(5).map((entry) =>
                                    _ProgressMetric(
                                        label: entry.key,
                                        value: entry.value.toDouble(),
                                        max: topGenres.first.value.toDouble(),
                                        suffix: '${entry.value}')),
                            ])),
                    const SizedBox(height: 16),
                    const GlassPanel(
                        padding: EdgeInsets.all(18),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SectionHeading('Watch party question',
                                  subtitle:
                                      'A tiny community pulse — vote locally'),
                              Text('Which vibe are you choosing tonight?',
                                  style: TextStyle(
                                      fontSize: 15,
                                      color: FlickColors.text,
                                      fontWeight: FontWeight.w800)),
                              SizedBox(height: 12),
                              _PollOption(
                                  label: 'Mind-bending sci-fi 🌀',
                                  pollId: 101,
                                  votes: 48,
                                  total: 118),
                              _PollOption(
                                  label: 'Full-on action mode 💥',
                                  pollId: 102,
                                  votes: 34,
                                  total: 118),
                              _PollOption(
                                  label: 'Comfort rewatch 🍿',
                                  pollId: 103,
                                  votes: 36,
                                  total: 118),
                              SizedBox(height: 7),
                              Text(
                                  'Demo poll · Your choice is stored on this device',
                                  style: TextStyle(
                                      color: FlickColors.muted, fontSize: 9)),
                            ])),
                    const SizedBox(height: 140),
                  ]))),
        ]),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(
      {required this.label,
      required this.value,
      required this.icon,
      required this.color,
      this.suffix = ''});
  final String label;
  final String value;
  final String suffix;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => GlassPanel(
      padding: const EdgeInsets.all(15),
      radius: 19,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 15, color: color),
          const Spacer(),
          Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle))
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(value,
              style: const TextStyle(
                  color: FlickColors.text,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1)),
          if (suffix.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(left: 3, bottom: 5),
                child: Text(suffix,
                    style:
                        const TextStyle(color: FlickColors.muted, fontSize: 9)))
        ]),
        const SizedBox(height: 5),
        Text(label,
            style: const TextStyle(
                color: FlickColors.muted,
                fontSize: 9,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800)),
      ]));
}

class _EmptyAnalytics extends StatelessWidget {
  const _EmptyAnalytics({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Row(children: [
        const Icon(Icons.auto_awesome_rounded,
            color: FlickColors.lavender, size: 21),
        const SizedBox(width: 10),
        Expanded(
            child: Text(message,
                style: const TextStyle(
                    color: FlickColors.muted, fontSize: 11, height: 1.5)))
      ]));
}

class _ProgressMetric extends StatelessWidget {
  const _ProgressMetric(
      {required this.label,
      required this.value,
      required this.max,
      required this.suffix});
  final String label;
  final double value;
  final double max;
  final String suffix;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: FlickColors.text,
                      fontSize: 11,
                      fontWeight: FontWeight.w700))),
          Text(suffix,
              style: const TextStyle(
                  color: FlickColors.lavenderBright,
                  fontSize: 10,
                  fontWeight: FontWeight.w800))
        ]),
        const SizedBox(height: 7),
        ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
                value: max == 0 ? 0 : value / max,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.07),
                color: FlickColors.lavender)),
      ]));
}

class _PollOption extends ConsumerWidget {
  const _PollOption(
      {required this.label,
      required this.pollId,
      required this.votes,
      required this.total});
  final String label;
  final int pollId;
  final int votes;
  final int total;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voted = ref.watch(appControllerProvider).pollVotes.contains(pollId);
    final percentage =
        ((votes + (voted ? 1 : 0)) / (total + (voted ? 1 : 0))).clamp(0.0, 1.0);
    return InkWell(
      onTap: () =>
          ref.read(appControllerProvider.notifier).togglePollVote(pollId),
      borderRadius: BorderRadius.circular(13),
      child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
              color: voted
                  ? FlickColors.lavender.withValues(alpha: 0.1)
                  : Colors.white.withValues(alpha: 0.035),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                  color: voted
                      ? FlickColors.lavender.withValues(alpha: 0.4)
                      : FlickColors.line)),
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: Text(label,
                      style: TextStyle(
                          color: voted ? FlickColors.text : FlickColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700))),
              if (voted)
                const Icon(Icons.check_circle_rounded,
                    size: 14, color: FlickColors.lavenderBright),
              const SizedBox(width: 8),
              Text('${(percentage * 100).round()}%',
                  style: const TextStyle(
                      color: FlickColors.text,
                      fontSize: 10,
                      fontWeight: FontWeight.w900))
            ]),
            const SizedBox(height: 8),
            ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                    value: percentage,
                    minHeight: 4,
                    backgroundColor: Colors.white.withValues(alpha: 0.06),
                    color: voted
                        ? FlickColors.lavenderBright
                        : FlickColors.muted)),
          ])),
    );
  }
}

class _MiniDonutPainter extends CustomPainter {
  _MiniDonutPainter({required this.counts});
  final Map<ReviewVerdict, int> counts;
  @override
  void paint(Canvas canvas, Size size) {
    final total = counts.values.fold<int>(0, (sum, value) => sum + value);
    final rect = Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 118,
        height: 118);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    if (total == 0) {
      paint.color = Colors.white.withValues(alpha: 0.08);
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, paint);
      return;
    }
    var start = -math.pi / 2;
    for (final entry in counts.entries.where((entry) => entry.value > 0)) {
      final sweep = entry.value / total * (math.pi * 2 - 0.1);
      paint.color = verdictColor(entry.key);
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep + 0.1;
    }
  }

  @override
  bool shouldRepaint(covariant _MiniDonutPainter oldDelegate) =>
      oldDelegate.counts != counts;
}
