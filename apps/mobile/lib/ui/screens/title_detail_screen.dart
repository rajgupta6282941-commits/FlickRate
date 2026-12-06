import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_repository.dart';
import '../../data/provider_api_features.dart';
import '../../models/movie_title.dart';
import '../../models/review.dart';
import '../../models/title_identity.dart';
import '../../state/app_controller.dart';
import '../../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/verdict_badge.dart';
import '../widgets/flick_image.dart';
import '../../data/provider_api_repository.dart';
import 'review_composer.dart';
import 'video_player_screen.dart';

final providerTitleDetailsProvider =
    FutureProvider.family<MovieTitle, TitleIdentity>((ref, identity) {
  return ref.watch(catalogRepositoryProvider).getProviderTitleDetails(identity);
});

class TitleDetailScreen extends ConsumerWidget {
  const TitleDetailScreen({required this.movie, super.key});
  final MovieTitle movie;

  Future<void> _openComposer(
    BuildContext context,
    MovieTitle title,
    UserReview? existing,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReviewComposer(movie: title, existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final titleDetails = movie.identity == null
        ? null
        : ref.watch(providerTitleDetailsProvider(movie.identity!));
    final title = titleDetails?.value ?? movie;
    final isSaved = title.identity != null
        ? state.providerWatchlist.containsKey(title.identity!.key)
        : state.watchlistIds.contains(title.id);
    final providerReview = title.identity == null
        ? null
        : state.providerReviews[title.identity!.key];
    final review = providerReview == null
        ? (title.identity == null ? state.reviews[title.id] : null)
        : UserReview(
            titleId: title.id,
            verdict: providerReview.verdict,
            rating: providerReview.rating,
            body: providerReview.body,
            createdAt: providerReview.createdAt,
            containsSpoilers: providerReview.containsSpoilers,
          );
    Future<void> toggleWatchlist() async {
      try {
        if (title.identity == null) {
          await ref
              .read(appControllerProvider.notifier)
              .toggleWatchlist(title.id);
        } else {
          await ref
              .read(appControllerProvider.notifier)
              .toggleProviderWatchlist(title);
        }
      } catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(providerApiErrorMessage(error))),
        );
      }
    }

    return Scaffold(
      backgroundColor: FlickColors.background,
      body: Stack(children: [
        CustomScrollView(slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: FlickColors.background,
            leading: Padding(
                padding: const EdgeInsets.all(7),
                child: _CircleAction(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).maybePop())),
            actions: [
              Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: _CircleAction(
                      icon: isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_add_outlined,
                      onTap: toggleWatchlist))
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(fit: StackFit.expand, children: [
                if (title.backdropUrl.isNotEmpty)
                  FlickImage(imageUrl: title.backdropUrl)
                else
                  _DetailBackdrop(),
                const DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x33080A11), Color(0xFF090B12)],
                            stops: [0.1, 1]))),
                Positioned(
                    left: 22,
                    right: 22,
                    bottom: 25,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                  color: FlickColors.lavender
                                      .withValues(alpha: 0.18),
                                  border: Border.all(
                                      color: FlickColors.lavender
                                          .withValues(alpha: 0.3)),
                                  borderRadius: BorderRadius.circular(8)),
                              child: Text(title.mediaLabel,
                                  style: const TextStyle(
                                      color: FlickColors.lavenderBright,
                                      fontSize: 9,
                                      letterSpacing: 1.3,
                                      fontWeight: FontWeight.w900))),
                          const SizedBox(height: 10),
                          Text(title.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  height: 1.04,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.8)),
                          const SizedBox(height: 8),
                          Text(
                              '${title.releaseYear}  ·  ${title.genres.take(3).join('  /  ')}',
                              style: const TextStyle(
                                  color: Color(0xFFD0D0D9),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                        ])),
              ]),
            ),
          ),
          SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
              sliver: SliverList.list(children: [
                Row(children: [
                  if (title.tmdbRating > 0)
                    _InfoPill(
                        icon: Icons.star_rounded,
                        label: title.tmdbRating.toStringAsFixed(1),
                        color: FlickColors.gold),
                  if (title.originalLanguage != null &&
                      title.originalLanguage!.isNotEmpty) ...[
                    if (title.tmdbRating > 0) const SizedBox(width: 8),
                    _InfoPill(
                        icon: Icons.language_rounded,
                        label: title.originalLanguage!.toUpperCase(),
                        color: FlickColors.mint),
                  ],
                  const Spacer(),
                  if (title.isIndian)
                    const Text('MADE IN INDIA 🇮🇳',
                        style: TextStyle(
                            color: FlickColors.mint,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6)),
                ]),
                const SizedBox(height: 20),
                Text('The story',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                    title.overview.isEmpty
                        ? 'Synopsis details will be available when the live title catalogue is connected.'
                        : title.overview,
                    style: const TextStyle(
                        color: FlickColors.muted, fontSize: 13, height: 1.65)),
                const SizedBox(height: 24),
                Row(children: [
                  Expanded(
                      child: _ActionButton(
                          icon: Icons.play_arrow_rounded,
                          label: 'Stream',
                          filled: true,
                          onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      VideoPlayerScreen(movie: title),
                                ),
                              ))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _ActionButton(
                          icon: isSaved
                              ? Icons.bookmark_added_rounded
                              : Icons.bookmark_add_outlined,
                          label: isSaved ? 'Saved' : 'Watchlist',
                          filled: false,
                          onTap: toggleWatchlist)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _ActionButton(
                          icon: Icons.rate_review_rounded,
                          label: review == null ? 'Verdict' : 'Edit',
                          filled: false,
                          onTap: () => _openComposer(context, title, review))),
                ]),
                if (title.identity != null) ...[
                  const SizedBox(height: 10),
                  _ProviderCollectionAction(title: title),
                ],
                const SizedBox(height: 26),
                const SectionHeading('Your take',
                    subtitle: 'Your verdict belongs to you'),
                if (review == null)
                  GlassPanel(
                      padding: const EdgeInsets.all(17),
                      child: Row(children: [
                        const Icon(Icons.chat_bubble_outline_rounded,
                            color: FlickColors.lavenderBright),
                        const SizedBox(width: 11),
                        const Expanded(
                            child: Text(
                                'Haven’t rated this one yet. Be honest — the group chat can handle it.',
                                style: TextStyle(
                                    color: FlickColors.muted,
                                    fontSize: 11,
                                    height: 1.45))),
                        TextButton(
                            onPressed: () =>
                                _openComposer(context, title, null),
                            child: const Text('Rate it'))
                      ]))
                else
                  GlassPanel(
                      padding: const EdgeInsets.all(17),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const Text('YOUR VERDICT',
                                  style: TextStyle(
                                      color: FlickColors.muted,
                                      fontSize: 9,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.w900)),
                              const Spacer(),
                              Text('${review.rating.toStringAsFixed(1)} / 5',
                                  style: const TextStyle(
                                      color: FlickColors.gold,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12))
                            ]),
                            const SizedBox(height: 11),
                            VerdictBadge(verdict: review.verdict),
                            if (review.body.isNotEmpty) ...[
                              const SizedBox(height: 13),
                              Text(review.body,
                                  style: const TextStyle(
                                      color: FlickColors.text,
                                      fontSize: 12,
                                      height: 1.6))
                            ],
                            if (review.containsSpoilers) ...[
                              const SizedBox(height: 9),
                              const Row(children: [
                                Icon(Icons.visibility_off_outlined,
                                    color: FlickColors.rose, size: 13),
                                SizedBox(width: 6),
                                Text('Contains spoilers',
                                    style: TextStyle(
                                        color: FlickColors.rose,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700))
                              ])
                            ],
                            const SizedBox(height: 12),
                            Row(children: [
                              TextButton(
                                  onPressed: () =>
                                      _openComposer(context, title, review),
                                  child: const Text('Edit review')),
                              const Spacer(),
                              TextButton(
                                  onPressed: () async {
                                    try {
                                      if (title.identity == null) {
                                        await ref
                                            .read(
                                                appControllerProvider.notifier)
                                            .deleteReview(title.id);
                                      } else {
                                        await ref
                                            .read(
                                                appControllerProvider.notifier)
                                            .deleteProviderReview(title);
                                      }
                                    } catch (error) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                        content: Text(
                                            providerApiErrorMessage(error)),
                                      ));
                                    }
                                  },
                                  child: const Text('Delete',
                                      style:
                                          TextStyle(color: FlickColors.rose)))
                            ]),
                          ])),
                const SizedBox(height: 24),
                const SectionHeading('The FlickRate community',
                    subtitle:
                        'Real-time reviews and verdicts from other users'),
                const SizedBox(height: 12),
                if (titleDetails?.hasError == true)
                  GlassPanel(
                    child: Text(
                      providerApiErrorMessage(titleDetails!.error!),
                      style: const TextStyle(
                        color: FlickColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                _CommunityReviewsSection(movie: title),
              ])),
        ]),
      ]),
    );
  }
}

class _CommunityReviewsSection extends ConsumerStatefulWidget {
  const _CommunityReviewsSection({required this.movie});
  final MovieTitle movie;

  @override
  ConsumerState<_CommunityReviewsSection> createState() =>
      _CommunityReviewsSectionState();
}

class _ProviderCollectionAction extends ConsumerWidget {
  const _ProviderCollectionAction({required this.title});

  final MovieTitle title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featureGate = ref.watch(providerApiFeatureGateProvider);
    final lists = ref.watch(appControllerProvider).providerLists;
    final canWrite = featureGate.userWritesEnabled &&
        featureGate.identityRegistrationEnabled &&
        featureGate.userReadsEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: !canWrite || lists.isEmpty
              ? null
              : () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      backgroundColor: FlickColors.surface,
                      title: const Text('Add to a collection'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: lists
                            .map((list) => ListTile(
                                  title: Text(list.title),
                                  subtitle: Text(
                                      '${list.items.length} title${list.items.length == 1 ? '' : 's'}'),
                                  onTap: () async {
                                    Navigator.of(dialogContext).pop();
                                    try {
                                      await ref
                                          .read(appControllerProvider.notifier)
                                          .toggleProviderTitleInList(
                                            list.id,
                                            title,
                                          );
                                    } catch (error) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                        content: Text(
                                            providerApiErrorMessage(error)),
                                      ));
                                    }
                                  },
                                ))
                            .toList(),
                      ),
                    ),
                  ),
          icon: const Icon(Icons.playlist_add_rounded),
          label: const Text('Add to a collection'),
        ),
        if (!canWrite)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              featureGate.userWriteStatus,
              style: const TextStyle(
                color: FlickColors.muted,
                fontSize: 10,
              ),
            ),
          )
        else if (lists.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Create a provider-aware collection in your profile first.',
              style: TextStyle(
                color: FlickColors.muted,
                fontSize: 10,
              ),
            ),
          ),
      ],
    );
  }
}

class _CommunityReviewsSectionState
    extends ConsumerState<_CommunityReviewsSection> {
  late Future<List<Map<String, dynamic>>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _reviewsFuture = ref
        .read(catalogRepositoryProvider)
        .getTitleCommunityReviewsFor(widget.movie);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _reviewsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: FlickColors.lavender),
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return GlassPanel(
            child: Text(
              providerApiErrorMessage(snapshot.error!),
              style: const TextStyle(
                color: FlickColors.muted,
                fontSize: 11,
              ),
            ),
          );
        }
        final reviews = snapshot.data ?? [];
        if (reviews.isEmpty) {
          return const GlassPanel(
            padding: EdgeInsets.all(17),
            child: Row(children: [
              Icon(Icons.groups_2_rounded,
                  color: FlickColors.lavenderBright, size: 23),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No community verdicts yet for this title. Be the first to drop your take!',
                  style: TextStyle(
                      color: FlickColors.muted, fontSize: 11, height: 1.55),
                ),
              ),
            ]),
          );
        }

        return Column(
          children: reviews.map((r) {
            final authState = ref.watch(authControllerProvider);
            final currentUid = authState.firebaseUser?.uid;
            final currentEmail = authState.firebaseUser?.email;
            final profile = authState.profile;

            final author = r['author'] as Map<String, dynamic>? ?? {};
            final authorUid = r['uid'] as String? ?? author['uid'] as String?;
            final authorEmail = author['email'] as String?;
            final isCurrentUser =
                (currentUid != null && authorUid == currentUid) ||
                    (currentEmail != null &&
                        authorEmail != null &&
                        currentEmail == authorEmail);

            final authorUsername =
                isCurrentUser && profile != null && profile.username.isNotEmpty
                    ? profile.username
                    : ((author['username'] as String?)?.trim() ?? '');
            final username =
                authorUsername.isNotEmpty ? authorUsername : 'movie_fan';
            final authorName =
                isCurrentUser && profile != null && profile.name.isNotEmpty
                    ? profile.name
                    : ((author['name'] as String?)?.trim() ?? '');
            final name = authorName.isNotEmpty ? authorName : username;
            final body = r['body'] as String? ?? '';
            final rating = (r['rating'] as num?)?.toDouble() ?? 5.0;
            final verdictCode = r['verdict'] as String? ?? 'goated_fr';
            final vEnum = ReviewVerdictCopy.fromCode(verdictCode);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassPanel(
                padding: const EdgeInsets.all(14),
                radius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: FlickColors.lavender.withValues(alpha: 0.2),
                          ),
                          child: Center(
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'C',
                              style: const TextStyle(
                                  color: FlickColors.text,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(name,
                                      style: const TextStyle(
                                          color: FlickColors.text,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12)),
                                  if (name
                                          .toLowerCase()
                                          .contains('raj gupta') ||
                                      username
                                              .toLowerCase()
                                              .replaceAll(' ', '') ==
                                          'rajgupta' ||
                                      username
                                              .toLowerCase()
                                              .replaceAll(' ', '') ==
                                          'raj') ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFFF59E0B),
                                            Color(0xFFD97706)
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.verified_rounded,
                                              color: Colors.white, size: 10),
                                          SizedBox(width: 3),
                                          Text(
                                            'OWNER',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 8,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text('@$username',
                                  style: const TextStyle(
                                      color: FlickColors.muted, fontSize: 10)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('${rating.toStringAsFixed(1)} / 5',
                                style: const TextStyle(
                                    color: FlickColors.gold,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13)),
                            const SizedBox(height: 3),
                            VerdictBadge(verdict: vEnum, compact: true),
                          ],
                        ),
                      ],
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(body,
                          style: const TextStyle(
                              color: FlickColors.text,
                              fontSize: 11,
                              height: 1.45)),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _DetailBackdrop extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [
        Color(0xFF39314F),
        Color(0xFF131A29),
        FlickColors.background
      ], begin: Alignment.topLeft, end: Alignment.bottomRight)),
      child: const Center(
          child: Icon(Icons.local_movies_rounded,
              color: Color(0x44FFFFFF), size: 72)));
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.black.withValues(alpha: 0.38),
      shape: const CircleBorder(),
      child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, color: Colors.white, size: 18))));
}

class _InfoPill extends StatelessWidget {
  const _InfoPill(
      {required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.11),
          border: Border.all(color: color.withValues(alpha: 0.25)),
          borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(icon, color: color, size: 13),
        const SizedBox(width: 5),
        Text(label,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w900))
      ]));
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(
      {required this.icon,
      required this.label,
      required this.filled,
      required this.onTap});
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 48,
      child: filled
          ? FilledButton.icon(
              onPressed: onTap,
              icon: Icon(icon, size: 17),
              label: Text(label),
              style: FilledButton.styleFrom(
                  backgroundColor: FlickColors.lavender,
                  foregroundColor: FlickColors.background,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                  textStyle: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 11)))
          : OutlinedButton.icon(
              onPressed: onTap,
              icon: Icon(icon, size: 17),
              label: Text(label),
              style: OutlinedButton.styleFrom(
                  foregroundColor: FlickColors.text,
                  side: const BorderSide(color: FlickColors.line),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                  textStyle: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 11))));
}
