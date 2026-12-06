import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/movie_title.dart';
import 'sample_titles.dart';

const _env = String.fromEnvironment('FLICKRATE_API_URL',
    defaultValue: 'http://localhost:4000');
const apiBaseUrl = _env == '' ? 'http://localhost:4000' : _env;

Dio createAuthenticatedDio() {
  final dio = Dio(BaseOptions(
    baseUrl: apiBaseUrl,
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 8),
    headers: const {'Accept': 'application/json'},
  ));
  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) async {
      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          final token = await user.getIdToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
        }
      } catch (_) {}
      return handler.next(options);
    },
  ));
  return dio;
}

class CatalogRepository {
  CatalogRepository() : _dio = createAuthenticatedDio();

  final Dio _dio;

  Future<List<MovieTitle>> trending() async {
    if (apiBaseUrl.isEmpty) return sampleTitles;
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/api/v1/catalog/trending');
      final items = response.data?['results'] as List<dynamic>? ?? const [];
      final remote = items
          .whereType<Map<String, dynamic>>()
          .map(MovieTitle.fromTmdb)
          .where((movie) => movie.id > 0 && movie.posterPath != null)
          .toList();
      return remote.isEmpty ? sampleTitles : _merge(sampleTitles, remote);
    } on DioException {
      return sampleTitles;
    } catch (_) {
      return sampleTitles;
    }
  }

  Future<List<MovieTitle>> _fetchList(String endpoint,
      [Map<String, dynamic>? params]) async {
    if (apiBaseUrl.isEmpty) return sampleTitles;
    try {
      final response = await _dio.get<Map<String, dynamic>>(endpoint,
          queryParameters: params);
      final items = response.data?['results'] as List<dynamic>? ?? const [];
      final remote = items
          .whereType<Map<String, dynamic>>()
          .map(MovieTitle.fromTmdb)
          .where((movie) => movie.id > 0)
          .toList();
      return remote.isEmpty ? sampleTitles : remote;
    } catch (_) {
      return sampleTitles;
    }
  }

  Future<List<MovieTitle>> popularMovies({int page = 1}) =>
      _fetchList('/api/v1/catalog/movies/popular', {'page': page});
  Future<List<MovieTitle>> nowPlayingMovies({int page = 1}) =>
      _fetchList('/api/v1/catalog/movies/now-playing', {'page': page});
  Future<List<MovieTitle>> upcomingMovies({int page = 1}) =>
      _fetchList('/api/v1/catalog/movies/upcoming', {'page': page});
  Future<List<MovieTitle>> topRatedMovies({int page = 1}) =>
      _fetchList('/api/v1/catalog/movies/top-rated', {'page': page});
  Future<List<MovieTitle>> popularTv({int page = 1}) =>
      _fetchList('/api/v1/catalog/tv/popular', {'page': page});
  Future<List<MovieTitle>> trendingTv({int page = 1}) =>
      _fetchList('/api/v1/catalog/tv/trending', {'page': page});
  Future<List<MovieTitle>> searchTv(String query, {int page = 1}) =>
      _fetchList('/api/v1/catalog/tv/search', {'q': query, 'page': page});

  Future<Map<String, dynamic>?> getTitleDetails(
      String mediaType, int id) async {
    if (apiBaseUrl.isEmpty) return null;
    try {
      final response = await _dio
          .get<Map<String, dynamic>>('/api/v1/catalog/$mediaType/$id');
      return response.data;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getHomeCatalog() async {
    if (apiBaseUrl.isEmpty) return null;
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/api/v1/catalog/home');
      return response.data;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getTitleCommunityReviews(
      int titleId) async {
    if (apiBaseUrl.isEmpty) return [];
    try {
      final response = await _dio
          .get<Map<String, dynamic>>('/api/v1/reviews/title/$titleId');
      final list = response.data?['reviews'] as List<dynamic>? ?? [];
      return list.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, List<MovieTitle>>> getHomeRails() async {
    if (apiBaseUrl.isEmpty) return {};
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/api/v1/catalog/home');
      final data = response.data;
      if (data == null || data['success'] != true) return {};

      final rails = data['rails'] as Map<String, dynamic>? ?? {};
      final map = <String, List<MovieTitle>>{};

      for (final entry in rails.entries) {
        final railData = entry.value as Map<String, dynamic>?;
        final results = railData?['results'] as List<dynamic>? ?? const [];
        final titles = results
            .whereType<Map<String, dynamic>>()
            .map(MovieTitle.fromFrameXtv)
            .where((m) => m.id > 0)
            .toList();
        map[entry.key] = titles;
      }
      return map;
    } catch (_) {
      return {};
    }
  }

  Future<MovieTitle?> getHomeHero() async {
    if (apiBaseUrl.isEmpty) return null;
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/api/v1/catalog/home');
      final data = response.data;
      final hero = data?['hero'] as Map<String, dynamic>?;
      if (hero == null) return null;
      return MovieTitle.fromFrameXtv(hero);
    } catch (_) {
      return null;
    }
  }

  Future<List<MovieTitle>> search(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return sampleTitles;
    if (apiBaseUrl.isNotEmpty) {
      try {
        final response = await _dio.get<Map<String, dynamic>>(
          '/api/v1/catalog/search',
          queryParameters: {'q': clean},
        );
        final items = response.data?['results'] as List<dynamic>? ?? const [];
        final remote = items
            .whereType<Map<String, dynamic>>()
            .map(MovieTitle.fromTmdb)
            .where((movie) => movie.id > 0)
            .toList();
        if (remote.isNotEmpty) return _merge(sampleTitles, remote);
      } on DioException {
        // Keep the bundled catalogue available when the backend is unreachable.
      } catch (_) {
        // A malformed response must not break local catalogue search.
      }
    }
    final lower = clean.toLowerCase();
    return sampleTitles
        .where(
          (movie) =>
              movie.title.toLowerCase().contains(lower) ||
              movie.genres
                  .any((genre) => genre.toLowerCase().contains(lower)) ||
              movie.overview.toLowerCase().contains(lower),
        )
        .toList();
  }

  List<MovieTitle> _merge(List<MovieTitle> fallback, List<MovieTitle> remote) {
    final byId = <int, MovieTitle>{};
    // Preserve provider order so live trending titles lead the fallback catalogue.
    for (final movie in remote) {
      byId[movie.id] = movie;
    }
    for (final movie in fallback) {
      byId.putIfAbsent(movie.id, () => movie);
    }
    return byId.values.toList();
  }
}

final popularMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().popularMovies();
});
final nowPlayingMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().nowPlayingMovies();
});
final upcomingMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().upcomingMovies();
});
final topRatedMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().topRatedMovies();
});
final popularTvProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().popularTv();
});
final trendingTvProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().trendingTv();
});
final homeCatalogProvider = FutureProvider<Map<String, dynamic>?>((ref) {
  return CatalogRepository().getHomeCatalog();
});
final homeRailsProvider = FutureProvider<Map<String, List<MovieTitle>>>((ref) {
  return CatalogRepository().getHomeRails();
});
final homeHeroProvider = FutureProvider<MovieTitle?>((ref) {
  return CatalogRepository().getHomeHero();
});
