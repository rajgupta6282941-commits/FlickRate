import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sample_titles.dart';
import '../../models/movie_title.dart';
import '../../state/app_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import 'title_detail_screen.dart';

class WatchlistScreen extends ConsumerWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final catalog = ref.watch(catalogProvider).value ?? sampleTitles;
    final movies = catalog
        .where((movie) => state.watchlistIds.contains(movie.id))
        .toList();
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
                          '${movies.length} title${movies.length == 1 ? '' : 's'} waiting for you.',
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
                                      'Every title you save stays on this device.',
                                      style: TextStyle(
                                          color: FlickColors.muted,
                                          fontSize: 10))
                                ])),
                            Text('${movies.length.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                    color: FlickColors.lavenderBright,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 20)),
                          ])),
                    ]))),
            movies.isEmpty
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
                                          color: FlickColors.lavenderBright)),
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
                      itemCount: movies.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _WatchlistTile(movie: movies[index]),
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
                child: movie.posterUrl.isEmpty
                    ? const ColoredBox(
                        color: FlickColors.surface2,
                        child:
                            Icon(Icons.movie_rounded, color: FlickColors.muted))
                    : CachedNetworkImage(
                        imageUrl: movie.posterUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const ColoredBox(
                            color: FlickColors.surface2,
                            child: Icon(Icons.movie_rounded,
                                color: FlickColors.muted))))),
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
            onPressed: () => ref
                .read(appControllerProvider.notifier)
                .toggleWatchlist(movie.id),
            icon: const Icon(Icons.bookmark_remove_outlined,
                color: FlickColors.muted)),
      ]));
}
