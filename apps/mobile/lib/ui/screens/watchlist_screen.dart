import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_repository.dart';
import '../../data/provider_api_repository.dart';
import '../../models/movie_title.dart';
import '../../models/provider_user_data.dart';
import '../../state/app_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/flick_image.dart';
import 'title_detail_screen.dart';

class WatchlistScreen extends ConsumerWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final catalogState = ref.watch(catalogProvider);
    final catalog = catalogState.value ?? const <MovieTitle>[];
    final movies = catalog
        .where((movie) =>
            movie.identity == null && state.watchlistIds.contains(movie.id))
        .toList();
    final providerItems = state.providerWatchlist.values.toList();
    final hasSavedIds =
        state.watchlistIds.isNotEmpty || providerItems.isNotEmpty;
    final isResolvingLegacyItems = catalogState.isLoading &&
        movies.isEmpty &&
        state.watchlistIds.isNotEmpty;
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
                      Text('SAVED FOR LATER',
                          style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w900,
                              color: FlickColors.lavenderBright
                                  .withValues(alpha: 0.9))),
                      const SizedBox(height: 8),
                      Text('Your lists.',
                          style: Theme.of(context).textTheme.headlineLarge),
                      const SizedBox(height: 8),
                      Text(
                          '${movies.length + providerItems.length} title${movies.length + providerItems.length == 1 ? '' : 's'} waiting for you.',
                          style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 22),
                      GlassPanel(
                          padding: const EdgeInsets.all(15),
                          child: Row(children: [
                            const Icon(Icons.bookmark_added_rounded,
                                color: FlickColors.mint, size: 20),
                            const SizedBox(width: 10),
                            const Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text('The “someday” list',
                                      style: TextStyle(
                                          color: FlickColors.text,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12)),
                                  SizedBox(height: 3),
                                  Text(
                                      'Every title you save syncs with MongoDB Atlas.',
                                      style: TextStyle(
                                          color: FlickColors.muted,
                                          fontSize: 10))
                                ])),
                            Text(
                                (movies.length + providerItems.length)
                                    .toString()
                                    .padLeft(2, '0'),
                                style: const TextStyle(
                                    color: FlickColors.lavenderBright,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 20)),
                          ])),
                    ]))),
            isResolvingLegacyItems
                ? const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: FlickColors.lavender,
                      ),
                    ),
                  )
                : catalogState.hasError &&
                        movies.isEmpty &&
                        state.watchlistIds.isNotEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: GlassPanel(
                              child: Text(
                                providerApiErrorMessage(catalogState.error!),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: FlickColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    : !hasSavedIds
                        ? SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                                child: Padding(
                                    padding: const EdgeInsets.all(25),
                                    child: GlassPanel(
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                          Container(
                                              width: 64,
                                              height: 64,
                                              decoration: BoxDecoration(
                                                  color: FlickColors.lavender
                                                      .withValues(alpha: 0.12),
                                                  shape: BoxShape.circle),
                                              child: const Icon(
                                                  Icons.bookmark_border_rounded,
                                                  size: 30,
                                                  color: FlickColors
                                                      .lavenderBright)),
                                          const SizedBox(height: 15),
                                          const Text('Nothing saved. Yet.',
                                              style: TextStyle(
                                                  color: FlickColors.text,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 17)),
                                          const SizedBox(height: 7),
                                          const Text(
                                              'When a title catches your eye, tap the bookmark and keep it here for later.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                  color: FlickColors.muted,
                                                  fontSize: 12,
                                                  height: 1.5)),
                                        ])))))
                        : SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
                            sliver: SliverList.separated(
                              itemCount: movies.length + providerItems.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) => index <
                                      movies.length
                                  ? _WatchlistTile(movie: movies[index])
                                  : _ProviderWatchlistTile(
                                      item:
                                          providerItems[index - movies.length],
                                    ),
                            )),
          ])),
    );
  }
}

class _WatchlistTile extends ConsumerWidget {
  const _WatchlistTile({required this.movie});
  final MovieTitle movie;
  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassPanel(
      padding: const EdgeInsets.all(10),
      radius: 18,
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 67,
            height: 96,
            child: FlickImage(imageUrl: movie.posterUrl),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(movie.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: FlickColors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 13)),
          const SizedBox(height: 5),
          Text('${movie.releaseYear}  ·  ${movie.mediaLabel}',
              style: const TextStyle(
                  color: FlickColors.muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7)),
          const SizedBox(height: 6),
          Text(movie.genres.take(2).join('  /  '),
              style: const TextStyle(
                  color: FlickColors.lavenderBright, fontSize: 10)),
          const SizedBox(height: 9),
          InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => TitleDetailScreen(movie: movie))),
              child: const Row(children: [
                Text('Open title',
                    style: TextStyle(
                        color: FlickColors.text,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
                SizedBox(width: 5),
                Icon(Icons.arrow_forward_rounded,
                    color: FlickColors.lavenderBright, size: 13)
              ])),
        ])),
        IconButton(
            tooltip: 'Remove from watchlist',
            onPressed: () async {
              try {
                if (movie.identity == null) {
                  await ref
                      .read(appControllerProvider.notifier)
                      .toggleWatchlist(movie.id);
                } else {
                  await ref
                      .read(appControllerProvider.notifier)
                      .toggleProviderWatchlist(movie);
                }
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(providerApiErrorMessage(error)),
                ));
              }
            },
            icon: const Icon(Icons.bookmark_remove_outlined,
                color: FlickColors.muted)),
      ]));
}

class _ProviderWatchlistTile extends ConsumerStatefulWidget {
  const _ProviderWatchlistTile({required this.item});

  final ProviderWatchlistItem item;

  @override
  ConsumerState<_ProviderWatchlistTile> createState() =>
      _ProviderWatchlistTileState();
}

class _ProviderWatchlistTileState
    extends ConsumerState<_ProviderWatchlistTile> {
  late Future<MovieTitle> _details;

  @override
  void initState() {
    super.initState();
    _details = ref
        .read(catalogRepositoryProvider)
        .getProviderTitleDetails(widget.item.identity);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<MovieTitle>(
        future: _details,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            return _WatchlistTile(movie: snapshot.data!);
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const GlassPanel(
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: FlickColors.lavender,
                ),
              ),
            );
          }
          return GlassPanel(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    providerApiErrorMessage(snapshot.error!),
                    style: const TextStyle(
                      color: FlickColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove saved title',
                  onPressed: () async {
                    try {
                      await ref
                          .read(appControllerProvider.notifier)
                          .removeProviderWatchlist(widget.item.identity);
                    } catch (error) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(providerApiErrorMessage(error)),
                      ));
                    }
                  },
                  icon: const Icon(
                    Icons.bookmark_remove_outlined,
                    color: FlickColors.muted,
                  ),
                ),
              ],
            ),
          );
        },
      );
}
