import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_repository.dart';
import '../../data/provider_api_repository.dart';
import '../../models/movie_title.dart';
import '../../state/app_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/poster_card.dart';
import '../widgets/flick_image.dart';
import 'title_detail_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({required this.onExplore, super.key});
  final VoidCallback onExplore;

  void _openTitle(BuildContext context, MovieTitle movie) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TitleDetailScreen(movie: movie)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final homeRailsState = ref.watch(homeRailsProvider);
    final homeHeroState = ref.watch(homeHeroProvider);
    final homeRails = homeRailsState.value ?? {};
    final homeHero = homeHeroState.value;
    final appState = ref.watch(appControllerProvider);

    final trendingMovies =
        homeRails['trending_movies'] ?? (catalog.value ?? []);
    final popularMovies = homeRails['popular_movies'] ??
        ref.watch(popularMoviesProvider).value ??
        [];
    final popularTv =
        homeRails['popular_tv'] ?? ref.watch(popularTvProvider).value ?? [];
    final newReleases = homeRails['new_releases'] ??
        ref.watch(nowPlayingMoviesProvider).value ??
        [];
    final actionMovies = homeRails['action_movies'] ?? [];
    final scifiMovies = homeRails['scifi_movies'] ?? [];
    final thrillerMovies = homeRails['thriller_movies'] ?? [];
    final comedyMovies = homeRails['comedy_movies'] ?? [];
    final topRated = ref.watch(topRatedMoviesProvider).value ?? [];
    final trendingTv =
        homeRails['trending_tv'] ?? ref.watch(trendingTvProvider).value ?? [];

    final featuredMovie =
        homeHero ?? (trendingMovies.isNotEmpty ? trendingMovies.first : null);
    final hasAnyTitles = [
      ...trendingMovies,
      ...popularMovies,
      ...popularTv,
      ...newReleases,
      ...actionMovies,
      ...scifiMovies,
      ...thrillerMovies,
      ...comedyMovies,
      ...topRated,
      ...trendingTv,
    ].isNotEmpty;

    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: FlickColors.lavender,
          backgroundColor: FlickColors.surface,
          onRefresh: () async {
            // ignore: unused_result
            ref.refresh(homeRailsProvider);
            // ignore: unused_result
            ref.refresh(homeHeroProvider);
            // ignore: unused_result
            ref.refresh(catalogProvider);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                sliver: SliverToBoxAdapter(child: _Header(onSearch: onExplore)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                sliver: SliverToBoxAdapter(
                    child: _Greeting(reviewCount: appState.reviews.length)),
              ),
              if (featuredMovie != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  sliver: SliverToBoxAdapter(
                      child: _FeaturedCard(
                          movie: featuredMovie,
                          onTap: () => _openTitle(context, featuredMovie))),
                ),
              if (!hasAnyTitles && homeRailsState.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: FlickColors.lavender,
                    ),
                  ),
                ),
              if (!hasAnyTitles && homeRailsState.hasError)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: GlassPanel(
                        child: Text(
                          providerApiErrorMessage(homeRailsState.error!),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: FlickColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (!hasAnyTitles &&
                  !homeRailsState.isLoading &&
                  !homeRailsState.hasError)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: GlassPanel(
                        child: Text(
                          'No titles are available right now. Refresh to try again.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: FlickColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                sliver: SliverToBoxAdapter(
                    child: _QuickFilters(onExplore: onExplore)),
              ),
              if (trendingMovies.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Trending this week',
                      subtitle: 'Live catalogue with provider attribution',
                      items: trendingMovies,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (popularMovies.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Popular movies',
                      subtitle: 'What everyone is watching',
                      items: popularMovies,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (popularTv.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Popular TV shows',
                      subtitle: 'Bingeworthy series',
                      items: popularTv,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (newReleases.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'New releases',
                      subtitle: 'Just added to the catalog',
                      items: newReleases,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (actionMovies.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Action masterpieces',
                      subtitle: 'High octane hits',
                      items: actionMovies,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (scifiMovies.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Sci-Fi & Fantasy',
                      subtitle: 'Explore beyond reality',
                      items: scifiMovies,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (thrillerMovies.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Edge of your seat thrillers',
                      subtitle: 'Suspenseful and gripping',
                      items: thrillerMovies,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (comedyMovies.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Comedy specials',
                      subtitle: 'Laugh out loud',
                      items: comedyMovies,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (popularTv.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Trending TV shows',
                      subtitle: 'Series worth bingeing',
                      items: popularTv,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (topRated.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Top rated masterpieces',
                      subtitle: 'Critically acclaimed favorites',
                      items: topRated,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              if (trendingTv.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.only(top: 28),
                  sliver: SliverToBoxAdapter(
                    child: _TitleRail(
                      title: 'Trending series',
                      subtitle: 'Top television right now',
                      items: trendingTv,
                      onTap: (movie) => _openTitle(context, movie),
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 30, 20, 140),
                sliver: SliverToBoxAdapter(
                    child: _YourReviewsCard(
                        count: appState.reviews.length,
                        onTap: featuredMovie == null
                            ? onExplore
                            : () => _openTitle(context, featuredMovie))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSearch});
  final VoidCallback onSearch;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [FlickColors.lavenderBright, FlickColors.lavender]),
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                  color: FlickColors.lavender.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 6))
            ],
          ),
          child: const Icon(Icons.movie_filter_rounded,
              color: FlickColors.background, size: 23),
        ),
        const SizedBox(width: 10),
        RichText(
            text: const TextSpan(
                style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.8),
                children: [
              TextSpan(
                  text: 'Flick', style: TextStyle(color: FlickColors.text)),
              TextSpan(
                  text: 'Rate',
                  style: TextStyle(color: FlickColors.lavenderBright)),
              TextSpan(text: '.', style: TextStyle(color: FlickColors.mint)),
            ])),
        const Spacer(),
        InkWell(
          onTap: onSearch,
          borderRadius: BorderRadius.circular(15),
          child: const GlassPanel(
              padding: EdgeInsets.all(11),
              radius: 15,
              child: Icon(Icons.search_rounded,
                  color: FlickColors.text, size: 20)),
        ),
      ]);
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.reviewCount});
  final int reviewCount;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('YOUR DAILY DOSE OF CINEMA',
            style: TextStyle(
                fontSize: 9,
                letterSpacing: 2.1,
                fontWeight: FontWeight.w900,
                color: FlickColors.lavenderBright.withValues(alpha: 0.9))),
        const SizedBox(height: 9),
        Text('Find your next\nobsession.',
            style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(
            reviewCount == 0
                ? 'Fresh picks. Honest takes. Your kind of people.'
                : '$reviewCount verdict${reviewCount == 1 ? '' : 's'} dropped. Your taste is taking shape.',
            style: Theme.of(context).textTheme.bodyMedium),
      ]).animate().fadeIn(duration: 450.ms).slideY(begin: 0.08, end: 0);
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.movie, required this.onTap});
  final MovieTitle movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 225,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: FlickColors.surface2,
              boxShadow: [
                BoxShadow(
                    color: FlickColors.lavender.withValues(alpha: 0.09),
                    blurRadius: 30,
                    offset: const Offset(0, 12))
              ]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(fit: StackFit.expand, children: [
              if (movie.backdropUrl.isNotEmpty)
                FlickImage(imageUrl: movie.backdropUrl)
              else
                _BackdropFallback(movie: movie),
              const DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x22080A11), Color(0xEB080A11)],
                          stops: [0.12, 1]))),
              Positioned(
                  left: 18,
                  top: 17,
                  child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: FlickColors.lavender.withValues(alpha: 0.18),
                          border: Border.all(
                              color:
                                  FlickColors.lavender.withValues(alpha: 0.38)),
                          borderRadius: BorderRadius.circular(9)),
                      child: const Text("TONIGHT'S PICK",
                          style: TextStyle(
                              color: FlickColors.lavenderBright,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.3)))),
              Positioned(
                  left: 20,
                  right: 18,
                  bottom: 18,
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(movie.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 26,
                                      height: 1.05,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.7,
                                      color: Colors.white)),
                              const SizedBox(height: 7),
                              Text(
                                  '${movie.releaseYear}  ·  ${movie.genres.take(2).join('  /  ')}',
                                  style: const TextStyle(
                                      color: Color(0xFFD5D5E0),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 12),
                              const Row(children: [
                                Icon(Icons.play_circle_fill_rounded,
                                    color: FlickColors.lavenderBright,
                                    size: 17),
                                SizedBox(width: 6),
                                Text('Explore title',
                                    style: TextStyle(
                                        color: FlickColors.lavenderBright,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800))
                              ]),
                            ])),
                        const SizedBox(width: 8),
                        Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.13),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white38)),
                            child: const Icon(Icons.arrow_outward_rounded,
                                color: Colors.white, size: 18)),
                      ])),
            ]),
          ),
        ),
      );
}

class _BackdropFallback extends StatelessWidget {
  const _BackdropFallback({required this.movie});
  final MovieTitle movie;
  @override
  Widget build(BuildContext context) => Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [Color(0xFF272340), Color(0xFF121724), Color(0xFF35223B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight)),
      child: Center(
          child: Icon(Icons.movie_filter_rounded,
              size: 70, color: Colors.white.withValues(alpha: 0.14))));
}

class _QuickFilters extends StatelessWidget {
  const _QuickFilters({required this.onExplore});
  final VoidCallback onExplore;
  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        _FilterChip(
            label: 'For you',
            icon: Icons.auto_awesome_rounded,
            selected: true,
            onTap: onExplore),
        _FilterChip(
            label: 'Movies', icon: Icons.movie_outlined, onTap: onExplore),
        _FilterChip(label: 'Series', icon: Icons.tv_rounded, onTap: onExplore),
        _FilterChip(label: 'Anime', icon: Icons.bolt_rounded, onTap: onExplore),
      ]);
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(
      {required this.label,
      required this.icon,
      required this.onTap,
      this.selected = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
              color: selected
                  ? FlickColors.lavender.withValues(alpha: 0.16)
                  : Colors.white.withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                  color: selected
                      ? FlickColors.lavender.withValues(alpha: 0.42)
                      : FlickColors.line)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon,
                color:
                    selected ? FlickColors.lavenderBright : FlickColors.muted,
                size: 14),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: selected ? FlickColors.text : FlickColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700))
          ])));
}

class _TitleRail extends StatelessWidget {
  const _TitleRail(
      {required this.title,
      required this.subtitle,
      required this.items,
      required this.onTap});
  final String title;
  final String subtitle;
  final List<MovieTitle> items;
  final ValueChanged<MovieTitle> onTap;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SectionHeading(title, subtitle: subtitle)),
        if (items.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('New picks are on the way.',
                  style: TextStyle(color: FlickColors.muted)))
        else
          SizedBox(
            height: 255,
            child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 13),
                itemBuilder: (context, index) => PosterCard(
                    movie: items[index], onTap: () => onTap(items[index]))),
          ),
      ]);
}

class _YourReviewsCard extends StatelessWidget {
  const _YourReviewsCard({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GlassPanel(
        padding: const EdgeInsets.all(18),
        radius: 22,
        child: Row(children: [
          Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  color: FlickColors.lavender.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15)),
              child: const Icon(Icons.rate_review_rounded,
                  color: FlickColors.lavenderBright)),
          const SizedBox(width: 13),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                    count == 0
                        ? 'Your first verdict is waiting'
                        : 'Your taste, documented',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: FlickColors.text)),
                const SizedBox(height: 4),
                Text(
                    count == 0
                        ? 'Rate something you watched. Start your taste timeline.'
                        : '$count reviews synced with MongoDB Atlas.',
                    style:
                        const TextStyle(fontSize: 11, color: FlickColors.muted))
              ])),
          IconButton(
              onPressed: onTap,
              icon: const Icon(Icons.arrow_forward_rounded,
                  color: FlickColors.lavenderBright)),
        ]),
      );
}
