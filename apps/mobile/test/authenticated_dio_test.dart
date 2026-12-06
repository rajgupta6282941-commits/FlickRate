import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flickrate_mobile/data/catalog_repository.dart';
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

ResponseBody response(int statusCode) => ResponseBody.fromString(
      '{"ok":true}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('attaches a Firebase Bearer ID token to authenticated requests',
      () async {
    final dio = createAuthenticatedDio(
      tokenProvider: ({required forceRefresh}) async => 'test-id-token',
    );
    final adapter = RecordingAdapter((_) => response(200));
    dio.httpClientAdapter = adapter;

    await dio.get<void>('/protected');

    expect(adapter.requests, hasLength(1));
    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer test-id-token',
    );
  });

  test('refreshes an ID token once after a 401 and retries with the new token',
      () async {
    var forceRefreshCalls = 0;
    final dio = createAuthenticatedDio(
      tokenProvider: ({required forceRefresh}) async {
        if (forceRefresh) {
          forceRefreshCalls++;
          return 'refreshed-id-token';
        }
        return 'stale-id-token';
      },
    );
    final adapter = RecordingAdapter(
      (options) => response(
        options.headers['Authorization'] == 'Bearer stale-id-token' ? 401 : 200,
      ),
    );
    dio.httpClientAdapter = adapter;

    final result = await dio.get<void>('/protected');

    expect(result.statusCode, 200);
    expect(forceRefreshCalls, 1);
    expect(adapter.requests, hasLength(2));
    expect(
      adapter.requests.last.headers['Authorization'],
      'Bearer refreshed-id-token',
    );
  });

  test('does not retry indefinitely when the refreshed token is rejected',
      () async {
    var forceRefreshCalls = 0;
    final dio = createAuthenticatedDio(
      tokenProvider: ({required bool forceRefresh}) async {
        if (forceRefresh) forceRefreshCalls++;
        return forceRefresh ? 'refreshed-id-token' : 'stale-id-token';
      },
    );
    final adapter = RecordingAdapter((_) => response(401));
    dio.httpClientAdapter = adapter;

    await expectLater(
        dio.get<void>('/protected'), throwsA(isA<DioException>()));

    expect(forceRefreshCalls, 1);
    expect(adapter.requests, hasLength(2));
  });
}
