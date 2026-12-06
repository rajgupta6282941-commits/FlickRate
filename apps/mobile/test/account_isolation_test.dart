import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:flickrate_mobile/models/review.dart';
import 'package:flickrate_mobile/state/app_controller.dart';
import 'package:flickrate_mobile/state/auth_controller.dart';

class TestUser implements User {
  TestUser(this.uid, this.email, {this.displayName});

  @override
  final String uid;
  @override
  final String email;
  @override
  final String? displayName;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestUserCredential implements UserCredential {
  TestUserCredential(this.user);

  @override
  final User? user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

base class ControlledSharedPreferencesAsync
    extends InMemorySharedPreferencesAsync {
  ControlledSharedPreferencesAsync() : super.empty();

  String? _gatedKey;
  Completer<void>? _gatedWriteStarted;
  Completer<void>? _releaseGatedWrite;
  final Set<String> _failingKeys = {};
  final Map<String, int> writeCounts = {};

  void delayNextWriteFor(String key) {
    _gatedKey = key;
    _gatedWriteStarted = Completer<void>();
    _releaseGatedWrite = Completer<void>();
  }

  Future<void> get gatedWriteStarted => _gatedWriteStarted!.future;

  void releaseGatedWrite() => _releaseGatedWrite!.complete();

  void failNextWriteFor(String key) {
    _failingKeys.add(key);
  }

  int writesFor(String key) => writeCounts[key] ?? 0;

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    writeCounts.update(key, (count) => count + 1, ifAbsent: () => 1);
    if (_failingKeys.remove(key)) {
      throw StateError('Simulated preference write failure.');
    }
    if (key == _gatedKey) {
      _gatedKey = null;
      _gatedWriteStarted!.complete();
      await _releaseGatedWrite!.future;
    }
    return super.setString(key, value, options);
  }
}

class TestFirebaseAuth implements FirebaseAuth {
  TestFirebaseAuth(this.users);

  final Map<String, User> users;
  final StreamController<User?> _changes = StreamController<User?>.broadcast();
  User? _currentUser;

  @override
  User? get currentUser => _currentUser;

  void setCurrentUserForTest(User? user) {
    _currentUser = user;
  }

  void emitAuthChange(User? user) {
    _currentUser = user;
    _changes.add(user);
  }

  @override
  Stream<User?> authStateChanges() async* {
    yield _currentUser;
    yield* _changes.stream;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _currentUser = users[email]!;
    _changes.add(_currentUser);
    return TestUserCredential(_currentUser);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _changes.add(null);
  }

  Future<void> dispose() => _changes.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RecordingAdapter implements HttpClientAdapter {
  RecordingAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      respond(options);

  @override
  void close({bool force = false}) {}
}

class ControlledMutationAdapter implements HttpClientAdapter {
  ControlledMutationAdapter({
    this.initialWatchlistIds = const [],
    this.followingWatchlistIds = const [909],
  });

  final List<int> initialWatchlistIds;
  final List<int> followingWatchlistIds;
  final requests = <RequestOptions>[];
  final pendingMutations = <Completer<ResponseBody>>[];
  final Map<String, Completer<ResponseBody>> _heldGets = {};
  final Set<String> _startedHeldGets = {};
  var watchlistFetchCount = 0;

  void holdGet(String path) {
    _heldGets[path] = Completer<ResponseBody>();
    _startedHeldGets.remove(path);
  }

  bool hasStartedHeldGet(String path) => _startedHeldGets.contains(path);

  void releaseGet(String path, ResponseBody response) {
    final held = _heldGets.remove(path);
    if (held == null) throw StateError('No held GET for $path.');
    held.complete(response);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    if (options.method == 'POST' || options.method == 'DELETE') {
      requests.add(options);
      final completer = Completer<ResponseBody>();
      pendingMutations.add(completer);
      return completer.future;
    }

    final heldGet = _heldGets[options.path];
    if (options.method == 'GET' &&
        heldGet != null &&
        _startedHeldGets.add(options.path)) {
      return heldGet.future;
    }

    if (options.path.endsWith('/watchlist/me')) {
      watchlistFetchCount++;
      return Future.value(jsonResponse(
        200,
        {
          'watchlistIds': watchlistFetchCount == 1
              ? initialWatchlistIds
              : followingWatchlistIds
        },
      ));
    }
    if (options.path.endsWith('/reviews/me')) {
      return Future.value(jsonResponse(200, {'reviews': []}));
    }
    if (options.path.endsWith('/lists/me')) {
      return Future.value(jsonResponse(200, {'lists': []}));
    }
    return Future.value(jsonResponse(200, {'ok': true}));
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(int statusCode, Object body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Future<void> waitForRestore(ProviderContainer container) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (!container.read(appControllerProvider).isRestoring) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('App data restoration did not finish.');
}

Future<void> waitForActiveUid(ProviderContainer container, String uid) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (container.read(activeAccountUidProvider) == uid) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('Authentication did not switch to $uid.');
}

Future<void> waitForPendingMutations(
  ControlledMutationAdapter adapter,
  int count,
) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (adapter.pendingMutations.length >= count) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('Expected $count remote mutations to start.');
}

Future<void> waitForHeldGet(
  ControlledMutationAdapter adapter,
  String path,
) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (adapter.hasStartedHeldGet(path)) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('Expected GET $path to be held.');
}

ProviderContainer accountContainer({
  required String? uid,
  required SharedPreferencesAsync preferences,
  FirebaseAuth? firebaseAuth,
  bool remoteSync = false,
  Dio? dio,
}) {
  final fallbackAuth = uid == null ? null : TestFirebaseAuth({});
  if (uid != null) {
    fallbackAuth!.setCurrentUserForTest(TestUser(uid, '$uid@example.test'));
  }
  final resolvedAuth = firebaseAuth ?? fallbackAuth;

  return ProviderContainer(
    overrides: [
      activeAccountUidProvider.overrideWithValue(uid),
      sharedPreferencesAsyncProvider.overrideWithValue(preferences),
      remoteSyncEnabledProvider.overrideWithValue(remoteSync),
      if (resolvedAuth != null)
        firebaseAuthProvider.overrideWithValue(resolvedAuth),
      if (dio != null && uid != null)
        authenticatedDioProvider(uid).overrideWithValue(dio),
    ],
  );
}

void main() {
  late ControlledSharedPreferencesAsync memory;

  setUp(() {
    memory = ControlledSharedPreferencesAsync();
    SharedPreferencesAsyncPlatform.instance = memory;
  });

  test('account switches clear visible state and restore only that UID data',
      () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    });
    final prefs = SharedPreferencesAsync();
    await prefs.setString(
      'flickrate.user_profile.account-a',
      jsonEncode({
        'name': 'Account A',
        'username': 'account_a',
        'email': 'a@example.test',
      }),
    );
    await prefs.setString(
      'flickrate.user_profile.account-b',
      jsonEncode({
        'name': 'Account B',
        'username': 'account_b',
        'email': 'b@example.test',
      }),
    );
    const providerIdentity = {
      'provider': 'framextv',
      'providerId': 'provider-101',
      'providerIdType': 'string',
      'mediaType': 'movie',
    };
    await prefs.setString(
      'flickrate.provider_watchlist.account-a',
      jsonEncode([
        {
          'canonicalTitleId': 'canonical-a',
          'identity': providerIdentity,
          'addedAt': '2026-01-01T00:00:00.000Z',
        }
      ]),
    );
    await prefs.setString(
      'flickrate.provider_reviews.account-a',
      jsonEncode([
        {
          'canonicalTitleId': 'canonical-a',
          'identity': providerIdentity,
          'verdict': 'goated_fr',
          'rating': 4.5,
          'body': 'Provider review for A',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'containsSpoilers': false,
        }
      ]),
    );
    await prefs.setString(
      'flickrate.provider_lists.account-a',
      jsonEncode([
        {
          'id': 'provider-list-a',
          'title': 'Provider A list',
          'description': '',
          'items': [],
        }
      ]),
    );

    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    final authController = container.read(authControllerProvider.notifier);

    expect(await authController.signIn('a@example.test', 'test'), isTrue);
    await waitForRestore(container);
    expect(
        container.read(authControllerProvider).profile?.username, 'account_a');

    final app = container.read(appControllerProvider.notifier);
    await app.toggleWatchlist(101);
    await app.togglePollVote(8);
    await app.toggleCommunityLike(33);
    await app.saveReview(
      UserReview(
        titleId: 101,
        verdict: ReviewVerdict.goatedFr,
        rating: 5,
        body: 'Account A review',
        createdAt: DateTime.utc(2026),
      ),
    );
    await app.createCustomList('A list', 'Private to A');

    await authController.signOut();
    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
    expect(container.read(appControllerProvider).reviews, isEmpty);
    expect(container.read(appControllerProvider).customLists, isEmpty);
    expect(container.read(appControllerProvider).pollVotes, isEmpty);
    expect(
        container.read(appControllerProvider).likedCommunityReviews, isEmpty);
    expect(container.read(appControllerProvider).providerWatchlist, isEmpty);
    expect(container.read(appControllerProvider).providerReviews, isEmpty);
    expect(container.read(appControllerProvider).providerLists, isEmpty);

    final signInB = authController.signIn('b@example.test', 'test');
    expect(container.read(authControllerProvider).firebaseUser, isNull);
    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
    expect(await signInB, isTrue);
    await waitForRestore(container);
    expect(
        container.read(authControllerProvider).profile?.username, 'account_b');
    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
    expect(container.read(appControllerProvider).reviews, isEmpty);
    expect(container.read(appControllerProvider).customLists, isEmpty);
    expect(container.read(appControllerProvider).pollVotes, isEmpty);
    expect(
        container.read(appControllerProvider).likedCommunityReviews, isEmpty);
    expect(container.read(appControllerProvider).providerWatchlist, isEmpty);
    expect(container.read(appControllerProvider).providerReviews, isEmpty);
    expect(container.read(appControllerProvider).providerLists, isEmpty);

    await authController.signOut();
    final signInA = authController.signIn('a@example.test', 'test');
    expect(container.read(authControllerProvider).firebaseUser, isNull);
    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
    expect(await signInA, isTrue);
    await waitForRestore(container);
    final restored = container.read(appControllerProvider);
    expect(restored.watchlistIds, {101});
    expect(restored.reviews.keys, {101});
    expect(restored.customLists.single.title, 'A list');
    expect(restored.pollVotes, {8});
    expect(restored.likedCommunityReviews, {33});
    expect(
      restored.providerWatchlist.keys,
      contains('v1:framextv:movie:string:provider-101'),
    );
    expect(
        restored.providerReviews.values.single.body, 'Provider review for A');
    expect(restored.providerLists.single.title, 'Provider A list');
  });

  test('migrates owned records without a scoped key and is idempotent',
      () async {
    final prefs = SharedPreferencesAsync();
    final legacyReviewA = {
      'uid': 'account-a',
      'titleId': 12,
      'verdict': 'goated_fr',
      'rating': 4.5,
      'body': 'Owned legacy review',
      'createdAt': '2026-01-01T00:00:00.000Z',
      'containsSpoilers': false,
    };
    final legacyReviewB = {
      ...legacyReviewA,
      'uid': 'account-b',
      'titleId': 13,
      'body': 'Owned legacy review for B',
    };
    final legacyRaw = jsonEncode([legacyReviewA, legacyReviewB]);
    await prefs.setString('flickrate.reviews', legacyRaw);
    final first = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(first.dispose);

    await waitForRestore(first);
    expect(first.read(appControllerProvider).reviews.keys, {12});
    final migratedA = jsonDecode(
      (await prefs.getString('flickrate.reviews.account-a'))!,
    ) as List<dynamic>;
    expect(migratedA.map((value) => value['titleId']), [12]);
    expect(await prefs.getString('flickrate.reviews'), legacyRaw);

    final second = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(second.dispose);
    await waitForRestore(second);
    expect(second.read(appControllerProvider).reviews.length, 1);

    final accountB = accountContainer(uid: 'account-b', preferences: prefs);
    addTearDown(accountB.dispose);
    await waitForRestore(accountB);
    expect(accountB.read(appControllerProvider).reviews.keys, {13});
    final migratedB = jsonDecode(
      (await prefs.getString('flickrate.reviews.account-b'))!,
    ) as List<dynamic>;
    expect(migratedB.map((value) => value['titleId']), [13]);
  });

  test('merges owned legacy records into scoped data without replacing it',
      () async {
    final prefs = SharedPreferencesAsync();
    final scopedReview = {
      'titleId': 12,
      'verdict': 'absolute_cinema',
      'rating': 5,
      'body': 'Scoped version wins',
      'createdAt': '2026-02-01T00:00:00.000Z',
      'containsSpoilers': false,
    };
    final scopedList = {
      'id': 'list-scoped',
      'title': 'Scoped list',
      'description': 'Keep this version',
      'movieIds': [1],
    };
    final legacyReview = {
      'uid': 'account-a',
      'titleId': 12,
      'verdict': 'goated_fr',
      'rating': 4,
      'body': 'Legacy duplicate must not replace scoped data',
      'createdAt': '2026-01-01T00:00:00.000Z',
      'containsSpoilers': false,
    };
    final firstNewReview = {
      ...legacyReview,
      'titleId': 13,
      'body': 'First legacy copy',
    };
    final duplicateNewReview = {
      ...firstNewReview,
      'body': 'Duplicate legacy copy',
    };
    final legacyList = {
      'uid': 'account-a',
      'id': 'list-scoped',
      'title': 'Legacy list must not replace scoped data',
      'movieIds': [2],
    };
    final newLegacyList = {
      ...legacyList,
      'id': 'list-new',
      'title': 'Imported list',
    };
    final rawReviews = jsonEncode([
      legacyReview,
      firstNewReview,
      duplicateNewReview,
      {...firstNewReview, 'uid': 'account-b', 'titleId': 14},
      {
        'titleId': 15,
        'verdict': 'goated_fr',
        'rating': 5,
        'body': 'Missing owner',
      },
      {...firstNewReview, 'uid': 7, 'titleId': 16},
      {...firstNewReview, 'titleId': 'malformed-id'},
    ]);
    final rawLists = jsonEncode([
      legacyList,
      newLegacyList,
      {...newLegacyList, 'title': 'Duplicate list'},
      {...newLegacyList, 'uid': 'account-b', 'id': 'list-b'},
    ]);
    await prefs.setString('flickrate.reviews', rawReviews);
    await prefs.setString('flickrate.custom_lists', rawLists);
    await prefs.setString(
      'flickrate.reviews.account-a',
      jsonEncode([scopedReview]),
    );
    await prefs.setString(
      'flickrate.custom_lists.account-a',
      jsonEncode([scopedList]),
    );

    final accountA = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(accountA.dispose);
    await waitForRestore(accountA);

    final aState = accountA.read(appControllerProvider);
    expect(aState.reviews.keys, {12, 13});
    expect(aState.reviews[12]?.body, 'Scoped version wins');
    expect(aState.reviews[13]?.body, 'First legacy copy');
    expect(aState.customLists.map((item) => item.id).toSet(),
        {'list-scoped', 'list-new'});
    expect(
      aState.customLists.singleWhere((item) => item.id == 'list-scoped').title,
      'Scoped list',
    );
    expect(aState.unattributedLegacyKeys, contains('flickrate.reviews'));

    final migratedReviews = jsonDecode(
      (await prefs.getString('flickrate.reviews.account-a'))!,
    ) as List<dynamic>;
    expect(migratedReviews.map((value) => value['titleId']), [12, 13]);
    expect(await prefs.getString('flickrate.reviews'), rawReviews);
    expect(await prefs.getString('flickrate.custom_lists'), rawLists);

    final accountB = accountContainer(uid: 'account-b', preferences: prefs);
    addTearDown(accountB.dispose);
    await waitForRestore(accountB);
    expect(accountB.read(appControllerProvider).reviews.keys, {14});
    expect(
      accountB.read(appControllerProvider).customLists.map((item) => item.id),
      ['list-b'],
    );

    final repeatA = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(repeatA.dispose);
    await waitForRestore(repeatA);
    expect(repeatA.read(appControllerProvider).reviews.keys, {12, 13});
    expect(repeatA.read(appControllerProvider).customLists.length, 2);
    final repeatedReviews = jsonDecode(
      (await prefs.getString('flickrate.reviews.account-a'))!,
    ) as List<dynamic>;
    expect(repeatedReviews, hasLength(2));
  });

  test('migrates only explicitly owned legacy primitive records', () async {
    final prefs = SharedPreferencesAsync();
    final legacyWatchlist = jsonEncode([
      {'uid': 'account-a', 'titleId': 20},
      {'uid': 'account-a', 'titleId': 21},
      {'uid': 'account-a', 'titleId': 21},
      {'uid': 'account-b', 'titleId': 22},
      23,
      {'uid': '', 'titleId': 24},
    ]);
    final legacyVotes = jsonEncode([
      {'uid': 'account-a', 'pollId': 4},
      {'uid': 'account-b', 'pollId': 5},
      6,
    ]);
    final legacyLikes = jsonEncode([
      {'uid': 'account-a', 'reviewId': 7},
      {'uid': 'account-b', 'reviewId': 8},
    ]);
    await prefs.setString('flickrate.watchlist', legacyWatchlist);
    await prefs.setString('flickrate.poll_votes', legacyVotes);
    await prefs.setString('flickrate.likes', legacyLikes);
    await prefs.setString('flickrate.watchlist.account-a', '[20]');

    final accountA = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(accountA.dispose);
    await waitForRestore(accountA);

    final aState = accountA.read(appControllerProvider);
    expect(aState.watchlistIds, {20, 21});
    expect(aState.pollVotes, {4});
    expect(aState.likedCommunityReviews, {7});
    expect(
        aState.unattributedLegacyKeys,
        containsAll([
          'flickrate.watchlist',
          'flickrate.poll_votes',
        ]));
    expect(await prefs.getString('flickrate.watchlist'), legacyWatchlist);
    expect(await prefs.getString('flickrate.poll_votes'), legacyVotes);
    expect(await prefs.getString('flickrate.likes'), legacyLikes);

    final accountB = accountContainer(uid: 'account-b', preferences: prefs);
    addTearDown(accountB.dispose);
    await waitForRestore(accountB);
    final bState = accountB.read(appControllerProvider);
    expect(bState.watchlistIds, {22});
    expect(bState.pollVotes, {5});
    expect(bState.likedCommunityReviews, {8});
  });

  test('preserves ambiguous global preferences without assigning an owner',
      () async {
    final prefs = SharedPreferencesAsync();
    final ambiguousReviews = jsonEncode([
      {
        'titleId': 12,
        'verdict': 'goated_fr',
        'rating': 4.5,
        'body': 'Unattributed legacy review',
        'createdAt': '2026-01-01T00:00:00.000Z',
      },
    ]);
    final ambiguousWatchlist = jsonEncode([12, 14]);
    await prefs.setString('flickrate.reviews', ambiguousReviews);
    await prefs.setString('flickrate.watchlist', ambiguousWatchlist);
    final container = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(container.dispose);

    await waitForRestore(container);

    expect(
      container.read(appControllerProvider).unattributedLegacyKeys,
      containsAll(['flickrate.reviews', 'flickrate.watchlist']),
    );
    expect(await prefs.getString('flickrate.reviews.account-a'), isNull);
    expect(await prefs.getString('flickrate.watchlist.account-a'), isNull);
    expect(await prefs.getString('flickrate.reviews'), ambiguousReviews);
    expect(await prefs.getString('flickrate.watchlist'), ambiguousWatchlist);
    expect(container.read(appControllerProvider).reviews, isEmpty);
    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
  });

  test('empty remote responses replace stale account-scoped cached data',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.account-a', '[101]');
    await prefs.setString(
      'flickrate.reviews.account-a',
      jsonEncode([
        {
          'titleId': 101,
          'verdict': 'goated_fr',
          'rating': 5,
          'body': 'Stale review',
          'createdAt': '2026-01-01T00:00:00.000Z',
        },
      ]),
    );
    await prefs.setString(
      'flickrate.custom_lists.account-a',
      jsonEncode([
        {'id': 'list-a', 'title': 'Stale', 'description': '', 'movieIds': []},
      ]),
    );

    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
    dio.httpClientAdapter = RecordingAdapter((options) {
      if (options.path.endsWith('/watchlist/me')) {
        return jsonResponse(200, {'watchlistIds': []});
      }
      if (options.path.endsWith('/reviews/me')) {
        return jsonResponse(200, {'reviews': []});
      }
      return jsonResponse(200, {'lists': []});
    });
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);

    await waitForRestore(container);
    final state = container.read(appControllerProvider);
    expect(state.watchlistIds, isEmpty);
    expect(state.reviews, isEmpty);
    expect(state.customLists, isEmpty);
    expect(await prefs.getString('flickrate.watchlist.account-a'), '[]');
    expect(await prefs.getString('flickrate.reviews.account-a'), '[]');
    expect(await prefs.getString('flickrate.custom_lists.account-a'), '[]');
  });

  test('missing cache keys remain distinct from valid empty collections',
      () async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.account-b', '[]');
    final accountA = accountContainer(uid: 'account-a', preferences: prefs);
    final accountB = accountContainer(uid: 'account-b', preferences: prefs);
    addTearDown(accountA.dispose);
    addTearDown(accountB.dispose);

    await waitForRestore(accountA);
    await waitForRestore(accountB);

    expect(accountA.read(appControllerProvider).watchlistIds, isEmpty);
    expect(accountB.read(appControllerProvider).watchlistIds, isEmpty);
    expect(await prefs.getString('flickrate.watchlist.account-a'), isNull);
    expect(await prefs.getString('flickrate.watchlist.account-b'), '[]');
    expect(
      await prefs.getString('flickrate.cache_recovery.account-a.watchlist'),
      isNull,
    );
    expect(
      await prefs.getString('flickrate.cache_recovery.account-b.watchlist'),
      isNull,
    );
  });

  test('backs up invalid JSON, unsupported and completely malformed caches',
      () async {
    final cases = <String, (String, String)>{
      'invalid-json': ('not-json[', 'invalidJson'),
      'unsupported': ('{"watchlist":[1]}', 'unsupportedStructure'),
      'completely-malformed': ('["not-an-id"]', 'completelyMalformed'),
    };
    final prefs = SharedPreferencesAsync();

    for (final entry in cases.entries) {
      final uid = entry.key;
      final originalRaw = entry.value.$1;
      final expectedStatus = entry.value.$2;
      final primaryKey = 'flickrate.watchlist.$uid';
      final recoveryKey = 'flickrate.cache_recovery.$uid.watchlist';
      await prefs.setString(primaryKey, originalRaw);
      final container = accountContainer(uid: uid, preferences: prefs);
      await waitForRestore(container);

      final backup = jsonDecode((await prefs.getString(recoveryKey))!)
          as Map<String, dynamic>;
      expect(backup['uid'], uid);
      expect(backup['cacheType'], 'watchlist');
      expect(backup['parseStatus'], expectedStatus);
      expect(backup['originalRaw'], originalRaw);
      expect(await prefs.getString(primaryKey), originalRaw);
      expect(
        await prefs.getString('flickrate.recovered_cache.$uid.watchlist'),
        '[]',
      );
      expect(
          container.read(appControllerProvider).syncError, contains('Damaged'));
      container.dispose();
    }
  });

  test('recovers valid records from partial corruption across all cache types',
      () async {
    const uid = 'account-a';
    final prefs = SharedPreferencesAsync();
    final validReview = {
      'titleId': 51,
      'verdict': 'goated_fr',
      'rating': 4.5,
      'body': 'Keep this review',
      'createdAt': '2026-01-01T00:00:00.000Z',
      'containsSpoilers': false,
    };
    final validList = {
      'id': 'list-51',
      'title': 'Keep this list',
      'description': '',
      'movieIds': [51],
    };
    const providerIdentity = {
      'provider': 'tmdb',
      'providerId': '51',
      'providerIdType': 'number',
      'mediaType': 'movie',
    };
    final rawByType = <String, String>{
      'watchlist': '[51,"broken"]',
      'reviews': jsonEncode([validReview, 17]),
      'poll_votes': '[52,null]',
      'likes': '[53,{}]',
      'custom_lists': jsonEncode([validList, 'broken']),
      'provider_watchlist': jsonEncode([
        {
          'canonicalTitleId': 'canonical-51',
          'identity': providerIdentity,
        },
        'broken',
      ]),
      'provider_reviews': jsonEncode([
        {
          'canonicalTitleId': 'canonical-51',
          'identity': providerIdentity,
          'verdict': 'goated_fr',
          'rating': 4.5,
          'body': 'Provider review kept',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'containsSpoilers': false,
        },
        'broken',
      ]),
      'provider_lists': jsonEncode([
        {
          'id': 'provider-list-51',
          'title': 'Provider list kept',
          'description': '',
          'items': [],
        },
        'broken',
      ]),
    };
    final legacyReview = {
      'uid': uid,
      'titleId': 51,
      'verdict': 'goated_fr',
      'rating': 3,
      'body': 'Scoped recovered review wins',
      'createdAt': '2025-01-01T00:00:00.000Z',
      'containsSpoilers': false,
    };
    final ownedLegacyReview = {
      ...legacyReview,
      'titleId': 52,
      'body': 'Owned legacy review is merged',
    };
    final legacyReviewsRaw = jsonEncode([legacyReview, ownedLegacyReview]);
    await prefs.setString('flickrate.reviews', legacyReviewsRaw);
    for (final entry in rawByType.entries) {
      await prefs.setString('flickrate.${entry.key}.$uid', entry.value);
    }
    final container = accountContainer(uid: uid, preferences: prefs);
    addTearDown(container.dispose);

    await waitForRestore(container);

    final state = container.read(appControllerProvider);
    expect(state.watchlistIds, {51});
    expect(state.reviews.keys, {51, 52});
    expect(state.reviews[51]?.body, 'Keep this review');
    expect(state.reviews[52]?.body, 'Owned legacy review is merged');
    expect(state.pollVotes, {52});
    expect(state.likedCommunityReviews, {53});
    expect(state.customLists.map((item) => item.id), ['list-51']);
    expect(
      state.providerWatchlist.keys,
      contains('v1:tmdb:movie:number:51'),
    );
    expect(state.providerReviews.values.single.body, 'Provider review kept');
    expect(state.providerLists.single.id, 'provider-list-51');
    for (final entry in rawByType.entries) {
      final original = await prefs.getString('flickrate.${entry.key}.$uid');
      final recovery = jsonDecode(
        (await prefs.getString('flickrate.cache_recovery.$uid.${entry.key}'))!,
      ) as Map<String, dynamic>;
      final active = await prefs.getString(
        'flickrate.recovered_cache.$uid.${entry.key}',
      );
      expect(original, entry.value);
      expect(recovery['parseStatus'], 'partiallyMalformed');
      expect(recovery['originalRaw'], entry.value);
      expect(recovery['malformedRecords'], isNotEmpty);
      expect(active, isNotNull);
    }
    final recoveredReviews = jsonDecode(
      (await prefs.getString('flickrate.recovered_cache.$uid.reviews'))!,
    ) as List<dynamic>;
    expect(
      recoveredReviews.map((record) => record['titleId']).toSet(),
      {51, 52},
    );
    expect(await prefs.getString('flickrate.reviews'), legacyReviewsRaw);
  });

  test('backup write failure preserves source and blocks only that refresh',
      () async {
    const uid = 'account-a';
    const originalRaw = '[71,"broken"]';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.$uid', originalRaw);
    memory.failNextWriteFor('flickrate.cache_recovery.$uid.watchlist');
    final requests = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = RecordingAdapter((options) {
        requests.add(options.path);
        if (options.path.endsWith('/watchlist/me')) {
          return jsonResponse(200, {
            'watchlistIds': [99]
          });
        }
        if (options.path.endsWith('/reviews/me')) {
          return jsonResponse(200, {'reviews': []});
        }
        return jsonResponse(200, {'lists': []});
      });
    final auth =
        TestFirebaseAuth({'a@example.test': TestUser(uid, 'a@example.test')})
          ..setCurrentUserForTest(TestUser(uid, 'a@example.test'));
    final container = accountContainer(
      uid: uid,
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);

    await waitForRestore(container);

    expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
    expect(await prefs.getString('flickrate.cache_recovery.$uid.watchlist'),
        isNull);
    expect(await prefs.getString('flickrate.recovered_cache.$uid.watchlist'),
        isNull);
    expect(requests, isNot(contains('/api/v1/watchlist/me')));
    expect(requests, contains('/api/v1/reviews/me'));
    expect(requests, contains('/api/v1/lists/me'));
    expect(
        container.read(appControllerProvider).syncError, contains('protected'));
    await container.read(appControllerProvider.notifier).toggleWatchlist(72);
    expect(requests, isNot(contains('/api/v1/watchlist')));
    expect(container.read(appControllerProvider).watchlistIds, {71});
    expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
  });

  test('unresolved recovery blocks empty and non-empty remote replacement',
      () async {
    for (final remoteIds in <List<int>>[
      [],
      [777]
    ]) {
      final uid = remoteIds.isEmpty ? 'empty-response' : 'non-empty-response';
      const originalRaw = '[81,"broken"]';
      final prefs = SharedPreferencesAsync();
      await prefs.setString('flickrate.watchlist.$uid', originalRaw);
      memory.failNextWriteFor('flickrate.recovered_cache.$uid.watchlist');
      final requests = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
        ..httpClientAdapter = RecordingAdapter((options) {
          requests.add(options.path);
          if (options.path.endsWith('/watchlist/me')) {
            return jsonResponse(200, {'watchlistIds': remoteIds});
          }
          if (options.path.endsWith('/reviews/me')) {
            return jsonResponse(200, {'reviews': []});
          }
          return jsonResponse(200, {'lists': []});
        });
      final auth = TestFirebaseAuth({
        '$uid@example.test': TestUser(uid, '$uid@example.test'),
      })
        ..setCurrentUserForTest(TestUser(uid, '$uid@example.test'));
      final container = accountContainer(
        uid: uid,
        preferences: prefs,
        firebaseAuth: auth,
        remoteSync: true,
        dio: dio,
      );

      await waitForRestore(container);

      expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
      expect(
        await prefs.getString('flickrate.recovered_cache.$uid.watchlist'),
        isNull,
      );
      expect(requests, isNot(contains('/api/v1/watchlist/me')));
      expect(container.read(appControllerProvider).syncError,
          contains('protected'));
      container.dispose();
      await auth.dispose();
    }
  });

  test('recovery for one account does not affect another account cache',
      () async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.account-a', '[91,"broken"]');
    await prefs.setString('flickrate.watchlist.account-b', '[92]');
    final accountA = accountContainer(uid: 'account-a', preferences: prefs);
    addTearDown(accountA.dispose);
    await waitForRestore(accountA);

    final accountB = accountContainer(uid: 'account-b', preferences: prefs);
    addTearDown(accountB.dispose);
    await waitForRestore(accountB);

    expect(accountA.read(appControllerProvider).watchlistIds, {91});
    expect(accountB.read(appControllerProvider).watchlistIds, {92});
    expect(await prefs.getString('flickrate.watchlist.account-a'),
        '[91,"broken"]');
    expect(await prefs.getString('flickrate.watchlist.account-b'), '[92]');
    expect(
      await prefs.getString('flickrate.cache_recovery.account-a.watchlist'),
      isNotNull,
    );
    expect(
      await prefs.getString('flickrate.cache_recovery.account-b.watchlist'),
      isNull,
    );
  });

  test('repeated recovery never overwrites its original backup', () async {
    const uid = 'account-a';
    const originalRaw = '[101,"broken"]';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.$uid', originalRaw);
    final first = accountContainer(uid: uid, preferences: prefs);
    await waitForRestore(first);
    first.dispose();
    const recoveryKey = 'flickrate.cache_recovery.$uid.watchlist';
    final firstBackup = await prefs.getString(recoveryKey);

    final second = accountContainer(uid: uid, preferences: prefs);
    addTearDown(second.dispose);
    await waitForRestore(second);

    expect(await prefs.getString(recoveryKey), firstBackup);
    expect(memory.writesFor(recoveryKey), 1);
    expect(jsonDecode(firstBackup!)['originalRaw'], originalRaw);
    expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
  });

  test('normal refresh after recovery updates only isolated active cache',
      () async {
    const uid = 'account-a';
    const originalRaw = '[111,"broken"]';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.$uid', originalRaw);
    final first = accountContainer(uid: uid, preferences: prefs);
    await waitForRestore(first);
    first.dispose();

    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = RecordingAdapter((options) {
        if (options.path.endsWith('/watchlist/me')) {
          return jsonResponse(200, {
            'watchlistIds': [112]
          });
        }
        if (options.path.endsWith('/reviews/me')) {
          return jsonResponse(200, {'reviews': []});
        }
        return jsonResponse(200, {'lists': []});
      });
    final auth =
        TestFirebaseAuth({'a@example.test': TestUser(uid, 'a@example.test')})
          ..setCurrentUserForTest(TestUser(uid, 'a@example.test'));
    final second = accountContainer(
      uid: uid,
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(second.dispose);
    addTearDown(auth.dispose);

    await waitForRestore(second);

    expect(second.read(appControllerProvider).watchlistIds, {112});
    expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
    expect(
      await prefs.getString('flickrate.recovered_cache.$uid.watchlist'),
      '[112]',
    );
    final backup = jsonDecode(
      (await prefs.getString('flickrate.cache_recovery.$uid.watchlist'))!,
    ) as Map<String, dynamic>;
    expect(backup['originalRaw'], originalRaw);
  });

  test('local mutations after recovery write only to the isolated cache',
      () async {
    const uid = 'account-a';
    const originalRaw = '[131,"broken"]';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.poll_votes.$uid', originalRaw);
    final container = accountContainer(uid: uid, preferences: prefs);
    addTearDown(container.dispose);
    await waitForRestore(container);

    await container.read(appControllerProvider.notifier).togglePollVote(132);

    expect(container.read(appControllerProvider).pollVotes, {131, 132});
    expect(await prefs.getString('flickrate.poll_votes.$uid'), originalRaw);
    expect(
      (jsonDecode(
        (await prefs.getString('flickrate.recovered_cache.$uid.poll_votes'))!,
      ) as List<dynamic>)
          .toSet(),
      {131, 132},
    );
    final backup = jsonDecode(
      (await prefs.getString('flickrate.cache_recovery.$uid.poll_votes'))!,
    ) as Map<String, dynamic>;
    expect(backup['originalRaw'], originalRaw);
  });

  test(
      'restart resumes recovery from immutable backup after active write fails',
      () async {
    const uid = 'account-a';
    const originalRaw = '[121,"broken"]';
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.watchlist.$uid', originalRaw);
    memory.failNextWriteFor('flickrate.recovered_cache.$uid.watchlist');
    final first = accountContainer(uid: uid, preferences: prefs);
    await waitForRestore(first);
    expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
    expect(await prefs.getString('flickrate.cache_recovery.$uid.watchlist'),
        isNotNull);
    expect(await prefs.getString('flickrate.recovered_cache.$uid.watchlist'),
        isNull);
    first.dispose();

    final second = accountContainer(uid: uid, preferences: prefs);
    addTearDown(second.dispose);
    await waitForRestore(second);

    expect(second.read(appControllerProvider).watchlistIds, {121});
    expect(await prefs.getString('flickrate.watchlist.$uid'), originalRaw);
    expect(
      await prefs.getString('flickrate.recovered_cache.$uid.watchlist'),
      '[121]',
    );
    final backup = jsonDecode(
      (await prefs.getString('flickrate.cache_recovery.$uid.watchlist'))!,
    ) as Map<String, dynamic>;
    expect(backup['originalRaw'], originalRaw);
  });

  test('failed remote write leaves local and in-memory state unchanged',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
    dio.httpClientAdapter = RecordingAdapter((options) {
      if (options.method == 'POST') return jsonResponse(500, {'error': 'fail'});
      if (options.path.endsWith('/watchlist/me')) {
        return jsonResponse(200, {'watchlistIds': []});
      }
      if (options.path.endsWith('/reviews/me')) {
        return jsonResponse(200, {'reviews': []});
      }
      return jsonResponse(200, {'lists': []});
    });
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    await waitForRestore(container);

    await container.read(appControllerProvider.notifier).toggleWatchlist(201);

    final state = container.read(appControllerProvider);
    expect(state.watchlistIds, isEmpty);
    expect(state.syncError, isNotNull);
    expect(await prefs.getString('flickrate.watchlist.account-a'), '[]');
  });

  test('watchlist mutations wait for stale restore GETs before applying',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    expect(container.read(appControllerProvider).isRestoring, isTrue);
    final mutation =
        container.read(appControllerProvider.notifier).toggleWatchlist(601);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(adapter.pendingMutations, isEmpty);
    expect(await prefs.getString('flickrate.watchlist.account-a'), isNull);

    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(200, {'watchlistIds': []}),
    );
    await waitForPendingMutations(adapter, 1);
    adapter.pendingMutations.single.complete(
      jsonResponse(200, {'success': true}),
    );
    await mutation;
    await waitForRestore(container);

    expect(container.read(appControllerProvider).watchlistIds, {601});
    expect(await prefs.getString('flickrate.watchlist.account-a'), '[601]');
  });

  test('poll votes wait for restore and subsequent votes preserve both IDs',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    final firstVote =
        container.read(appControllerProvider.notifier).togglePollVote(801);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await prefs.getString('flickrate.poll_votes.account-a'), isNull);

    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(200, {'watchlistIds': []}),
    );
    await firstVote;
    expect(container.read(appControllerProvider).pollVotes, {801});
    expect(
      jsonDecode((await prefs.getString('flickrate.poll_votes.account-a'))!)
          .toSet(),
      {801},
    );

    await container.read(appControllerProvider.notifier).togglePollVote(802);
    expect(container.read(appControllerProvider).pollVotes, {801, 802});
    expect(
      (jsonDecode((await prefs.getString('flickrate.poll_votes.account-a'))!)
              as List<dynamic>)
          .toSet(),
      {801, 802},
    );
  });

  test('community likes wait for restore and preserve state and preferences',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    final firstLike =
        container.read(appControllerProvider.notifier).toggleCommunityLike(701);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await prefs.getString('flickrate.likes.account-a'), isNull);

    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(200, {'watchlistIds': []}),
    );
    await firstLike;
    expect(container.read(appControllerProvider).likedCommunityReviews, {701});
    expect(
      (jsonDecode((await prefs.getString('flickrate.likes.account-a'))!)
              as List<dynamic>)
          .toSet(),
      {701},
    );

    await container
        .read(appControllerProvider.notifier)
        .toggleCommunityLike(702);
    expect(container.read(appControllerProvider).likedCommunityReviews,
        {701, 702});
    expect(
      (jsonDecode((await prefs.getString('flickrate.likes.account-a'))!)
              as List<dynamic>)
          .toSet(),
      {701, 702},
    );
  });

  test('review save and delete wait for stale review restoration', () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()..holdGet('/api/v1/reviews/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/reviews/me');
    final app = container.read(appControllerProvider.notifier);
    final update = app.saveReview(
      UserReview(
        titleId: 901,
        verdict: ReviewVerdict.goatedFr,
        rating: 4.5,
        body: 'Updated review',
        createdAt: DateTime.utc(2026),
      ),
    );
    final create = app.saveReview(
      UserReview(
        titleId: 902,
        verdict: ReviewVerdict.goatedFr,
        rating: 4.5,
        body: 'New review',
        createdAt: DateTime.utc(2026),
      ),
    );
    final delete = app.deleteReview(903);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(adapter.pendingMutations, isEmpty);

    adapter.releaseGet(
      '/api/v1/reviews/me',
      jsonResponse(200, {
        'reviews': [
          {
            'titleId': 901,
            'verdict': 'goated_fr',
            'rating': 4.0,
            'body': 'Stale review',
            'createdAt': '2026-01-01T00:00:00.000Z',
            'containsSpoilers': false,
          },
          {
            'titleId': 903,
            'verdict': 'one_time_watch',
            'rating': 2.0,
            'body': 'Review to delete',
            'createdAt': '2026-01-02T00:00:00.000Z',
            'containsSpoilers': false,
          },
        ],
      }),
    );
    await waitForPendingMutations(adapter, 3);
    final deleteIndex = adapter.requests.indexWhere(
      (request) => request.method == 'DELETE',
    );
    final updateIndex = adapter.requests.indexWhere(
      (request) => request.data is Map && request.data['titleId'] == 901,
    );
    final createIndex = adapter.requests.indexWhere(
      (request) => request.data is Map && request.data['titleId'] == 902,
    );
    adapter.pendingMutations[deleteIndex].complete(
      jsonResponse(200, {'success': true}),
    );
    await delete;
    adapter.pendingMutations[createIndex].complete(
      jsonResponse(200, {'success': true}),
    );
    await create;
    adapter.pendingMutations[updateIndex].complete(
      jsonResponse(200, {'success': true}),
    );
    await update;

    expect(container.read(appControllerProvider).reviews.keys, {901, 902});
    expect(
      container.read(appControllerProvider).reviews[901]?.body,
      'Updated review',
    );
    final cached = jsonDecode(
      (await prefs.getString('flickrate.reviews.account-a'))!,
    ) as List<dynamic>;
    expect(
      cached.map((review) => review['titleId']).toSet(),
      {901, 902},
    );
    expect(
      cached.singleWhere((review) => review['titleId'] == 901)['body'],
      'Updated review',
    );
  });

  test('custom-list create, toggle and delete apply after stale list restore',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()..holdGet('/api/v1/lists/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/lists/me');
    final app = container.read(appControllerProvider.notifier);
    final create = app.createCustomList('New list', 'created after restore');
    final toggle = app.toggleMovieInList('list-a', 701);
    final delete = app.deleteCustomList('list-a');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(adapter.pendingMutations, isEmpty);

    adapter.releaseGet(
      '/api/v1/lists/me',
      jsonResponse(200, {
        'lists': [
          {
            'id': 'list-a',
            'title': 'Existing list',
            'description': '',
            'movieIds': <int>[],
          },
        ],
      }),
    );
    await waitForPendingMutations(adapter, 2);
    final createIndex = adapter.requests.indexWhere(
      (request) => request.data is Map && request.data['title'] == 'New list',
    );
    final toggleIndex = adapter.requests.indexWhere(
      (request) => request.data is Map && request.data['id'] == 'list-a',
    );
    adapter.pendingMutations[createIndex].complete(
      jsonResponse(200, {'success': true}),
    );
    await create;
    adapter.pendingMutations[toggleIndex].complete(
      jsonResponse(200, {'success': true}),
    );
    await toggle;
    expect(
      container
          .read(appControllerProvider)
          .customLists
          .singleWhere((list) => list.id == 'list-a')
          .movieIds,
      {701},
    );

    await waitForPendingMutations(adapter, 3);
    final deleteIndex =
        adapter.requests.indexWhere((request) => request.method == 'DELETE');
    adapter.pendingMutations[deleteIndex].complete(
      jsonResponse(200, {'success': true}),
    );
    await delete;

    final state = container.read(appControllerProvider);
    expect(state.customLists.map((list) => list.title), ['New list']);
    final cached = jsonDecode(
      (await prefs.getString('flickrate.custom_lists.account-a'))!,
    ) as List<dynamic>;
    expect(cached.map((list) => list['title']).toList(), ['New list']);
  });

  test('local mutation waits for Account A restore and persists only to A',
      () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    })
      ..setCurrentUserForTest(userA);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(true),
        authenticatedDioProvider('account-a').overrideWithValue(dio),
        authenticatedDioProvider('account-b').overrideWithValue(dio),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);

    await waitForActiveUid(container, 'account-a');
    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    final app = container.read(appControllerProvider.notifier);
    final vote = app.togglePollVote(801);
    final remoteMutation = app.toggleWatchlist(802);

    auth.emitAuthChange(userB);
    await waitForActiveUid(container, 'account-b');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).pollVotes, isEmpty);
    expect(await prefs.getString('flickrate.poll_votes.account-b'), isNull);

    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(200, {'watchlistIds': []}),
    );
    await Future.wait([vote, remoteMutation]);
    expect(container.read(appControllerProvider).pollVotes, isEmpty);
    expect(adapter.requests, isEmpty);
    expect(
      (jsonDecode((await prefs.getString('flickrate.poll_votes.account-a'))!)
              as List<dynamic>)
          .toSet(),
      {801},
    );
    expect(await prefs.getString('flickrate.poll_votes.account-b'), isNull);

    auth.emitAuthChange(userA);
    await waitForActiveUid(container, 'account-a');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).pollVotes, {801});
  });

  test('a newer same-account restore waits for older local mutations',
      () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    })
      ..setCurrentUserForTest(userA);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(true),
        authenticatedDioProvider('account-a').overrideWithValue(dio),
        authenticatedDioProvider('account-b').overrideWithValue(dio),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);

    await waitForActiveUid(container, 'account-a');
    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    final vote =
        container.read(appControllerProvider.notifier).togglePollVote(811);

    auth.emitAuthChange(userB);
    await waitForActiveUid(container, 'account-b');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).pollVotes, isEmpty);

    auth.emitAuthChange(userA);
    await waitForActiveUid(container, 'account-a');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(container.read(appControllerProvider).isRestoring, isTrue);

    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(200, {'watchlistIds': []}),
    );
    await vote;
    await waitForRestore(container);

    expect(container.read(appControllerProvider).pollVotes, {811});
    expect(
      (jsonDecode((await prefs.getString('flickrate.poll_votes.account-a'))!)
              as List<dynamic>)
          .toSet(),
      {811},
    );
    expect(await prefs.getString('flickrate.poll_votes.account-b'), isNull);
  });

  test('restore mutations use recovered cache without replacing recovery data',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    const originalRaw = '{"not":"an array"}';
    const primaryKey = 'flickrate.watchlist.account-a';
    const recoveryKey = 'flickrate.cache_recovery.account-a.watchlist';
    const recoveredKey = 'flickrate.recovered_cache.account-a.watchlist';
    await prefs.setString(primaryKey, originalRaw);
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    final recoveryBefore = await prefs.getString(recoveryKey);
    expect(recoveryBefore, isNotNull);
    final mutation =
        container.read(appControllerProvider.notifier).toggleWatchlist(1201);
    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(200, {'watchlistIds': []}),
    );
    await waitForPendingMutations(adapter, 1);
    adapter.pendingMutations.single.complete(
      jsonResponse(200, {'success': true}),
    );
    await mutation;

    expect(container.read(appControllerProvider).watchlistIds, {1201});
    expect(await prefs.getString(primaryKey), originalRaw);
    expect(await prefs.getString(recoveryKey), recoveryBefore);
    expect(await prefs.getString(recoveredKey), '[1201]');
  });

  test('restore GET and remote mutation failures release waiting operations',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter()
      ..holdGet('/api/v1/watchlist/me');
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    await waitForHeldGet(adapter, '/api/v1/watchlist/me');
    final failed =
        container.read(appControllerProvider.notifier).toggleWatchlist(1301);
    adapter.releaseGet(
      '/api/v1/watchlist/me',
      jsonResponse(503, {'error': 'temporarily unavailable'}),
    );
    await waitForPendingMutations(adapter, 1);
    expect(
      container.read(appControllerProvider).syncError,
      contains('Watchlist could not be refreshed'),
    );
    adapter.pendingMutations[0].complete(
      jsonResponse(500, {'error': 'mutation failed'}),
    );
    await failed;
    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
    expect(await prefs.getString('flickrate.watchlist.account-a'), isNull);

    final succeeding =
        container.read(appControllerProvider.notifier).toggleWatchlist(1302);
    await waitForPendingMutations(adapter, 2);
    adapter.pendingMutations[1].complete(
      jsonResponse(200, {'success': true}),
    );
    await succeeding;
    expect(container.read(appControllerProvider).watchlistIds, {1302});
    expect(await prefs.getString('flickrate.watchlist.account-a'), '[1302]');
  });

  test('failed account restoration releases and rejects waiting mutations',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final container = ProviderContainer(
      overrides: [
        activeAccountUidProvider.overrideWithValue('account-a'),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(true),
        firebaseAuthProvider.overrideWithValue(auth),
        authenticatedDioProvider('account-a').overrideWith(
          (ref) => throw StateError('Simulated restore setup failure.'),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);

    final mutation =
        container.read(appControllerProvider.notifier).toggleWatchlist(1401);
    await mutation;
    await waitForRestore(container);

    expect(container.read(appControllerProvider).watchlistIds, isEmpty);
    expect(
      container.read(appControllerProvider).syncError,
      'Some saved account data could not be restored.',
    );
    expect(await prefs.getString('flickrate.watchlist.account-a'), isNull);
  });

  test('concurrent successful mutations merge into latest state and cache',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    await waitForRestore(container);

    final app = container.read(appControllerProvider.notifier);
    final first = app.toggleWatchlist(201);
    final second = app.toggleWatchlist(202);
    await waitForPendingMutations(adapter, 2);

    adapter.pendingMutations[1].complete(jsonResponse(200, {'success': true}));
    await second;
    expect(container.read(appControllerProvider).watchlistIds, {202});

    adapter.pendingMutations[0].complete(jsonResponse(200, {'success': true}));
    await first;

    expect(container.read(appControllerProvider).watchlistIds, {201, 202});
    final cached = jsonDecode(
      (await prefs.getString('flickrate.watchlist.account-a'))!,
    ) as List<dynamic>;
    expect(cached.toSet(), {201, 202});
  });

  test('concurrent custom-list creation preserves both completed lists',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    await waitForRestore(container);

    final app = container.read(appControllerProvider.notifier);
    final first = app.createCustomList('First list', 'First');
    final second = app.createCustomList('Second list', 'Second');
    await waitForPendingMutations(adapter, 2);

    adapter.pendingMutations[1].complete(jsonResponse(200, {'success': true}));
    await second;
    adapter.pendingMutations[0].complete(jsonResponse(200, {'success': true}));
    await first;

    expect(
      container
          .read(appControllerProvider)
          .customLists
          .map((list) => list.title)
          .toSet(),
      {'First list', 'Second list'},
    );
    final cached = jsonDecode(
      (await prefs.getString('flickrate.custom_lists.account-a'))!,
    ) as List<dynamic>;
    expect(cached.map((list) => list['title']).toSet(),
        {'First list', 'Second list'});
  });

  test('same-watchlist toggles apply in order, including removal and addition',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter(initialWatchlistIds: [501]);
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    await waitForRestore(container);

    final app = container.read(appControllerProvider.notifier);
    final remove = app.toggleWatchlist(501);
    final addAgain = app.toggleWatchlist(501);
    await waitForPendingMutations(adapter, 1);
    expect(adapter.requests.first.method, 'DELETE');
    expect(adapter.pendingMutations, hasLength(1));

    adapter.pendingMutations[0].complete(jsonResponse(200, {'success': true}));
    await remove;
    await waitForPendingMutations(adapter, 2);
    expect(adapter.requests[1].method, 'POST');
    adapter.pendingMutations[1].complete(jsonResponse(200, {'success': true}));
    await addAgain;

    expect(container.read(appControllerProvider).watchlistIds, {501});
    expect(await prefs.getString('flickrate.watchlist.account-a'), '[501]');
  });

  test('failed concurrent mutation does not erase successful mutation',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user})
      ..setCurrentUserForTest(user);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = accountContainer(
      uid: 'account-a',
      preferences: prefs,
      firebaseAuth: auth,
      remoteSync: true,
      dio: dio,
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    await waitForRestore(container);

    final app = container.read(appControllerProvider.notifier);
    final failed = app.toggleWatchlist(301);
    final succeeded = app.toggleWatchlist(302);
    await waitForPendingMutations(adapter, 2);

    adapter.pendingMutations[1].complete(jsonResponse(200, {'success': true}));
    await succeeded;
    adapter.pendingMutations[0]
        .complete(jsonResponse(500, {'error': 'failed'}));
    await failed;

    final state = container.read(appControllerProvider);
    expect(state.watchlistIds, {302});
    expect(state.syncError, isNotNull);
    final cached = jsonDecode(
      (await prefs.getString('flickrate.watchlist.account-a'))!,
    ) as List<dynamic>;
    expect(cached, [302]);
  });

  test('late account A mutation cannot update account B state or cache',
      () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    })
      ..setCurrentUserForTest(userA);
    final prefs = SharedPreferencesAsync();
    final adapter = ControlledMutationAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(true),
        authenticatedDioProvider('account-a').overrideWithValue(dio),
        authenticatedDioProvider('account-b').overrideWithValue(dio),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);
    await waitForRestore(container);

    final pendingA =
        container.read(appControllerProvider.notifier).toggleWatchlist(401);
    await waitForPendingMutations(adapter, 1);

    auth.emitAuthChange(userB);
    await waitForActiveUid(container, 'account-b');
    await waitForRestore(container);
    expect(container.read(activeAccountUidProvider), 'account-b');
    expect(container.read(appControllerProvider).watchlistIds, {909});
    expect(await prefs.getString('flickrate.watchlist.account-b'), '[909]');

    adapter.pendingMutations.single
        .complete(jsonResponse(200, {'success': true}));
    await pendingA;

    expect(container.read(appControllerProvider).watchlistIds, {909});
    expect(await prefs.getString('flickrate.watchlist.account-b'), '[909]');
    expect(await prefs.getString('flickrate.watchlist.account-a'), '[401]');
  });

  test('queued poll vote persists to account A and restores after switching',
      () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    });
    final prefs = SharedPreferencesAsync();
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);
    final authController = container.read(authControllerProvider.notifier);

    expect(await authController.signIn('a@example.test', 'test'), isTrue);
    await waitForRestore(container);

    const cacheKey = 'flickrate.poll_votes.account-a';
    memory.delayNextWriteFor(cacheKey);
    final app = container.read(appControllerProvider.notifier);
    final firstVote = app.togglePollVote(801);
    await memory.gatedWriteStarted;
    final queuedVote = app.togglePollVote(802);

    auth.emitAuthChange(userB);
    await waitForActiveUid(container, 'account-b');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).pollVotes, isEmpty);

    memory.releaseGatedWrite();
    await Future.wait([firstVote, queuedVote]);

    expect(
      (jsonDecode((await prefs.getString(cacheKey))!) as List<dynamic>).toSet(),
      {801, 802},
    );
    expect(container.read(appControllerProvider).pollVotes, isEmpty);
    expect(await prefs.getString('flickrate.poll_votes.account-b'), isNull);

    auth.emitAuthChange(userA);
    await waitForActiveUid(container, 'account-a');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).pollVotes, {801, 802});
  });

  test(
      'queued community like persists to account A and restores after switching',
      () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    });
    final prefs = SharedPreferencesAsync();
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);
    final authController = container.read(authControllerProvider.notifier);

    expect(await authController.signIn('a@example.test', 'test'), isTrue);
    await waitForRestore(container);

    const cacheKey = 'flickrate.likes.account-a';
    memory.delayNextWriteFor(cacheKey);
    final app = container.read(appControllerProvider.notifier);
    final firstLike = app.toggleCommunityLike(701);
    await memory.gatedWriteStarted;
    final queuedLike = app.toggleCommunityLike(702);

    auth.emitAuthChange(userB);
    await waitForActiveUid(container, 'account-b');
    await waitForRestore(container);
    expect(
        container.read(appControllerProvider).likedCommunityReviews, isEmpty);

    memory.releaseGatedWrite();
    await Future.wait([firstLike, queuedLike]);

    expect(
      (jsonDecode((await prefs.getString(cacheKey))!) as List<dynamic>).toSet(),
      {701, 702},
    );
    expect(
        container.read(appControllerProvider).likedCommunityReviews, isEmpty);
    expect(await prefs.getString('flickrate.likes.account-b'), isNull);

    auth.emitAuthChange(userA);
    await waitForActiveUid(container, 'account-a');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).likedCommunityReviews,
        {701, 702});
  });

  test('a queued account A write cannot overwrite account B data', () async {
    final userA = TestUser('account-a', 'a@example.test');
    final userB = TestUser('account-b', 'b@example.test');
    final auth = TestFirebaseAuth({
      'a@example.test': userA,
      'b@example.test': userB,
    });
    final prefs = SharedPreferencesAsync();
    await prefs.setString('flickrate.poll_votes.account-b', '[990]');
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);
    final authController = container.read(authControllerProvider.notifier);

    expect(await authController.signIn('a@example.test', 'test'), isTrue);
    await waitForRestore(container);

    const accountACacheKey = 'flickrate.poll_votes.account-a';
    memory.delayNextWriteFor(accountACacheKey);
    final pendingVote =
        container.read(appControllerProvider.notifier).togglePollVote(901);
    await memory.gatedWriteStarted;

    auth.emitAuthChange(userB);
    await waitForActiveUid(container, 'account-b');
    await waitForRestore(container);
    expect(container.read(appControllerProvider).pollVotes, {990});
    expect(await prefs.getString('flickrate.poll_votes.account-b'), '[990]');

    memory.releaseGatedWrite();
    await pendingVote;

    expect(await prefs.getString(accountACacheKey), '[901]');
    expect(await prefs.getString('flickrate.poll_votes.account-b'), '[990]');
    expect(container.read(appControllerProvider).pollVotes, {990});
  });

  test('failed local persistence leaves state unchanged and surfaces an error',
      () async {
    final user = TestUser('account-a', 'a@example.test');
    final auth = TestFirebaseAuth({'a@example.test': user});
    final prefs = SharedPreferencesAsync();
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        sharedPreferencesAsyncProvider.overrideWithValue(prefs),
        remoteSyncEnabledProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(appControllerProvider);
    container.read(authControllerProvider);
    final authController = container.read(authControllerProvider.notifier);

    expect(await authController.signIn('a@example.test', 'test'), isTrue);
    await waitForRestore(container);
    memory.failNextWriteFor('flickrate.poll_votes.account-a');

    await container.read(appControllerProvider.notifier).togglePollVote(1001);

    final state = container.read(appControllerProvider);
    expect(state.pollVotes, isEmpty);
    expect(state.syncError, 'The change could not be saved on this device.');
    expect(await prefs.getString('flickrate.poll_votes.account-a'), isNull);
  });
}
