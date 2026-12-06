import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flickrate_mobile/data/catalog_repository.dart';
import 'package:flickrate_mobile/data/provider_api_features.dart';
import 'package:flickrate_mobile/data/provider_api_repository.dart';
import 'package:flickrate_mobile/models/provider_user_data.dart';
import 'package:flickrate_mobile/models/review.dart';
import 'package:flickrate_mobile/models/title_identity.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordingAdapter implements HttpClientAdapter {
  RecordingAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(Object body, {int statusCode = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

const v2ReadsEnabled = ProviderApiFeatureGate(
  catalogReadsConfigured: true,
  userReadsConfigured: true,
  identityRegistrationConfigured: false,
  userWritesConfigured: false,
  releaseMode: true,
);

const providerTitle = {
  'id': '00123',
  'identity': {
    'provider': 'framextv',
    'providerId': '00123',
    'providerIdType': 'string',
    'mediaType': 'tv',
  },
  'title': 'Provider Series',
  'overview': 'A provider-specific TV title.',
  'releaseDate': '2024-01-02',
  'posterPath': '/poster.jpg',
  'backdropPath': null,
  'rating': 8.2,
  'genres': ['Drama'],
  'mediaType': 'tv',
};

Map<String, dynamic> catalogPage(Map<String, dynamic> title) => {
      'source': 'framextv',
      'page': 1,
      'totalPages': 1,
      'totalResults': 1,
      'results': [title],
    };

void main() {
  test('V2 search preserves provider identity and media type', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    final adapter =
        RecordingAdapter((_) => jsonResponse(catalogPage(providerTitle)));
    dio.httpClientAdapter = adapter;
    final repository = ProviderApiRepository(
      dio: dio,
      featureGate: v2ReadsEnabled,
    );

    final results = await repository.search(
      'series',
      mediaType: 'tv',
    );

    expect(results, hasLength(1));
    expect(results.single.identity?.provider, 'framextv');
    expect(results.single.identity?.providerId, '00123');
    expect(results.single.identity?.providerIdType, 'string');
    expect(results.single.mediaType, 'tv');
    expect(adapter.requests.single.path, '/api/v2/catalog/tv/search');
    expect(adapter.requests.single.queryParameters, {'q': 'series', 'page': 1});
  });

  test('V2 detail query serializes the full provider identity', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    final adapter = RecordingAdapter((_) => jsonResponse({
          'identity': providerTitle['identity'],
          'details': providerTitle,
          'source': 'framextv',
        }));
    dio.httpClientAdapter = adapter;
    final repository = ProviderApiRepository(
      dio: dio,
      featureGate: v2ReadsEnabled,
    );
    final identity = TitleIdentity.fromJson(providerTitle['identity']);

    final result = await repository.getDetails(identity);

    expect(result.identity, identity);
    expect(adapter.requests.single.path, '/api/v2/catalog/details');
    expect(
      adapter.requests.single.queryParameters['identity'],
      identity.serialized,
    );
  });

  test('malformed provider responses fail instead of returning empty data',
      () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    dio.httpClientAdapter = RecordingAdapter((_) => jsonResponse({
          'results': [
            {'title': 'missing identity'}
          ],
        }));
    final repository = ProviderApiRepository(
      dio: dio,
      featureGate: v2ReadsEnabled,
    );

    await expectLater(
      repository.search('title', mediaType: 'movie'),
      throwsFormatException,
    );
  });

  test('V2 writes remain disabled in release even when configured', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    final adapter = RecordingAdapter((_) => jsonResponse({}));
    dio.httpClientAdapter = adapter;
    final repository = ProviderApiRepository(
      dio: dio,
      featureGate: const ProviderApiFeatureGate(
        catalogReadsConfigured: true,
        userReadsConfigured: true,
        identityRegistrationConfigured: true,
        userWritesConfigured: true,
        releaseMode: true,
      ),
    );
    final identity = TitleIdentity.fromJson(providerTitle['identity']);

    await expectLater(
      repository.addWatchlistItem(identity),
      throwsA(isA<ProviderApiFeatureDisabledException>()),
    );
    await expectLater(
      repository.registerIdentity(identity),
      throwsA(isA<ProviderApiFeatureDisabledException>()),
    );
    expect(adapter.requests, isEmpty);
  });

  test('V1 popular browsing remains available when V2 reads are disabled',
      () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    final adapter = RecordingAdapter((_) => jsonResponse({
          'results': [
            {
              'id': 42,
              'title': 'Legacy Movie',
              'release_date': '2020-01-01',
            }
          ],
        }));
    dio.httpClientAdapter = adapter;
    final repository = CatalogRepository(
      dio: dio,
      featureGate: const ProviderApiFeatureGate(
        catalogReadsConfigured: false,
        userReadsConfigured: false,
        identityRegistrationConfigured: false,
        userWritesConfigured: false,
        releaseMode: true,
      ),
    );

    final results = await repository.popularMovies();

    expect(results.single.id, 42);
    expect(results.single.title, 'Legacy Movie');
    expect(adapter.requests.single.path, '/api/v1/catalog/movies/popular');
  });

  test('V2 provider mutations succeed when user writes are enabled', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    final adapter = RecordingAdapter((options) {
      if (options.path == '/api/v2/watchlist') {
        return jsonResponse({
          'item': {
            'canonicalTitleId': 'canon-1',
            'identity': providerTitle['identity'],
            'addedAt': '2026-01-01T00:00:00.000Z',
          }
        });
      }
      if (options.path == '/api/v2/reviews') {
        return jsonResponse({
          'review': {
            'canonicalTitleId': 'canon-1',
            'identity': providerTitle['identity'],
            'verdict': 'goated_fr',
            'rating': 5.0,
            'body': 'Great title',
            'createdAt': '2026-01-01T00:00:00.000Z',
            'containsSpoilers': false,
          }
        });
      }
      if (options.path == '/api/v2/lists') {
        return jsonResponse({
          'list': {
            'id': 'list-1',
            'title': 'My List',
            'description': 'Desc',
            'items': [],
          }
        });
      }
      return jsonResponse({});
    });
    dio.httpClientAdapter = adapter;
    const v2WritesEnabled = ProviderApiFeatureGate(
      catalogReadsConfigured: true,
      userReadsConfigured: true,
      identityRegistrationConfigured: true,
      userWritesConfigured: true,
      releaseMode: false,
    );
    final repository = ProviderApiRepository(
      dio: dio,
      featureGate: v2WritesEnabled,
    );
    final identity = TitleIdentity.fromJson(providerTitle['identity']);

    final watchItem = await repository.addWatchlistItem(identity);
    expect(watchItem.canonicalTitleId, 'canon-1');

    await repository.removeWatchlistItem(identity);
    expect(adapter.requests.last.method, 'DELETE');

    final review = await repository.upsertReview(
      identity: identity,
      verdict: ReviewVerdict.goatedFr,
      rating: 5,
      body: 'Great title',
      containsSpoilers: false,
    );
    expect(review.rating, 5.0);

    await repository.deleteReview(identity);
    expect(adapter.requests.last.method, 'DELETE');

    final customList = await repository.upsertList(
      const ProviderCustomList(
        id: 'list-1',
        title: 'My List',
        description: 'Desc',
        items: [],
      ),
    );
    expect(customList.title, 'My List');

    await repository.deleteList('list-1');
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.length, 6);
  });
}
