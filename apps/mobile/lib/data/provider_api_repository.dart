import 'package:dio/dio.dart';

import '../models/movie_title.dart';
import '../models/provider_user_data.dart';
import '../models/review.dart';
import '../models/title_identity.dart';
import 'provider_api_features.dart';

class ProviderApiFeatureDisabledException implements Exception {
  const ProviderApiFeatureDisabledException(this.message);

  final String message;

  @override
  String toString() => message;
}

String providerApiErrorMessage(Object error) {
  if (error is ProviderApiFeatureDisabledException) return error.message;
  if (error is StateError) {
    if (error.message.toString().contains('account changed')) {
      return 'Your account changed while the request was in progress. Try again.';
    }
    return 'Sign in to your FlickRate account to continue.';
  }
  if (error is FormatException) {
    return 'The server returned invalid title data. Please refresh and try again.';
  }
  if (error is DioException) {
    final statusCode = error.response?.statusCode;
    switch (statusCode) {
      case 400:
        return 'The request was not valid. Check the title details and try again.';
      case 401:
        return 'Your sign-in has expired. Sign in again to continue.';
      case 404:
        return 'This title or saved item is no longer available.';
      case 409:
        return 'This title has conflicting provider identity data and cannot be changed safely.';
      case 422:
        return 'The server could not validate this title identity.';
    }
    if (statusCode != null && statusCode >= 500) {
      return 'The service is temporarily unavailable. Please try again later.';
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return 'Could not reach FlickRate. Check your connection and try again.';
    }
  }
  return 'The request could not be completed. Please try again.';
}

class ProviderApiRepository {
  ProviderApiRepository({
    required Dio dio,
    required ProviderApiFeatureGate featureGate,
  })  : _dio = dio,
        _featureGate = featureGate;

  final Dio _dio;
  final ProviderApiFeatureGate _featureGate;

  static final _authOptions =
      Options(extra: const {'requiresFirebaseAuth': true});

  Future<Map<String, dynamic>> getHome() async {
    final response =
        await _dio.get<Map<String, dynamic>>('/api/v2/catalog/home');
    return _requireMap(response.data, 'Catalog home');
  }

  Future<List<MovieTitle>> search(
    String query, {
    required String mediaType,
    int page = 1,
  }) async {
    _validatePage(page);
    if (mediaType != 'movie' && mediaType != 'tv') {
      throw const FormatException('Unsupported catalogue media type.');
    }
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/catalog/${mediaType == 'movie' ? 'movies' : 'tv'}/search',
      queryParameters: {'q': query, 'page': page},
    );
    return _parsePage(response.data, mediaType).results;
  }

  Future<List<MovieTitle>> browse({
    required String mediaType,
    required String kind,
    int page = 1,
  }) async {
    _validatePage(page);
    if ((mediaType != 'movie' && mediaType != 'tv') ||
        (kind != 'trending' && kind != 'popular')) {
      throw const FormatException('Unsupported catalogue browse request.');
    }
    final segment = mediaType == 'movie' ? 'movies' : 'tv';
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/catalog/$segment/$kind',
      queryParameters: {'page': page},
    );
    return _parsePage(response.data, mediaType).results;
  }

  Future<MovieTitle> getDetails(TitleIdentity identity) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/catalog/details',
      queryParameters: {'identity': identity.serialized},
    );
    final data = _requireMap(response.data, 'Title details');
    return MovieTitle.fromProviderV2Details(data);
  }

  Future<String> registerIdentity(TitleIdentity identity) async {
    _requireFeature(
      _featureGate.identityRegistrationEnabled,
      'Provider identity registration is disabled until database/index readiness is confirmed.',
    );
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v2/catalog/identities',
      data: {'identity': identity.toJson()},
      options: _authOptions,
    );
    final canonicalTitleId = response.data?['canonicalTitleId'];
    if (canonicalTitleId is! String || canonicalTitleId.isEmpty) {
      throw const FormatException('Identity registration response is invalid.');
    }
    return canonicalTitleId;
  }

  Future<List<ProviderWatchlistItem>> getMyWatchlist() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/watchlist/me',
      options: _authOptions,
    );
    return _parseRecords(response.data, 'items')
        .map(ProviderWatchlistItem.fromJson)
        .toList();
  }

  Future<ProviderWatchlistItem> addWatchlistItem(
    TitleIdentity identity,
  ) async {
    _requireUserWrites();
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v2/watchlist',
      data: {'identity': identity.toJson()},
      options: _authOptions,
    );
    return ProviderWatchlistItem.fromJson(
      _requireMap(response.data?['item'], 'Watchlist item'),
    );
  }

  Future<void> removeWatchlistItem(TitleIdentity identity) async {
    _requireUserWrites();
    await _dio.delete<Map<String, dynamic>>(
      '/api/v2/watchlist/item',
      queryParameters: {'identity': identity.serialized},
      options: _authOptions,
    );
  }

  Future<List<ProviderUserReview>> getMyReviews() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/reviews/me',
      options: _authOptions,
    );
    return _parseRecords(response.data, 'reviews')
        .map(ProviderUserReview.fromJson)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getTitleReviews(
    TitleIdentity identity,
  ) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/reviews/title',
      queryParameters: {'identity': identity.serialized},
    );
    return _parseRecords(response.data, 'reviews');
  }

  Future<ProviderUserReview> upsertReview({
    required TitleIdentity identity,
    required ReviewVerdict verdict,
    required double rating,
    required String body,
    required bool containsSpoilers,
  }) async {
    _requireUserWrites();
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v2/reviews',
      data: {
        'identity': identity.toJson(),
        'verdict': verdict.code,
        'rating': rating,
        'body': body,
        'containsSpoilers': containsSpoilers,
      },
      options: _authOptions,
    );
    return ProviderUserReview.fromJson(
      _requireMap(response.data?['review'], 'Review'),
    );
  }

  Future<void> deleteReview(TitleIdentity identity) async {
    _requireUserWrites();
    await _dio.delete<Map<String, dynamic>>(
      '/api/v2/reviews/title',
      queryParameters: {'identity': identity.serialized},
      options: _authOptions,
    );
  }

  Future<List<ProviderCustomList>> getMyLists() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v2/lists/me',
      options: _authOptions,
    );
    return _parseRecords(response.data, 'lists')
        .map(ProviderCustomList.fromJson)
        .toList();
  }

  Future<ProviderCustomList> upsertList(ProviderCustomList list) async {
    _requireUserWrites();
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v2/lists',
      data: list.toJson(),
      options: _authOptions,
    );
    return ProviderCustomList.fromJson(
      _requireMap(response.data?['list'], 'Custom list'),
    );
  }

  Future<void> deleteList(String id) async {
    _requireUserWrites();
    await _dio.delete<Map<String, dynamic>>(
      '/api/v2/lists/${Uri.encodeComponent(id)}',
      options: _authOptions,
    );
  }

  void _requireUserWrites() {
    _requireFeature(
        _featureGate.userWritesEnabled, _featureGate.userWriteStatus);
  }

  void _requireFeature(bool enabled, String message) {
    if (!enabled) throw ProviderApiFeatureDisabledException(message);
  }

  void _validatePage(int page) {
    if (page < 1 || page > 500) {
      throw const FormatException('Page must be between 1 and 500.');
    }
  }

  ProviderCatalogPage _parsePage(
    Map<String, dynamic>? data,
    String expectedMediaType,
  ) {
    final response = _requireMap(data, 'Catalog page');
    final results = response['results'];
    if (results is! List) {
      throw const FormatException('Catalog results are malformed.');
    }
    final titles = <MovieTitle>[];
    for (final item in results) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Catalog title is malformed.');
      }
      final title = MovieTitle.fromProviderV2(item);
      if (title.mediaType != expectedMediaType) {
        throw const FormatException(
            'Catalog result media type is inconsistent.');
      }
      titles.add(title);
    }
    return ProviderCatalogPage(
      source: response['source'] as String? ?? '',
      page: (response['page'] as num?)?.toInt() ?? 1,
      totalPages: (response['totalPages'] as num?)?.toInt() ?? 1,
      totalResults:
          (response['totalResults'] as num?)?.toInt() ?? titles.length,
      results: titles,
    );
  }

  List<Map<String, dynamic>> _parseRecords(
    Map<String, dynamic>? data,
    String key,
  ) {
    final response = _requireMap(data, 'Provider account data');
    final values = response[key];
    if (values is! List) {
      throw FormatException('Provider response field "$key" is malformed.');
    }
    return values.map((value) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Provider account record is malformed.');
      }
      return value;
    }).toList();
  }

  Map<String, dynamic> _requireMap(Object? value, String label) {
    if (value is! Map<String, dynamic>) {
      throw FormatException('$label response is malformed.');
    }
    return value;
  }
}

class ProviderCatalogPage {
  const ProviderCatalogPage({
    required this.source,
    required this.page,
    required this.totalPages,
    required this.totalResults,
    required this.results,
  });

  final String source;
  final int page;
  final int totalPages;
  final int totalResults;
  final List<MovieTitle> results;
}
