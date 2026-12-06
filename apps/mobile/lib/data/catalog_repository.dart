import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/movie_title.dart';
import '../models/title_identity.dart';
import 'provider_api_features.dart';
import 'provider_api_repository.dart';

const _env = String.fromEnvironment('FLICKRATE_API_URL',
    defaultValue: 'https://flickrate.onrender.com');
const apiBaseUrl = _env == '' ? 'https://flickrate.onrender.com' : _env;
const _requiresFirebaseAuth = 'requiresFirebaseAuth';
const _firebaseAuthRetry = 'firebaseAuthRetry';

typedef FirebaseIdTokenProvider = Future<String?> Function({
  required bool forceRefresh,
});

Future<String?> _currentFirebaseIdToken({required bool forceRefresh}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return null;
  return user.getIdToken(forceRefresh);
}

Dio createAuthenticatedDio({FirebaseIdTokenProvider? tokenProvider}) {
  final resolveToken = tokenProvider ?? _currentFirebaseIdToken;
  final dio = Dio(BaseOptions(
    baseUrl: apiBaseUrl,
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 8),
    headers: const {'Accept': 'application/json'},
  ));
  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) async {
      if (options.extra[_firebaseAuthRetry] == true) {
        return handler.next(options);
      }
      try {
        final token = await resolveToken(forceRefresh: false);
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        } else if (options.extra[_requiresFirebaseAuth] == true ||
            (tokenProvider == null &&
                FirebaseAuth.instance.currentUser != null)) {
          throw StateError('A Firebase ID token is required for this request.');
        }
        handler.next(options);
      } catch (error) {
        handler.reject(DioException(
          requestOptions: options,
          error: error,
          type: DioExceptionType.unknown,
        ));
      }
    },
    onError: (error, handler) async {
      final options = error.requestOptions;
      final hasBearerToken = options.headers['Authorization'] is String;
      if (error.response?.statusCode != 401 ||
          !hasBearerToken ||
          options.extra[_firebaseAuthRetry] == true) {
        return handler.next(error);
      }

      try {
        final refreshedToken = await resolveToken(forceRefresh: true);
        if (refreshedToken == null || refreshedToken.isEmpty) {
          return handler.next(error);
        }

        final retryOptions = options.copyWith(
          headers: {
            ...options.headers,
            'Authorization': 'Bearer $refreshedToken',
          },
          extra: {...options.extra, _firebaseAuthRetry: true},
        );
        final response = await dio.fetch<dynamic>(retryOptions);
        handler.resolve(response);
      } on DioException catch (retryError) {
        handler.next(retryError);
      } catch (refreshError) {
        handler.next(DioException(
          requestOptions: options,
          error: refreshError,
          type: DioExceptionType.unknown,
        ));
      }
    },
  ));
  return dio;
}

class CatalogRepository {
  CatalogRepository({
    Dio? dio,
    ProviderApiFeatureGate? featureGate,
  })  : _dio = dio ?? createAuthenticatedDio(),
        _featureGate = featureGate ?? ProviderApiFeatureGate.fromEnvironment() {
    _providerApi = ProviderApiRepository(
      dio: _dio,
      featureGate: _featureGate,
    );
  }

  final Dio _dio;
  final ProviderApiFeatureGate _featureGate;
  late final ProviderApiRepository _providerApi;

  Future<List<MovieTitle>> trending() async {
    if (_featureGate.catalogReadsEnabled) {
      final home = await _providerApi.getHome();
      final rails = home['rails'];
      if (rails is! Map<String, dynamic>) {
        throw const FormatException('Catalog home rails are malformed.');
      }
      return [
        ..._parseProviderRail(rails['trending_movies'], 'movie'),
        ..._parseProviderRail(rails['trending_tv'], 'tv'),
      ];
    }
    return _fetchLegacyList(
      '/api/v1/catalog/trending',
      expectedMediaType: 'movie',
    );
  }

  Future<List<MovieTitle>> _fetchLegacyList(
    String endpoint, {
    required String expectedMediaType,
    Map<String, dynamic>? params,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      endpoint,
      queryParameters: params,
    );
    final items = response.data?['results'];
    if (items is! List) {
      throw const FormatException('Legacy catalog results are malformed.');
    }
    return items.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Legacy catalog title is malformed.');
      }
      return MovieTitle.fromTmdb({
        ...item,
        'media_type': item['media_type'] ?? expectedMediaType,
      });
    }).toList();
  }

  Future<List<MovieTitle>> popularMovies({int page = 1}) =>
      _browse('movie', 'popular', page, '/api/v1/catalog/movies/popular');
  Future<List<MovieTitle>> nowPlayingMovies({int page = 1}) => _browse(
      'movie', 'now-playing', page, '/api/v1/catalog/movies/now-playing');
  Future<List<MovieTitle>> upcomingMovies({int page = 1}) =>
      _browse('movie', 'upcoming', page, '/api/v1/catalog/movies/upcoming');
  Future<List<MovieTitle>> topRatedMovies({int page = 1}) =>
      _browse('movie', 'top-rated', page, '/api/v1/catalog/movies/top-rated');
  Future<List<MovieTitle>> popularTv({int page = 1}) =>
      _browse('tv', 'popular', page, '/api/v1/catalog/tv/popular');
  Future<List<MovieTitle>> trendingTv({int page = 1}) =>
      _browse('tv', 'trending', page, '/api/v1/catalog/tv/trending');

  Future<List<MovieTitle>> _browse(
    String mediaType,
    String kind,
    int page,
    String legacyEndpoint,
  ) async {
    if (_featureGate.catalogReadsEnabled &&
        (kind == 'trending' || kind == 'popular')) {
      return _providerApi.browse(
        mediaType: mediaType,
        kind: kind,
        page: page,
      );
    }
    return _fetchLegacyList(
      legacyEndpoint,
      expectedMediaType: mediaType,
      params: {'page': page},
    );
  }

  Future<List<MovieTitle>> search(
    String query, {
    String? mediaType,
    int page = 1,
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) return [];
    if (_featureGate.catalogReadsEnabled) {
      final mediaTypes =
          mediaType == null ? const ['movie', 'tv'] : [mediaType];
      final results = await Future.wait(
        mediaTypes.map(
          (type) => _providerApi.search(
            clean,
            mediaType: type,
            page: page,
          ),
        ),
      );
      final byIdentity = <String, MovieTitle>{};
      for (final item in results.expand((value) => value)) {
        byIdentity.putIfAbsent(item.catalogKey, () => item);
      }
      return byIdentity.values.toList();
    }

    final legacy = await _fetchLegacyList(
      '/api/v1/catalog/search',
      expectedMediaType: mediaType ?? 'movie',
      params: {'q': clean, 'page': page},
    );
    return mediaType == null
        ? legacy
        : legacy.where((title) => title.mediaType == mediaType).toList();
  }

  Future<List<MovieTitle>> searchTv(String query, {int page = 1}) =>
      search(query, mediaType: 'tv', page: page);

  Future<Map<String, dynamic>> getHomeCatalog() async {
    if (_featureGate.catalogReadsEnabled) {
      return _providerApi.getHome();
    }
    final response =
        await _dio.get<Map<String, dynamic>>('/api/v1/catalog/home');
    final data = response.data;
    if (data == null) {
      throw const FormatException('Legacy catalog home is malformed.');
    }
    return data;
  }

  Future<Map<String, List<MovieTitle>>> getHomeRails() async {
    final data = await getHomeCatalog();
    final rails = data['rails'];
    if (rails is! Map<String, dynamic>) {
      throw const FormatException('Catalog rails are malformed.');
    }

    final result = <String, List<MovieTitle>>{};
    final source = data['source'] as String?;
    for (final entry in rails.entries) {
      result[entry.key] = _featureGate.catalogReadsEnabled
          ? _parseProviderRail(entry.value, _mediaTypeForRail(entry.key))
          : _parseLegacyRail(
              entry.value,
              _mediaTypeForRail(entry.key),
              source,
            );
    }
    return result;
  }

  Future<MovieTitle?> getHomeHero() async {
    final data = await getHomeCatalog();
    final hero = data['hero'];
    if (hero == null) return null;
    if (hero is! Map<String, dynamic>) {
      throw const FormatException('Catalog hero is malformed.');
    }
    if (hero.isEmpty) return null;
    if (_featureGate.catalogReadsEnabled) {
      return MovieTitle.fromProviderV2(hero);
    }
    return data['source'] == 'tmdb_fallback'
        ? MovieTitle.fromTmdb(hero)
        : MovieTitle.fromFrameXtv(hero);
  }

  Future<MovieTitle> getTitleDetails(MovieTitle title) async {
    final identity = title.identity;
    if (identity == null) return title;
    return getProviderTitleDetails(identity);
  }

  Future<MovieTitle> getProviderTitleDetails(TitleIdentity identity) async {
    if (!_featureGate.catalogReadsEnabled) {
      throw const ProviderApiFeatureDisabledException(
        'Provider-aware details are not enabled for this build.',
      );
    }
    return _providerApi.getDetails(identity);
  }

  Future<List<Map<String, dynamic>>> getTitleCommunityReviewsFor(
    MovieTitle title,
  ) async {
    if (title.identity != null) {
      if (!_featureGate.userReadsEnabled) {
        throw const ProviderApiFeatureDisabledException(
          'Provider-aware reviews are not enabled for this build.',
        );
      }
      return _providerApi.getTitleReviews(title.identity!);
    }
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/reviews/title/${title.id}',
    );
    final list = response.data?['reviews'];
    if (list is! List) {
      throw const FormatException('Community reviews are malformed.');
    }
    return list.whereType<Map<String, dynamic>>().toList();
  }

  List<MovieTitle> _parseProviderRail(Object? value, String mediaType) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Provider catalog rail is malformed.');
    }
    final results = value['results'];
    if (results is! List) {
      throw const FormatException(
          'Provider catalog rail results are malformed.');
    }
    return results.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Provider catalog title is malformed.');
      }
      final title = MovieTitle.fromProviderV2(item);
      if (title.mediaType != mediaType) {
        throw const FormatException('Provider catalog media type mismatched.');
      }
      return title;
    }).toList();
  }

  List<MovieTitle> _parseLegacyRail(
    Object? value,
    String mediaType,
    String? source,
  ) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Legacy catalog rail is malformed.');
    }
    final results = value['results'];
    if (results is! List) {
      throw const FormatException('Legacy catalog rail results are malformed.');
    }
    return results.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Legacy catalog title is malformed.');
      }
      return source == 'tmdb_fallback'
          ? MovieTitle.fromTmdb({
              ...item,
              'media_type': mediaType,
            })
          : MovieTitle.fromFrameXtv({
              ...item,
              'media_type': item['media_type'] ?? mediaType,
              'type': item['type'] ?? mediaType,
            });
    }).toList();
  }

  String _mediaTypeForRail(String key) =>
      key.endsWith('_tv') || key == 'trending_tv' ? 'tv' : 'movie';
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepository(
    featureGate: ref.watch(providerApiFeatureGateProvider),
  );
});
final popularMoviesProvider = FutureProvider<List<MovieTitle>>(
    (ref) => ref.watch(catalogRepositoryProvider).popularMovies());
final nowPlayingMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return ref.watch(catalogRepositoryProvider).nowPlayingMovies();
});
final upcomingMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return ref.watch(catalogRepositoryProvider).upcomingMovies();
});
final topRatedMoviesProvider = FutureProvider<List<MovieTitle>>((ref) {
  return ref.watch(catalogRepositoryProvider).topRatedMovies();
});
final popularTvProvider = FutureProvider<List<MovieTitle>>((ref) {
  return ref.watch(catalogRepositoryProvider).popularTv();
});
final trendingTvProvider = FutureProvider<List<MovieTitle>>((ref) {
  return ref.watch(catalogRepositoryProvider).trendingTv();
});
final homeCatalogProvider = FutureProvider<Map<String, dynamic>?>((ref) {
  return ref.watch(catalogRepositoryProvider).getHomeCatalog();
});
final homeRailsProvider = FutureProvider<Map<String, List<MovieTitle>>>((ref) {
  return ref.watch(catalogRepositoryProvider).getHomeRails();
});
final homeHeroProvider = FutureProvider<MovieTitle?>((ref) {
  return ref.watch(catalogRepositoryProvider).getHomeHero();
});
