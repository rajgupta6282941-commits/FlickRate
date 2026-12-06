import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_repository.dart';
import '../../data/provider_api_features.dart';
import '../../data/provider_api_repository.dart';
import '../../models/movie_title.dart';
import '../../models/provider_user_data.dart';
import '../../models/review.dart';
import '../../state/app_controller.dart';
import '../../state/auth_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/verdict_badge.dart';
import '../widgets/flick_image.dart';
import 'edit_profile_screen.dart';
import 'title_detail_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _newListController = TextEditingController();
  final _newListDescController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _newListController.dispose();
    _newListDescController.dispose();
    super.dispose();
  }

  void _showCreateListDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool providerAware,
  }) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: FlickColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Create Custom List',
            style: TextStyle(
                color: FlickColors.text, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _newListController,
              style: const TextStyle(color: FlickColors.text, fontSize: 13),
              decoration: const InputDecoration(
                  labelText: 'List Title (e.g. All-time favorites)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newListDescController,
              style: const TextStyle(color: FlickColors.text, fontSize: 13),
              decoration:
                  const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel',
                style: TextStyle(color: FlickColors.muted)),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_newListController.text.trim().isNotEmpty) {
                try {
                  final controller = ref.read(appControllerProvider.notifier);
                  if (providerAware) {
                    await controller.createProviderList(
                      _newListController.text.trim(),
                      _newListDescController.text.trim(),
                    );
                  } else {
                    await controller.createCustomList(
                      _newListController.text.trim(),
                      _newListDescController.text.trim(),
                    );
                  }
                  _newListController.clear();
                  _newListDescController.clear();
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(providerApiErrorMessage(error))),
                  );
                }
              }
            },
            style:
                ElevatedButton.styleFrom(backgroundColor: FlickColors.lavender),
            child: const Text('Create',
                style: TextStyle(
                    color: FlickColors.background,
                    fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final featureGate = ref.watch(providerApiFeatureGateProvider);
    final authState = ref.watch(authControllerProvider);
    final profile = authState.profile;
    final displayName = profile?.name ??
        authState.firebaseUser?.displayName ??
        'Movie Enthusiast';
    final username = profile?.username ??
        (authState.firebaseUser?.email?.split('@').first ?? 'your_flickrate');
    final bio = profile?.bio ?? 'Collecting stories, not just ratings.';
    final isOwner = displayName.toLowerCase().contains('raj gupta') ||
        username.toLowerCase().replaceAll(' ', '') == 'rajgupta' ||
        username.toLowerCase().replaceAll(' ', '') == 'raj';

    final reviews = state.reviews.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final providerReviews = state.providerReviews.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final reviewCount = reviews.length + providerReviews.length;
    final allReviewRatings = [
      ...reviews.map((review) => review.rating),
      ...providerReviews.map((review) => review.rating),
    ];
    final catalog = ref.watch(catalogProvider).value ?? const <MovieTitle>[];
    final avg = allReviewRatings.isEmpty
        ? 0.0
        : allReviewRatings.reduce((a, b) => a + b) / allReviewRatings.length;

    final moviesWatched = reviewCount;
    final savedCount =
        state.watchlistIds.length + state.providerWatchlist.length;
    final customLists = state.customLists;

    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('YOUR CORNER OF THE INTERNET',
                            style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 2,
                                fontWeight: FontWeight.w900,
                                color: FlickColors.lavenderBright)),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Edit Profile',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const EditProfileScreen()),
                          ),
                          icon: const Icon(Icons.edit_outlined,
                              color: FlickColors.lavenderBright, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Log out',
                          onPressed: () async {
                            final signedOut = await ref
                                .read(authControllerProvider.notifier)
                                .signOut();
                            if (!signedOut && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not sign out. Please try again.',
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.logout_rounded,
                              color: FlickColors.rose, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GlassPanel(
                      padding: const EdgeInsets.all(18),
                      radius: 24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(colors: [
                                  FlickColors.lavender,
                                  Color(0xFF5C4DB2)
                                ]),
                                boxShadow: [
                                  BoxShadow(
                                      color: FlickColors.lavender
                                          .withValues(alpha: 0.25),
                                      blurRadius: 20)
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  displayName.isNotEmpty
                                      ? displayName[0].toUpperCase()
                                      : 'F',
                                  style: const TextStyle(
                                      color: FlickColors.background,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(displayName,
                                          style: const TextStyle(
                                              color: FlickColors.text,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 18)),
                                      if (isOwner) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFFF59E0B),
                                                Color(0xFFD97706)
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFFF59E0B)
                                                    .withValues(alpha: 0.4),
                                                blurRadius: 10,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.verified_rounded,
                                                  color: Colors.white,
                                                  size: 12),
                                              SizedBox(width: 4),
                                              Text(
                                                'OWNER',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 1.1,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text('@$username',
                                      style: const TextStyle(
                                          color: FlickColors.muted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  Text(bio,
                                      style: const TextStyle(
                                          color: FlickColors.lavenderBright,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3)),
                                ],
                              ),
                            ),
                          ]),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _ProfileStat(
                                  value: '$reviewCount', label: 'REVIEWS'),
                              _ProfileStat(
                                  value: '$savedCount', label: 'WATCHLIST'),
                              _ProfileStat(
                                  value: customLists.length.toString(),
                                  label: 'LISTS'),
                              _ProfileStat(
                                  value: reviewCount == 0
                                      ? '—'
                                      : avg.toStringAsFixed(1),
                                  label: 'AVG SCORE'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const GlassPanel(
                      padding: EdgeInsets.all(13),
                      radius: 17,
                      child: Row(children: [
                        Icon(Icons.cloud_done_rounded,
                            color: FlickColors.mint, size: 17),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Cloud sync active · Reviews, watchlists, and custom lists sync in real-time with MongoDB Atlas.',
                            style: TextStyle(
                                color: FlickColors.muted,
                                fontSize: 10,
                                height: 1.45),
                          ),
                        ),
                        Icon(Icons.verified_user_rounded,
                            color: FlickColors.mint, size: 15),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      labelColor: FlickColors.text,
                      unselectedLabelColor: FlickColors.muted,
                      indicatorColor: FlickColors.lavenderBright,
                      indicatorSize: TabBarIndicatorSize.label,
                      labelStyle: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 11),
                      tabs: const [
                        Tab(text: 'Overview'),
                        Tab(text: 'Reviews'),
                        Tab(text: 'Watchlist'),
                        Tab(text: 'Lists'),
                        Tab(text: 'Activity'),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            children: [
              // 1. Overview Tab
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                children: [
                  const SectionHeading('Recent Activity & Stats',
                      subtitle: 'Your viewing journey at a glance'),
                  const SizedBox(height: 12),
                  GlassPanel(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('MOVIES & SERIES LOGGED',
                            style: TextStyle(
                                color: FlickColors.muted,
                                fontSize: 9,
                                letterSpacing: 1.3,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Text('$moviesWatched titles reviewed with verdicts',
                            style: const TextStyle(
                                color: FlickColors.text,
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                        const SizedBox(height: 14),
                        const LinearProgressIndicator(
                          value: 0.75,
                          backgroundColor: FlickColors.surface2,
                          color: FlickColors.lavenderBright,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionHeading('Latest Verdict',
                      subtitle: 'Your most recent rating'),
                  const SizedBox(height: 12),
                  if (reviewCount == 0)
                    const GlassPanel(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                            'No reviews logged yet. Drop your first verdict!',
                            style: TextStyle(
                                color: FlickColors.muted, fontSize: 12)),
                      ),
                    )
                  else if (reviews.isNotEmpty)
                    _ReviewItemCard(review: reviews.first, catalog: catalog),
                  if (reviews.isEmpty && providerReviews.isNotEmpty)
                    _ProviderReviewItemCard(review: providerReviews.first),
                ],
              ),

              // 2. Reviews Tab
              reviewCount == 0
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: GlassPanel(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.rate_review_outlined,
                                  size: 34, color: FlickColors.lavender),
                              SizedBox(height: 12),
                              Text('No reviews yet',
                                  style: TextStyle(
                                      color: FlickColors.text,
                                      fontWeight: FontWeight.w800)),
                              SizedBox(height: 6),
                              Text(
                                  'Drop your first verdict to populate your wall.',
                                  style: TextStyle(
                                      color: FlickColors.muted, fontSize: 11)),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                      itemCount: reviewCount,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => index < reviews.length
                          ? _ReviewItemCard(
                              review: reviews[index],
                              catalog: catalog,
                            )
                          : _ProviderReviewItemCard(
                              review: providerReviews[index - reviews.length],
                            ),
                    ),

              // 3. Watchlist Tab
              state.watchlistIds.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: GlassPanel(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.bookmark_border_rounded,
                                  size: 34, color: FlickColors.lavender),
                              SizedBox(height: 12),
                              Text('Watchlist is empty',
                                  style: TextStyle(
                                      color: FlickColors.text,
                                      fontWeight: FontWeight.w800)),
                              SizedBox(height: 6),
                              Text(
                                  'Save titles from the explore or home screen.',
                                  style: TextStyle(
                                      color: FlickColors.muted, fontSize: 11)),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                      itemCount: state.watchlistIds.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final id = state.watchlistIds.elementAt(index);
                        final movieMatch = catalog
                            .where((m) => m.identity == null && m.id == id);
                        if (movieMatch.isEmpty) return const SizedBox.shrink();
                        final movie = movieMatch.first;
                        return InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      TitleDetailScreen(movie: movie))),
                          child: GlassPanel(
                            padding: const EdgeInsets.all(12),
                            radius: 18,
                            child: Row(children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 50,
                                  height: 75,
                                  child: FlickImage(imageUrl: movie.posterUrl),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(movie.title,
                                        style: const TextStyle(
                                            color: FlickColors.text,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13)),
                                    const SizedBox(height: 6),
                                    Text(
                                        '${movie.releaseYear}  ·  ${movie.mediaLabel}',
                                        style: const TextStyle(
                                            color: FlickColors.muted,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                onPressed: () => ref
                                    .read(appControllerProvider.notifier)
                                    .toggleWatchlist(movie.id),
                                icon: const Icon(Icons.bookmark_remove_outlined,
                                    color: FlickColors.rose),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),

              // 4. Lists Tab
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                children: [
                  Row(
                    children: [
                      const Text('CUSTOM COLLECTIONS',
                          style: TextStyle(
                              color: FlickColors.muted,
                              fontSize: 9,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w900)),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: () => _showCreateListDialog(
                          context,
                          ref,
                          providerAware: featureGate.catalogReadsEnabled &&
                              featureGate.userWritesEnabled,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('New List',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: FlickColors.lavender,
                          foregroundColor: FlickColors.background,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (customLists.isEmpty)
                    const GlassPanel(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                            'No custom lists yet. Create collections like "Weekend Binge" or "All-Time Favorites".',
                            style: TextStyle(
                                color: FlickColors.muted,
                                fontSize: 12,
                                height: 1.4)),
                      ),
                    )
                  else
                    ...customLists.map((list) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: GlassPanel(
                            padding: const EdgeInsets.all(16),
                            radius: 18,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(list.title,
                                              style: const TextStyle(
                                                  color: FlickColors.text,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 14)),
                                          if (list.description.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(list.description,
                                                style: const TextStyle(
                                                    color: FlickColors.muted,
                                                    fontSize: 11)),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => ref
                                          .read(appControllerProvider.notifier)
                                          .deleteCustomList(list.id),
                                      icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: FlickColors.rose,
                                          size: 18),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '${list.movieIds.length} title${list.movieIds.length == 1 ? '' : 's'} saved',
                                  style: const TextStyle(
                                      color: FlickColors.lavenderBright,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        )),
                  if (featureGate.catalogReadsEnabled) ...[
                    const SizedBox(height: 22),
                    const Text('PROVIDER-AWARE COLLECTIONS',
                        style: TextStyle(
                            color: FlickColors.muted,
                            fontSize: 9,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 12),
                    if (!featureGate.userReadsEnabled)
                      const GlassPanel(
                        child: Text(
                          'Provider-aware list reads are disabled for this build.',
                          style: TextStyle(
                            color: FlickColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      )
                    else if (state.providerLists.isEmpty)
                      const GlassPanel(
                        child: Text(
                          'No provider-aware lists yet.',
                          style: TextStyle(
                            color: FlickColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      )
                    else
                      ...state.providerLists.map((list) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: GlassPanel(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(list.title,
                                            style: const TextStyle(
                                                color: FlickColors.text,
                                                fontWeight: FontWeight.w900)),
                                        if (list.description.isNotEmpty)
                                          Text(list.description,
                                              style: const TextStyle(
                                                  color: FlickColors.muted,
                                                  fontSize: 11)),
                                        Text(
                                          '${list.items.length} title${list.items.length == 1 ? '' : 's'} saved',
                                          style: const TextStyle(
                                              color: FlickColors.lavenderBright,
                                              fontSize: 10),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () async {
                                      try {
                                        await ref
                                            .read(
                                                appControllerProvider.notifier)
                                            .deleteProviderList(list.id);
                                      } catch (error) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(SnackBar(
                                          content: Text(
                                              providerApiErrorMessage(error)),
                                        ));
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: FlickColors.rose,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                    if (!featureGate.userWritesEnabled)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          featureGate.userWriteStatus,
                          style: const TextStyle(
                            color: FlickColors.muted,
                            fontSize: 10,
                          ),
                        ),
                      ),
                  ],
                ],
              ),

              // 5. Activity Tab
              reviewCount == 0
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: GlassPanel(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                                'No recent activity recorded. Engage with titles to build your pulse.',
                                style: TextStyle(
                                    color: FlickColors.muted, fontSize: 12)),
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 140),
                      itemCount: reviewCount,
                      itemBuilder: (context, index) {
                        if (index >= reviews.length) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ProviderReviewItemCard(
                              review: providerReviews[index - reviews.length],
                            ),
                          );
                        }
                        final review = reviews[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlassPanel(
                            padding: const EdgeInsets.all(14),
                            radius: 16,
                            child: Row(
                              children: [
                                const Icon(Icons.bolt_rounded,
                                    color: FlickColors.lavenderBright,
                                    size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('Published a new verdict',
                                          style: TextStyle(
                                              color: FlickColors.text,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12)),
                                      const SizedBox(height: 3),
                                      Text(
                                          'Rated ${review.rating.toStringAsFixed(1)} / 5 with "${review.verdict.label}"',
                                          style: const TextStyle(
                                              color: FlickColors.muted,
                                              fontSize: 10)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewItemCard extends StatelessWidget {
  const _ReviewItemCard({required this.review, required this.catalog});
  final UserReview review;
  final List<MovieTitle> catalog;

  @override
  Widget build(BuildContext context) {
    final matches = catalog
        .where((item) => item.identity == null && item.id == review.titleId);
    if (matches.isEmpty) return const SizedBox.shrink();
    final movie = matches.first;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => TitleDetailScreen(movie: movie))),
      child: GlassPanel(
        padding: const EdgeInsets.all(14),
        radius: 18,
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(movie.title,
                    style: const TextStyle(
                        color: FlickColors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 13)),
                const SizedBox(height: 7),
                VerdictBadge(verdict: review.verdict, compact: true),
                if (review.body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(review.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: FlickColors.muted, fontSize: 10, height: 1.45))
                ]
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Text(review.rating.toStringAsFixed(1),
                  style: const TextStyle(
                      color: FlickColors.gold,
                      fontWeight: FontWeight.w900,
                      fontSize: 17)),
              const Icon(Icons.star_rounded, color: FlickColors.gold, size: 13),
            ],
          ),
        ]),
      ),
    );
  }
}

class _ProviderReviewItemCard extends ConsumerStatefulWidget {
  const _ProviderReviewItemCard({required this.review});

  final ProviderUserReview review;

  @override
  ConsumerState<_ProviderReviewItemCard> createState() =>
      _ProviderReviewItemCardState();
}

class _ProviderReviewItemCardState
    extends ConsumerState<_ProviderReviewItemCard> {
  late Future<MovieTitle> _titleFuture;

  @override
  void initState() {
    super.initState();
    _titleFuture = ref
        .read(catalogRepositoryProvider)
        .getProviderTitleDetails(widget.review.identity);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<MovieTitle>(
        future: _titleFuture,
        builder: (context, snapshot) {
          final title = snapshot.data;
          final titleLabel = title?.title ??
              '${widget.review.identity.provider.toUpperCase()} title '
                  '${widget.review.identity.providerId}';
          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: title == null
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => TitleDetailScreen(movie: title),
                    )),
            child: GlassPanel(
              padding: const EdgeInsets.all(14),
              radius: 18,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titleLabel,
                            style: const TextStyle(
                                color: FlickColors.text,
                                fontWeight: FontWeight.w800,
                                fontSize: 13)),
                        const SizedBox(height: 7),
                        VerdictBadge(
                          verdict: widget.review.verdict,
                          compact: true,
                        ),
                        if (widget.review.body.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(widget.review.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: FlickColors.muted,
                                  fontSize: 10,
                                  height: 1.45))
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    children: [
                      Text(widget.review.rating.toStringAsFixed(1),
                          style: const TextStyle(
                              color: FlickColors.gold,
                              fontWeight: FontWeight.w900,
                              fontSize: 17)),
                      const Icon(Icons.star_rounded,
                          color: FlickColors.gold, size: 13),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: FlickColors.text,
                  fontWeight: FontWeight.w900,
                  fontSize: 17)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  color: FlickColors.muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8)),
        ],
      );
}
