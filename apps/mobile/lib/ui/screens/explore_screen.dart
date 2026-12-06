import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_repository.dart';
import '../../data/provider_api_repository.dart';
import '../../models/movie_title.dart';
import '../../state/app_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/poster_card.dart';
import 'title_detail_screen.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _filter = 'All';
  List<MovieTitle>? _remoteResults;
  bool _searching = false;
  String? _searchError;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {
      _query = value.trim();
      _remoteResults = null;
      _searchError = null;
      _searching = value.trim().isNotEmpty;
    });
    _debounce?.cancel();
    if (value.trim().isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 380), () async {
      try {
        final results = await ref.read(catalogRepositoryProvider).search(value);
        if (!mounted) return;
        setState(() => _remoteResults = results);
      } catch (error) {
        if (!mounted) return;
        setState(() => _searchError = providerApiErrorMessage(error));
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  bool _matchesFilter(MovieTitle movie) => switch (_filter) {
        'Movies' => movie.mediaType == 'movie',
        'Series' => movie.mediaType == 'tv',
        'India' => movie.isIndian ||
            movie.originalLanguage == 'hi' ||
            movie.originalLanguage == 'te',
        'Anime' => movie.originalLanguage == 'ja' ||
            movie.genres
                .any((genre) => genre.toLowerCase().contains('animation')),
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final base =
        _query.isNotEmpty ? (_remoteResults ?? []) : (catalog.value ?? []);
    final filtered = base.where((movie) => _matchesFilter(movie)).toList();
    final loading = _query.isNotEmpty
        ? _searching && _remoteResults == null && _searchError == null
        : catalog.isLoading && catalog.value == null;
    final error = _query.isNotEmpty
        ? _searchError
        : catalog.hasError && catalog.value == null
            ? providerApiErrorMessage(catalog.error!)
            : null;
    final width = MediaQuery.sizeOf(context).width;
    final columns = width > 900
        ? 6
        : width > 650
            ? 5
            : 3;

    return AmbientBackground(
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(slivers: [
          SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              sliver: SliverToBoxAdapter(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('THE WHOLE WATCHLIST',
                        style: TextStyle(
                            fontSize: 9,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w900,
                            color: FlickColors.lavenderBright
                                .withValues(alpha: 0.9))),
                    const SizedBox(height: 8),
                    Text('Explore.',
                        style: Theme.of(context).textTheme.headlineLarge),
                    const SizedBox(height: 8),
                    Text('Find the story you didn’t know you needed.',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search movies, series, anime…',
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: FlickColors.lavenderBright),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                },
                                icon: const Icon(Icons.close_rounded))
                            : const Icon(Icons.tune_rounded,
                                color: FlickColors.muted),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                        height: 39,
                        child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final filter in [
                                'All',
                                'Movies',
                                'Series',
                                'India',
                                'Anime'
                              ])
                                Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(filter),
                                      selected: _filter == filter,
                                      onSelected: (_) =>
                                          setState(() => _filter = filter),
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.045),
                                      selectedColor: FlickColors.lavender
                                          .withValues(alpha: 0.2),
                                      side: BorderSide(
                                          color: _filter == filter
                                              ? FlickColors.lavender
                                                  .withValues(alpha: 0.55)
                                              : FlickColors.line),
                                      labelStyle: TextStyle(
                                          color: _filter == filter
                                              ? FlickColors.text
                                              : FlickColors.muted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(30)),
                                    )),
                            ])),
                    const SizedBox(height: 20),
                    Row(children: [
                      Text(
                          _query.isEmpty
                              ? 'Curated for your next binge'
                              : 'Search results',
                          style: const TextStyle(
                              color: FlickColors.text,
                              fontWeight: FontWeight.w800,
                              fontSize: 14)),
                      const Spacer(),
                      if (_searching)
                        const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: FlickColors.lavender))
                      else
                        Text('${filtered.length} titles',
                            style: const TextStyle(
                                color: FlickColors.muted, fontSize: 10))
                    ]),
                  ]))),
          loading
              ? const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: FlickColors.lavender,
                    ),
                  ),
                )
              : error != null
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: GlassPanel(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  error,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: FlickColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: () {
                                    if (_query.isEmpty) {
                                      ref.invalidate(catalogProvider);
                                    } else {
                                      _onSearchChanged(_query);
                                    }
                                  },
                                  child: const Text('Try again'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : filtered.isEmpty
                      ? const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                              child: Padding(
                                  padding: EdgeInsets.all(28),
                                  child: GlassPanel(
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                        Icon(Icons.search_off_rounded,
                                            size: 34,
                                            color: FlickColors.lavender),
                                        SizedBox(height: 12),
                                        Text('No titles found',
                                            style: TextStyle(
                                                color: FlickColors.text,
                                                fontWeight: FontWeight.w800)),
                                        SizedBox(height: 6),
                                        Text(
                                            'Try another title, genre or keyword.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                color: FlickColors.muted,
                                                fontSize: 12))
                                      ])))))
                      : SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
                          sliver: SliverGrid(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 16,
                                    childAspectRatio: 0.58),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => PosterCard(
                                movie: filtered[index],
                                width: double.infinity,
                                onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                        builder: (_) => TitleDetailScreen(
                                            movie: filtered[index]))),
                              ),
                              childCount: filtered.length,
                            ),
                          ),
                        ),
        ]),
      ),
    );
  }
}
