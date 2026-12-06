import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog_repository.dart';
import '../data/provider_api_features.dart';
import '../data/provider_api_repository.dart';
import '../models/movie_title.dart';
import '../models/provider_user_data.dart';
import '../models/review.dart';
import '../models/title_identity.dart';
import 'auth_controller.dart';

final catalogProvider = FutureProvider<List<MovieTitle>>((ref) {
  return ref.watch(catalogRepositoryProvider).trending();
});

final authenticatedDioProvider = Provider.family<Dio, String>((ref, uid) {
  return createAuthenticatedDio(
    tokenProvider: ({required forceRefresh}) async {
      final currentUser = ref.read(firebaseAuthProvider).currentUser;
      if (currentUser?.uid != uid) return null;
      return currentUser!.getIdToken(forceRefresh);
    },
  );
});

final remoteSyncEnabledProvider =
    Provider<bool>((ref) => apiBaseUrl.isNotEmpty);

class CustomList {
  const CustomList({
    required this.id,
    required this.title,
    required this.description,
    required this.movieIds,
  });

  final String id;
  final String title;
  final String description;
  final List<int> movieIds;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'movieIds': movieIds,
      };

  factory CustomList.fromJson(Map<String, dynamic> json) => CustomList(
        id: json['id'] as String? ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? 'Untitled List',
        description: json['description'] as String? ?? '',
        movieIds: (json['movieIds'] as List<dynamic>? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
      );
}

class AppState {
  const AppState({
    this.watchlistIds = const <int>{},
    this.reviews = const <int, UserReview>{},
    this.pollVotes = const <int>{},
    this.likedCommunityReviews = const <int>{},
    this.customLists = const <CustomList>[],
    this.providerWatchlist = const <String, ProviderWatchlistItem>{},
    this.providerReviews = const <String, ProviderUserReview>{},
    this.providerLists = const <ProviderCustomList>[],
    this.isRestoring = true,
    this.syncError,
    this.unattributedLegacyKeys = const <String>[],
  });

  final Set<int> watchlistIds;
  final Map<int, UserReview> reviews;
  final Set<int> pollVotes;
  final Set<int> likedCommunityReviews;
  final List<CustomList> customLists;
  final Map<String, ProviderWatchlistItem> providerWatchlist;
  final Map<String, ProviderUserReview> providerReviews;
  final List<ProviderCustomList> providerLists;
  final bool isRestoring;
  final String? syncError;
  final List<String> unattributedLegacyKeys;

  AppState copyWith({
    Set<int>? watchlistIds,
    Map<int, UserReview>? reviews,
    Set<int>? pollVotes,
    Set<int>? likedCommunityReviews,
    List<CustomList>? customLists,
    Map<String, ProviderWatchlistItem>? providerWatchlist,
    Map<String, ProviderUserReview>? providerReviews,
    List<ProviderCustomList>? providerLists,
    bool? isRestoring,
    String? syncError,
    bool clearSyncError = false,
    List<String>? unattributedLegacyKeys,
  }) =>
      AppState(
        watchlistIds: watchlistIds ?? this.watchlistIds,
        reviews: reviews ?? this.reviews,
        pollVotes: pollVotes ?? this.pollVotes,
        likedCommunityReviews:
            likedCommunityReviews ?? this.likedCommunityReviews,
        customLists: customLists ?? this.customLists,
        providerWatchlist: providerWatchlist ?? this.providerWatchlist,
        providerReviews: providerReviews ?? this.providerReviews,
        providerLists: providerLists ?? this.providerLists,
        isRestoring: isRestoring ?? this.isRestoring,
        syncError: clearSyncError ? null : (syncError ?? this.syncError),
        unattributedLegacyKeys:
            unattributedLegacyKeys ?? this.unattributedLegacyKeys,
      );
}

enum _CacheReadStatus {
  missing,
  validEmpty,
  validNonEmpty,
  partiallyMalformed,
  completelyMalformed,
  invalidJson,
  unsupportedStructure,
  readFailure,
}

class _ParsedCollectionCache {
  const _ParsedCollectionCache({
    required this.status,
    required this.value,
    required this.validRecords,
    required this.malformedRecords,
  });

  final _CacheReadStatus status;
  final Object value;
  final List<dynamic> validRecords;
  final List<dynamic> malformedRecords;

  bool get isCorrupt =>
      status == _CacheReadStatus.partiallyMalformed ||
      status == _CacheReadStatus.completelyMalformed ||
      status == _CacheReadStatus.invalidJson ||
      status == _CacheReadStatus.unsupportedStructure;
}

class _PreferenceReadResult {
  const _PreferenceReadResult(this.value, {this.succeeded = true});

  final String? value;
  final bool succeeded;
}

class _CacheRecoveryEnvelope {
  const _CacheRecoveryEnvelope({required this.originalRaw});

  final String originalRaw;
}

class _RestoreAttempt {
  _RestoreAttempt(this.generation);

  final int generation;
  final Completer<bool> _completion = Completer<bool>();

  Future<bool> get future => _completion.future;

  void complete(bool restored) {
    if (!_completion.isCompleted) _completion.complete(restored);
  }
}

class AppController extends Notifier<AppState> {
  SharedPreferencesAsync get _preferences =>
      ref.read(sharedPreferencesAsyncProvider);

  String? _activeUid;
  int _restoreGeneration = 0;
  int _customListIdSequence = 0;
  final Map<String, Future<void>> _mutationQueues = {};
  final Map<String, Future<void>> _cacheWriteQueues = {};
  final Map<String, String> _pendingLocalMutationErrors = {};
  final Map<String, String> _recoveredCacheKeys = {};
  final Map<String, _RestoreAttempt> _restoreAttempts = {};
  final Map<String, Set<Future<void>>> _pendingLocalMutations = {};
  final Set<String> _blockedCacheTypes = {};

  static const _cacheTypes = <String>[
    'watchlist',
    'reviews',
    'poll_votes',
    'likes',
    'custom_lists',
    'provider_watchlist',
    'provider_reviews',
    'provider_lists',
  ];

  @override
  AppState build() {
    final uid = ref.watch(activeAccountUidProvider);
    _activeUid = uid;
    final generation = ++_restoreGeneration;
    if (uid == null) {
      _restoreAttempts.clear();
      return const AppState(isRestoring: false);
    }

    _restoreAttempts.removeWhere((key, _) => key != uid);
    final pendingLocalMutations = List<Future<void>>.of(
      _pendingLocalMutations[uid] ?? const <Future<void>>{},
    );
    final restoreAttempt = _RestoreAttempt(generation);
    _restoreAttempts[uid] = restoreAttempt;
    unawaited(_restoreAndComplete(
      uid,
      generation,
      restoreAttempt,
      pendingLocalMutations,
    ));
    return const AppState(isRestoring: true);
  }

  String? get _uid => _activeUid;

  Future<void> _restoreAndComplete(
    String uid,
    int generation,
    _RestoreAttempt attempt,
    List<Future<void>> pendingLocalMutations,
  ) async {
    var restored = false;
    try {
      await Future.wait(pendingLocalMutations);
      restored = await _restore(uid, generation);
    } catch (error) {
      debugPrint('Account data restore failed (${error.runtimeType}).');
      if (_isCurrent(uid, generation)) {
        for (final cacheType in _cacheTypes) {
          _blockCache(uid, cacheType);
        }
        state = const AppState(
          isRestoring: false,
          syncError: 'Some saved account data could not be restored.',
        );
      }
    } finally {
      attempt.complete(restored);
    }
  }

  Future<bool> _restore(String uid, int generation) async {
    final errors = <String>[];
    var watchlist = <int>{};
    var reviewMap = <int, UserReview>{};
    var votes = <int>{};
    var likes = <int>{};
    var customLists = <CustomList>[];
    var providerWatchlist = <String, ProviderWatchlistItem>{};
    var providerReviews = <String, ProviderUserReview>{};
    var providerLists = <ProviderCustomList>[];
    var unattributedLegacyKeys = <String>[];

    try {
      final damagedTypes = await _prepareCacheRecovery(uid, errors);
      unattributedLegacyKeys = await _migrateOwnedLegacyData(
        uid,
        skipCacheTypes: damagedTypes,
      );

      Future<_ParsedCollectionCache> readCache(String cacheType) async {
        final read = await _readPreference(
          _cacheKey(uid, cacheType),
          errors,
          uid: uid,
          cacheType: cacheType,
        );
        final parsed = _parseCollectionCache(
          cacheType,
          read.value,
          readFailure: !read.succeeded,
        );
        if (parsed.isCorrupt) {
          _blockCache(uid, cacheType);
          errors.add(_cacheRecoveryBlockedMessage(cacheType));
        }
        return parsed;
      }

      watchlist = (await readCache('watchlist')).value as Set<int>;
      reviewMap = (await readCache('reviews')).value as Map<int, UserReview>;
      votes = (await readCache('poll_votes')).value as Set<int>;
      likes = (await readCache('likes')).value as Set<int>;
      customLists = (await readCache('custom_lists')).value as List<CustomList>;
      providerWatchlist = (await readCache('provider_watchlist')).value
          as Map<String, ProviderWatchlistItem>;
      providerReviews = (await readCache('provider_reviews')).value
          as Map<String, ProviderUserReview>;
      providerLists =
          (await readCache('provider_lists')).value as List<ProviderCustomList>;

      if (ref.read(remoteSyncEnabledProvider) &&
          ref.read(firebaseAuthProvider).currentUser?.uid == uid) {
        final dio = ref.read(authenticatedDioProvider(uid));
        final authOptions =
            Options(extra: const {'requiresFirebaseAuth': true});
        final featureGate = ref.read(providerApiFeatureGateProvider);

        if (featureGate.userReadsEnabled) {
          final providerApi = ProviderApiRepository(
            dio: dio,
            featureGate: featureGate,
          );
          if (_isCacheBlocked(uid, 'provider_watchlist')) {
            errors.add(_cacheRecoveryBlockedMessage('provider_watchlist'));
          } else {
            try {
              providerWatchlist = {
                for (final item in await providerApi.getMyWatchlist())
                  item.identity.key: item,
              };
              _checkRemoteIdentity(uid, generation);
              await _cacheRemoteValue(
                _cacheKey(uid, 'provider_watchlist'),
                jsonEncode(
                  providerWatchlist.values
                      .map((item) => item.toJson())
                      .toList(),
                ),
                errors,
              );
            } catch (error) {
              errors.add(
                  'Provider watchlist could not be refreshed; saved data was retained.');
              debugPrint(
                  'Provider watchlist sync failed (${error.runtimeType}).');
            }
          }
          if (_isCacheBlocked(uid, 'provider_reviews')) {
            errors.add(_cacheRecoveryBlockedMessage('provider_reviews'));
          } else {
            try {
              providerReviews = {
                for (final review in await providerApi.getMyReviews())
                  review.identity.key: review,
              };
              _checkRemoteIdentity(uid, generation);
              await _cacheRemoteValue(
                _cacheKey(uid, 'provider_reviews'),
                jsonEncode(providerReviews.values
                    .map((item) => item.toJson())
                    .toList()),
                errors,
              );
            } catch (error) {
              errors.add(
                  'Provider reviews could not be refreshed; saved data was retained.');
              debugPrint('Provider review sync failed (${error.runtimeType}).');
            }
          }
          if (_isCacheBlocked(uid, 'provider_lists')) {
            errors.add(_cacheRecoveryBlockedMessage('provider_lists'));
          } else {
            try {
              providerLists = await providerApi.getMyLists();
              _checkRemoteIdentity(uid, generation);
              await _cacheRemoteValue(
                _cacheKey(uid, 'provider_lists'),
                jsonEncode(providerLists.map((item) => item.toJson()).toList()),
                errors,
              );
            } catch (error) {
              errors.add(
                  'Provider lists could not be refreshed; saved data was retained.');
              debugPrint('Provider-list sync failed (${error.runtimeType}).');
            }
          }
        }

        if (_isCacheBlocked(uid, 'watchlist')) {
          errors.add(_cacheRecoveryBlockedMessage('watchlist'));
        } else {
          try {
            final response = await dio.get<Map<String, dynamic>>(
              '/api/v1/watchlist/me',
              options: authOptions,
            );
            _checkRemoteIdentity(uid, generation);
            final values = response.data?['watchlistIds'];
            if (values is! List) {
              throw const FormatException('Invalid watchlist.');
            }
            watchlist = values.map((value) => (value as num).toInt()).toSet();
            await _cacheRemoteValue(
              _cacheKey(uid, 'watchlist'),
              jsonEncode(watchlist.toList()),
              errors,
            );
          } catch (error) {
            errors.add(
                'Watchlist could not be refreshed; saved data was retained.');
            debugPrint('Watchlist sync failed (${error.runtimeType}).');
          }
        }

        if (_isCacheBlocked(uid, 'reviews')) {
          errors.add(_cacheRecoveryBlockedMessage('reviews'));
        } else {
          try {
            final response = await dio.get<Map<String, dynamic>>(
              '/api/v1/reviews/me',
              options: authOptions,
            );
            _checkRemoteIdentity(uid, generation);
            final values = response.data?['reviews'];
            if (values is! List) {
              throw const FormatException('Invalid reviews.');
            }
            reviewMap = _serverReviews(values);
            await _cacheRemoteValue(
              _cacheKey(uid, 'reviews'),
              jsonEncode(
                reviewMap.values.map((item) => item.toJson()).toList(),
              ),
              errors,
            );
          } catch (error) {
            errors.add(
                'Reviews could not be refreshed; saved data was retained.');
            debugPrint('Review sync failed (${error.runtimeType}).');
          }
        }

        if (_isCacheBlocked(uid, 'custom_lists')) {
          errors.add(_cacheRecoveryBlockedMessage('custom lists'));
        } else {
          try {
            final response = await dio.get<Map<String, dynamic>>(
              '/api/v1/lists/me',
              options: authOptions,
            );
            _checkRemoteIdentity(uid, generation);
            final values = response.data?['lists'];
            if (values is! List) throw const FormatException('Invalid lists.');
            customLists = values.map((value) {
              if (value is! Map<String, dynamic>) {
                throw const FormatException('Invalid custom list.');
              }
              return CustomList.fromJson(value);
            }).toList();
            await _cacheRemoteValue(
              _cacheKey(uid, 'custom_lists'),
              jsonEncode(customLists.map((item) => item.toJson()).toList()),
              errors,
            );
          } catch (error) {
            errors.add(
                'Custom lists could not be refreshed; saved data was retained.');
            debugPrint('Custom-list sync failed (${error.runtimeType}).');
          }
        }
      }

      if (!_isCurrent(uid, generation)) return true;
      final pendingLocalMutationError = _pendingLocalMutationErrors.remove(uid);
      final syncErrors = [
        ...errors,
        if (pendingLocalMutationError != null) pendingLocalMutationError,
      ];
      state = AppState(
        watchlistIds: watchlist,
        reviews: reviewMap,
        pollVotes: votes,
        likedCommunityReviews: likes,
        customLists: customLists,
        providerWatchlist: providerWatchlist,
        providerReviews: providerReviews,
        providerLists: providerLists,
        isRestoring: false,
        syncError: syncErrors.isEmpty ? null : syncErrors.join(' '),
        unattributedLegacyKeys: unattributedLegacyKeys,
      );
      return true;
    } catch (error) {
      debugPrint('Account data restore failed (${error.runtimeType}).');
      if (_isCurrent(uid, generation)) {
        for (final cacheType in _cacheTypes) {
          _blockCache(uid, cacheType);
        }
        state = const AppState(
          isRestoring: false,
          syncError: 'Some saved account data could not be restored.',
        );
      }
      return false;
    }
  }

  Future<bool> _restoreBarrierFor(String uid, int generation) {
    final attempt = _restoreAttempts[uid];
    if (attempt == null || attempt.generation != generation) {
      return Future<bool>.value(true);
    }
    return attempt.future;
  }

  bool _isCurrent(String uid, int generation) =>
      ref.mounted &&
      _uid == uid &&
      _restoreGeneration == generation &&
      ref.read(firebaseAuthProvider).currentUser?.uid == uid;

  bool _isCurrentSession(String uid, int generation) =>
      _isCurrent(uid, generation);

  bool _isActiveUid(String uid) =>
      ref.mounted &&
      _uid == uid &&
      ref.read(firebaseAuthProvider).currentUser?.uid == uid;

  void _checkRemoteIdentity(String uid, int generation) {
    if (!_isCurrent(uid, generation) ||
        ref.read(firebaseAuthProvider).currentUser?.uid != uid) {
      throw StateError('Account changed while data was syncing.');
    }
  }

  Future<_PreferenceReadResult> _readPreference(
    String key,
    List<String> errors, {
    required String uid,
    required String cacheType,
  }) async {
    try {
      return _PreferenceReadResult(await _preferences.getString(key));
    } catch (error) {
      errors.add('A saved preference could not be read.');
      _blockCache(uid, cacheType);
      debugPrint('Account preference read failed (${error.runtimeType}).');
      return const _PreferenceReadResult(null, succeeded: false);
    }
  }

  _ParsedCollectionCache _parseCollectionCache(
    String cacheType,
    String? raw, {
    bool readFailure = false,
  }) {
    if (readFailure) {
      return _emptyParsedCache(cacheType, _CacheReadStatus.readFailure);
    }
    if (raw == null) {
      return _emptyParsedCache(cacheType, _CacheReadStatus.missing);
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return _emptyParsedCache(
        cacheType,
        _CacheReadStatus.invalidJson,
        malformedRecords: [raw],
      );
    }
    if (decoded is! List) {
      return _emptyParsedCache(
        cacheType,
        _CacheReadStatus.unsupportedStructure,
        malformedRecords: [decoded],
      );
    }

    final validRecords = <dynamic>[];
    final malformedRecords = <dynamic>[];
    final intValues = <int>{};
    final reviews = <int, UserReview>{};
    final customLists = <CustomList>[];
    final providerWatchlist = <String, ProviderWatchlistItem>{};
    final providerReviews = <String, ProviderUserReview>{};
    final providerLists = <ProviderCustomList>[];

    for (final value in decoded) {
      try {
        switch (cacheType) {
          case 'watchlist':
          case 'poll_votes':
          case 'likes':
            if (value is! num ||
                !value.isFinite ||
                value != value.toInt() ||
                value <= 0) {
              throw const FormatException('Invalid integer record.');
            }
            intValues.add(value.toInt());
            break;
          case 'reviews':
            if (value is! Map<String, dynamic> ||
                !_isPositiveInteger(value['titleId']) ||
                value['rating'] is! num ||
                !(value['rating'] as num).isFinite ||
                (value['verdict'] != null && value['verdict'] is! String) ||
                (value['body'] != null && value['body'] is! String) ||
                (value['containsSpoilers'] != null &&
                    value['containsSpoilers'] is! bool) ||
                (value['createdAt'] != null &&
                    (value['createdAt'] is! String ||
                        DateTime.tryParse(value['createdAt'] as String) ==
                            null))) {
              throw const FormatException('Invalid review record.');
            }
            final review = UserReview.fromJson(value);
            reviews[review.titleId] = review;
            break;
          case 'custom_lists':
            if (value is! Map<String, dynamic> ||
                value['id'] is! String ||
                (value['id'] as String).isEmpty ||
                (value['title'] != null && value['title'] is! String) ||
                (value['description'] != null &&
                    value['description'] is! String) ||
                (value['movieIds'] != null &&
                    (value['movieIds'] is! List ||
                        !(value['movieIds'] as List).every(_isInteger)))) {
              throw const FormatException('Invalid custom-list record.');
            }
            final list = CustomList.fromJson(value);
            customLists.add(list);
            break;
          case 'provider_watchlist':
            if (value is! Map<String, dynamic>) {
              throw const FormatException('Invalid provider watchlist record.');
            }
            final item = ProviderWatchlistItem.fromJson(value);
            providerWatchlist[item.identity.key] = item;
            break;
          case 'provider_reviews':
            if (value is! Map<String, dynamic>) {
              throw const FormatException('Invalid provider review record.');
            }
            final review = ProviderUserReview.fromJson(value);
            providerReviews[review.identity.key] = review;
            break;
          case 'provider_lists':
            if (value is! Map<String, dynamic>) {
              throw const FormatException('Invalid provider list record.');
            }
            providerLists.add(ProviderCustomList.fromJson(value));
            break;
          default:
            throw StateError('Unknown cache type: $cacheType');
        }
        if (cacheType == 'watchlist' ||
            cacheType == 'poll_votes' ||
            cacheType == 'likes') {
          continue;
        }
        if (cacheType == 'reviews') {
          validRecords
            ..clear()
            ..addAll(reviews.values.map((review) => review.toJson()));
        } else if (cacheType == 'custom_lists') {
          validRecords.add(customLists.last.toJson());
        } else if (cacheType == 'provider_watchlist') {
          validRecords
            ..clear()
            ..addAll(providerWatchlist.values.map((item) => item.toJson()));
        } else if (cacheType == 'provider_reviews') {
          validRecords
            ..clear()
            ..addAll(providerReviews.values.map((review) => review.toJson()));
        } else if (cacheType == 'provider_lists') {
          validRecords.add(providerLists.last.toJson());
        }
      } catch (_) {
        malformedRecords.add(value);
      }
    }

    if (cacheType == 'watchlist' ||
        cacheType == 'poll_votes' ||
        cacheType == 'likes') {
      validRecords.addAll(intValues);
    } else if (cacheType == 'provider_watchlist') {
      validRecords
          .addAll(providerWatchlist.values.map((item) => item.toJson()));
    }
    final Object result = switch (cacheType) {
      'watchlist' || 'poll_votes' || 'likes' => intValues,
      'reviews' => reviews,
      'custom_lists' => customLists,
      'provider_watchlist' => providerWatchlist,
      'provider_reviews' => providerReviews,
      'provider_lists' => providerLists,
      _ => throw StateError('Unknown cache type: $cacheType'),
    };
    final status = malformedRecords.isEmpty
        ? (decoded.isEmpty
            ? _CacheReadStatus.validEmpty
            : _CacheReadStatus.validNonEmpty)
        : (validRecords.isEmpty
            ? _CacheReadStatus.completelyMalformed
            : _CacheReadStatus.partiallyMalformed);
    return _ParsedCollectionCache(
      status: status,
      value: result,
      validRecords: validRecords,
      malformedRecords: malformedRecords,
    );
  }

  _ParsedCollectionCache _emptyParsedCache(
    String cacheType,
    _CacheReadStatus status, {
    List<dynamic> malformedRecords = const [],
  }) {
    final Object value = switch (cacheType) {
      'watchlist' || 'poll_votes' || 'likes' => <int>{},
      'reviews' => <int, UserReview>{},
      'custom_lists' => <CustomList>[],
      'provider_watchlist' => <String, ProviderWatchlistItem>{},
      'provider_reviews' => <String, ProviderUserReview>{},
      'provider_lists' => <ProviderCustomList>[],
      _ => throw StateError('Unknown cache type: $cacheType'),
    };
    return _ParsedCollectionCache(
      status: status,
      value: value,
      validRecords: const [],
      malformedRecords: malformedRecords,
    );
  }

  bool _isPositiveInteger(Object? value) =>
      value is num && value.isFinite && value > 0 && value == value.toInt();

  bool _isInteger(Object? value) =>
      value is num && value.isFinite && value == value.toInt();

  String _cacheIdentity(String uid, String cacheType) => '$uid\u0000$cacheType';

  String _primaryCacheKey(String uid, String cacheType) =>
      'flickrate.$cacheType.$uid';

  String _recoveredCacheKey(String uid, String cacheType) =>
      'flickrate.recovered_cache.$uid.$cacheType';

  String _recoveryKey(String uid, String cacheType) =>
      'flickrate.cache_recovery.$uid.$cacheType';

  String _cacheKey(String uid, String cacheType) =>
      _recoveredCacheKeys[_cacheIdentity(uid, cacheType)] ??
      _primaryCacheKey(uid, cacheType);

  bool _isCacheBlocked(String uid, String cacheType) =>
      _blockedCacheTypes.contains(_cacheIdentity(uid, cacheType));

  void _blockCache(String uid, String cacheType) {
    _blockedCacheTypes.add(_cacheIdentity(uid, cacheType));
  }

  void _unblockCache(String uid, String cacheType) {
    _blockedCacheTypes.remove(_cacheIdentity(uid, cacheType));
  }

  String _cacheRecoveryBlockedMessage(String cacheType) {
    final label = cacheType == 'custom_lists' ? 'custom lists' : cacheType;
    return 'Saved $label data is protected; syncing is paused until its cache '
        'is safely recovered.';
  }

  Future<Set<String>> _prepareCacheRecovery(
    String uid,
    List<String> errors,
  ) async {
    final damagedTypes = <String>{};
    for (final cacheType in _cacheTypes) {
      final primaryKey = _primaryCacheKey(uid, cacheType);
      final recoveryKey = _recoveryKey(uid, cacheType);
      final activeKey = _recoveredCacheKey(uid, cacheType);
      String? raw;
      String? recoveryRaw;
      try {
        raw = await _preferences.getString(primaryKey);
        recoveryRaw = await _preferences.getString(recoveryKey);
      } catch (error) {
        damagedTypes.add(cacheType);
        _blockCache(uid, cacheType);
        errors.add(_cacheRecoveryBlockedMessage(cacheType));
        debugPrint('Cache recovery inspection failed (${error.runtimeType}).');
        continue;
      }

      if (recoveryRaw == null) {
        final parsed = _parseCollectionCache(cacheType, raw);
        if (!parsed.isCorrupt) {
          _recoveredCacheKeys.remove(_cacheIdentity(uid, cacheType));
          _unblockCache(uid, cacheType);
          continue;
        }
        damagedTypes.add(cacheType);
        final backup = jsonEncode({
          'version': 1,
          'uid': uid,
          'cacheType': cacheType,
          'parseStatus': parsed.status.name,
          'originalRaw': raw,
          'malformedRecords': parsed.malformedRecords,
        });
        try {
          await _enqueueCacheWrite(uid, recoveryKey, () async {
            final existing = await _preferences.getString(recoveryKey);
            if (existing != null) {
              final envelope = _decodeRecoveryEnvelope(
                existing,
                uid,
                cacheType,
              );
              if (envelope.originalRaw != raw) {
                throw const FormatException(
                  'An earlier recovery copy contains different source data.',
                );
              }
            } else {
              await _preferences.setString(recoveryKey, backup);
            }
          });
        } catch (error) {
          _blockCache(uid, cacheType);
          errors.add(_cacheRecoveryBlockedMessage(cacheType));
          debugPrint('Cache recovery backup failed (${error.runtimeType}).');
          continue;
        }

        try {
          await _initializeRecoveredCache(
            uid,
            cacheType,
            activeKey,
            parsed.validRecords,
          );
          _recoveredCacheKeys[_cacheIdentity(uid, cacheType)] = activeKey;
          _unblockCache(uid, cacheType);
          errors.add(
            'Damaged ${cacheType == 'custom_lists' ? 'custom-list' : cacheType} '
            'data was preserved; valid records are isolated for recovery.',
          );
        } catch (error) {
          _blockCache(uid, cacheType);
          errors.add(_cacheRecoveryBlockedMessage(cacheType));
          debugPrint('Recovered cache initialization failed '
              '(${error.runtimeType}).');
        }
        continue;
      }

      damagedTypes.add(cacheType);
      try {
        final envelope = _decodeRecoveryEnvelope(
          recoveryRaw,
          uid,
          cacheType,
        );
        if (raw != null && raw != envelope.originalRaw) {
          throw const FormatException(
            'The scoped cache changed after its recovery copy was created.',
          );
        }
        final source = _parseCollectionCache(cacheType, envelope.originalRaw);
        await _initializeRecoveredCache(
          uid,
          cacheType,
          activeKey,
          source.validRecords,
        );
        _recoveredCacheKeys[_cacheIdentity(uid, cacheType)] = activeKey;
        _unblockCache(uid, cacheType);
        errors.add(
          'Damaged ${cacheType == 'custom_lists' ? 'custom-list' : cacheType} '
          'data was preserved; valid records are isolated for recovery.',
        );
      } catch (error) {
        _blockCache(uid, cacheType);
        errors.add(_cacheRecoveryBlockedMessage(cacheType));
        debugPrint('Existing cache recovery could not resume '
            '(${error.runtimeType}).');
      }
    }
    return damagedTypes;
  }

  _CacheRecoveryEnvelope _decodeRecoveryEnvelope(
    String raw,
    String uid,
    String cacheType,
  ) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != 1 ||
        decoded['uid'] != uid ||
        decoded['cacheType'] != cacheType ||
        decoded['originalRaw'] is! String) {
      throw const FormatException('Invalid cache recovery copy.');
    }
    return _CacheRecoveryEnvelope(
        originalRaw: decoded['originalRaw'] as String);
  }

  Future<void> _initializeRecoveredCache(
    String uid,
    String cacheType,
    String activeKey,
    List<dynamic> recoveredRecords,
  ) async {
    await _enqueueCacheWrite(uid, activeKey, () async {
      final existing = await _preferences.getString(activeKey);
      if (existing != null) {
        final parsed = _parseCollectionCache(cacheType, existing);
        if (parsed.isCorrupt || parsed.status == _CacheReadStatus.readFailure) {
          throw const FormatException('The isolated cache is malformed.');
        }
        return;
      }
      await _preferences.setString(activeKey, jsonEncode(recoveredRecords));
    });
  }

  Map<int, UserReview> _serverReviews(List<dynamic> values) {
    final result = <int, UserReview>{};
    for (final value in values) {
      if (value is! Map<String, dynamic> || value['titleId'] is! num) {
        throw const FormatException('Invalid review record.');
      }
      final review = UserReview(
        titleId: (value['titleId'] as num).toInt(),
        verdict: ReviewVerdictCopy.fromCode(value['verdict'] as String?),
        rating: (value['rating'] as num?)?.toDouble() ?? 4.0,
        body: value['body'] as String? ?? '',
        createdAt: value['createdAt'] is String
            ? DateTime.tryParse(value['createdAt'] as String) ?? DateTime.now()
            : DateTime.now(),
        containsSpoilers: value['containsSpoilers'] as bool? ?? false,
      );
      result[review.titleId] = review;
    }
    return result;
  }

  Future<void> _cacheRemoteValue(
    String key,
    String value,
    List<String> errors,
  ) async {
    try {
      await _preferences.setString(key, value);
    } catch (error) {
      errors.add('Remote data loaded but could not be cached locally.');
      debugPrint('Account preference write failed (${error.runtimeType}).');
    }
  }

  Future<List<String>> _migrateOwnedLegacyData(
    String uid, {
    Set<String> skipCacheTypes = const {},
  }) async {
    final unattributedKeys = <String>[];
    const legacyKeys = <String>[
      'flickrate.watchlist',
      'flickrate.reviews',
      'flickrate.poll_votes',
      'flickrate.likes',
      'flickrate.custom_lists',
    ];

    for (final legacyKey in legacyKeys) {
      final cacheType = legacyKey.substring('flickrate.'.length);
      if (skipCacheTypes.contains(cacheType) &&
          _isCacheBlocked(uid, cacheType)) {
        continue;
      }
      final targetKey = skipCacheTypes.contains(cacheType)
          ? _cacheKey(uid, cacheType)
          : '$legacyKey.$uid';
      try {
        final legacyRaw = await _preferences.getString(legacyKey);
        if (legacyRaw == null) continue;
        final legacyValues = jsonDecode(legacyRaw);
        if (legacyValues is! List) {
          throw const FormatException('Legacy preference must be an array.');
        }
        if (legacyValues.isEmpty) continue;

        final targetRaw = await _preferences.getString(targetKey);
        final decodedScoped =
            targetRaw == null ? <dynamic>[] : jsonDecode(targetRaw);
        if (decodedScoped is! List) {
          throw const FormatException('Scoped preference must be an array.');
        }
        final scopedValues = decodedScoped;
        final knownIds = <Object>{};
        for (final value in scopedValues) {
          final id = _scopedRecordId(legacyKey, value);
          if (id != null) knownIds.add(id);
        }

        final importedValues = <dynamic>[];
        var hasUnattributedValues = false;
        for (final value in legacyValues) {
          if (value is! Map<String, dynamic>) {
            hasUnattributedValues = true;
            continue;
          }
          final owner = value['uid'];
          if (owner is! String || owner.isEmpty || owner.trim() != owner) {
            hasUnattributedValues = true;
            continue;
          }
          if (owner != uid) continue;

          final normalized = _normalizeOwnedLegacyRecord(legacyKey, value);
          if (normalized == null) {
            hasUnattributedValues = true;
            continue;
          }
          final id = _scopedRecordId(legacyKey, normalized);
          if (id == null) {
            hasUnattributedValues = true;
            continue;
          }
          if (knownIds.add(id)) importedValues.add(normalized);
        }

        if (importedValues.isNotEmpty) {
          await _preferences.setString(
            targetKey,
            jsonEncode([...scopedValues, ...importedValues]),
          );
        }
        if (hasUnattributedValues) {
          unattributedKeys.add(legacyKey);
          debugPrint(
            'Preserved unattributed legacy preference $legacyKey '
            '(${legacyValues.length} records); ownership or record shape '
            'could not be verified.',
          );
        }
      } catch (error) {
        unattributedKeys.add(legacyKey);
        debugPrint(
          'Preserved legacy preference $legacyKey '
          '(${error.runtimeType}).',
        );
      }
    }
    return unattributedKeys;
  }

  Object? _scopedRecordId(String key, Object? value) {
    if (key == 'flickrate.watchlist' ||
        key == 'flickrate.poll_votes' ||
        key == 'flickrate.likes') {
      return value is num && value.isFinite && value == value.toInt()
          ? value.toInt()
          : null;
    }
    if (value is! Map<String, dynamic>) return null;
    final id = switch (key) {
      'flickrate.reviews' => value['titleId'],
      'flickrate.custom_lists' => value['id'],
      _ => null,
    };
    if (id is num && id.isFinite && id > 0 && id == id.toInt()) {
      return id.toInt();
    }
    if (id is String && id.isNotEmpty) return id;
    return null;
  }

  Object? _normalizeOwnedLegacyRecord(
    String key,
    Map<String, dynamic> value,
  ) {
    switch (key) {
      case 'flickrate.watchlist':
        final titleId = value['titleId'];
        return titleId is num &&
                titleId.isFinite &&
                titleId > 0 &&
                titleId == titleId.toInt()
            ? titleId.toInt()
            : null;
      case 'flickrate.poll_votes':
        final pollId = value['pollId'];
        return pollId is num &&
                pollId.isFinite &&
                pollId > 0 &&
                pollId == pollId.toInt()
            ? pollId.toInt()
            : null;
      case 'flickrate.likes':
        final reviewId = value['reviewId'];
        return reviewId is num &&
                reviewId.isFinite &&
                reviewId > 0 &&
                reviewId == reviewId.toInt()
            ? reviewId.toInt()
            : null;
      case 'flickrate.reviews':
        final titleId = value['titleId'];
        final validReview = titleId is num &&
            titleId.isFinite &&
            titleId > 0 &&
            titleId == titleId.toInt() &&
            (value['verdict'] == null || value['verdict'] is String) &&
            value['rating'] is num &&
            (value['body'] == null || value['body'] is String) &&
            (value['createdAt'] == null || value['createdAt'] is String) &&
            (value['containsSpoilers'] == null ||
                value['containsSpoilers'] is bool);
        return validReview ? value : null;
      case 'flickrate.custom_lists':
        final movieIds = value['movieIds'];
        final validList = value['id'] is String &&
            (value['id'] as String).isNotEmpty &&
            (value['title'] == null || value['title'] is String) &&
            (value['description'] == null || value['description'] is String) &&
            (movieIds == null ||
                (movieIds is List &&
                    movieIds.every(
                      (item) =>
                          item is num && item.isFinite && item == item.toInt(),
                    )));
        return validList ? value : null;
      default:
        return null;
    }
  }

  bool isInWatchlist(int titleId) => state.watchlistIds.contains(titleId);

  bool isProviderTitleInWatchlist(MovieTitle title) =>
      title.identity != null &&
      state.providerWatchlist.containsKey(title.identity!.key);

  Future<void> toggleWatchlist(int titleId) async {
    final uid = _uid;
    if (uid == null) return;
    return _enqueueMutation(uid, 'watchlist:$titleId', (generation) async {
      final adding = !state.watchlistIds.contains(titleId);
      await _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'watchlist',
        key: _cacheKey(uid, 'watchlist'),
        updateState: (current) {
          final updated = {...current.watchlistIds};
          if (adding) {
            updated.add(titleId);
          } else {
            updated.remove(titleId);
          }
          return current.copyWith(watchlistIds: updated);
        },
        serialize: (current) => jsonEncode(current.watchlistIds.toList()),
        updateCachedRecords: (current) {
          final exists =
              current.any((value) => value is num && value.toInt() == titleId);
          if (adding && !exists) return [...current, titleId];
          if (!adding) {
            return current
                .where((value) => value is! num || value.toInt() != titleId)
                .toList();
          }
          return current;
        },
        action: (dio) async {
          if (adding) {
            await dio.post('/api/v1/watchlist',
                data: {'titleId': titleId}, options: _authenticatedOptions);
          } else {
            await dio.delete('/api/v1/watchlist/$titleId',
                options: _authenticatedOptions);
          }
        },
      );
    });
  }

  Future<void> toggleProviderWatchlist(MovieTitle title) async {
    final uid = _uid;
    final identity = title.identity;
    if (uid == null) {
      throw StateError('A signed-in account is required.');
    }
    if (identity == null) {
      throw const FormatException('A provider title identity is required.');
    }
    _assertProviderWritesEnabled();
    final key = identity.key;
    return _enqueueMutation(uid, 'provider-watchlist:$key', (generation) async {
      final adding = !state.providerWatchlist.containsKey(key);
      ProviderWatchlistItem? saved;
      await _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'provider_watchlist',
        key: _cacheKey(uid, 'provider_watchlist'),
        updateState: (current) {
          final updated = {...current.providerWatchlist};
          if (adding) {
            if (saved != null) updated[key] = saved!;
          } else {
            updated.remove(key);
          }
          return current.copyWith(providerWatchlist: updated);
        },
        serialize: (current) => jsonEncode(
          current.providerWatchlist.values
              .map((item) => item.toJson())
              .toList(),
        ),
        updateCachedRecords: (current) {
          final updated = current.where((value) {
            if (value is! Map || value['identity'] is! Map) return true;
            final cached = value['identity'];
            return cached['provider'] != identity.provider ||
                cached['mediaType'] != identity.mediaType ||
                cached['providerIdType'] != identity.providerIdType ||
                cached['providerId'] != identity.providerId;
          }).toList();
          if (adding && saved != null) updated.add(saved!.toJson());
          return updated;
        },
        rethrowRemoteErrors: true,
        rethrowWhenCacheBlocked: true,
        action: (dio) async {
          final api = _providerApiFor(dio);
          if (adding) {
            await api.registerIdentity(identity);
            saved = await api.addWatchlistItem(identity);
          } else {
            await api.removeWatchlistItem(identity);
          }
        },
      );
    });
  }

  Future<void> removeProviderWatchlist(TitleIdentity identity) async {
    final uid = _uid;
    if (uid == null) {
      throw StateError('A signed-in account is required.');
    }
    _assertProviderWritesEnabled(requiresIdentityRegistration: false);
    final key = identity.key;
    return _enqueueMutation(uid, 'provider-watchlist:$key', (generation) {
      return _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'provider_watchlist',
        key: _cacheKey(uid, 'provider_watchlist'),
        updateState: (current) => current.copyWith(
          providerWatchlist: {...current.providerWatchlist}..remove(key),
        ),
        serialize: (current) => jsonEncode(
          current.providerWatchlist.values
              .map((item) => item.toJson())
              .toList(),
        ),
        updateCachedRecords: (current) => current.where((value) {
          if (value is! Map || value['identity'] is! Map) return true;
          final cached = value['identity'];
          return cached['provider'] != identity.provider ||
              cached['mediaType'] != identity.mediaType ||
              cached['providerIdType'] != identity.providerIdType ||
              cached['providerId'] != identity.providerId;
        }).toList(),
        rethrowRemoteErrors: true,
        rethrowWhenCacheBlocked: true,
        action: (dio) => _providerApiFor(dio).removeWatchlistItem(identity),
      );
    });
  }

  Future<void> saveProviderReview({
    required MovieTitle title,
    required ReviewVerdict verdict,
    required double rating,
    required String body,
    required bool containsSpoilers,
  }) async {
    final uid = _uid;
    final identity = title.identity;
    if (uid == null) {
      throw StateError('A signed-in account is required.');
    }
    if (identity == null) {
      throw const FormatException('A provider title identity is required.');
    }
    _assertProviderWritesEnabled();
    final key = identity.key;
    return _enqueueMutation(uid, 'provider-review:$key', (generation) async {
      ProviderUserReview? saved;
      await _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'provider_reviews',
        key: _cacheKey(uid, 'provider_reviews'),
        updateState: (current) {
          final review = saved;
          if (review == null) return current;
          return current.copyWith(
            providerReviews: {
              ...current.providerReviews,
              review.identity.key: review,
            },
          );
        },
        serialize: (current) => jsonEncode(
          current.providerReviews.values.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => [
          ...current.where(
            (value) =>
                value is! Map ||
                value['identity'] is! Map ||
                value['identity']['provider'] != identity.provider ||
                value['identity']['mediaType'] != identity.mediaType ||
                value['identity']['providerIdType'] !=
                    identity.providerIdType ||
                value['identity']['providerId'] != identity.providerId,
          ),
          if (saved != null) saved!.toJson(),
        ],
        rethrowRemoteErrors: true,
        rethrowWhenCacheBlocked: true,
        action: (dio) async {
          final api = _providerApiFor(dio);
          await api.registerIdentity(identity);
          saved = await api.upsertReview(
            identity: identity,
            verdict: verdict,
            rating: rating,
            body: body,
            containsSpoilers: containsSpoilers,
          );
        },
      );
    });
  }

  Future<void> deleteProviderReview(MovieTitle title) async {
    final uid = _uid;
    final identity = title.identity;
    if (uid == null) {
      throw StateError('A signed-in account is required.');
    }
    if (identity == null) {
      throw const FormatException('A provider title identity is required.');
    }
    _assertProviderWritesEnabled(requiresIdentityRegistration: false);
    final key = identity.key;
    return _enqueueMutation(uid, 'provider-review:$key', (generation) {
      return _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'provider_reviews',
        key: _cacheKey(uid, 'provider_reviews'),
        updateState: (current) => current.copyWith(
          providerReviews: {...current.providerReviews}..remove(key),
        ),
        serialize: (current) => jsonEncode(
          current.providerReviews.values.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => current.where((value) {
          if (value is! Map || value['identity'] is! Map) return true;
          final cached = value['identity'];
          return cached['provider'] != identity.provider ||
              cached['mediaType'] != identity.mediaType ||
              cached['providerIdType'] != identity.providerIdType ||
              cached['providerId'] != identity.providerId;
        }).toList(),
        rethrowRemoteErrors: true,
        rethrowWhenCacheBlocked: true,
        action: (dio) => _providerApiFor(dio).deleteReview(identity),
      );
    });
  }

  Future<void> toggleProviderTitleInList(
    String listId,
    MovieTitle title,
  ) async {
    final identity = title.identity;
    if (identity == null) {
      throw const FormatException('A provider title identity is required.');
    }
    ProviderCustomList? currentList;
    for (final list in state.providerLists) {
      if (list.id == listId) {
        currentList = list;
        break;
      }
    }
    if (currentList == null) return;
    final items = [...currentList.items];
    final index = items.indexWhere((item) => item.identity.key == identity.key);
    if (index >= 0) {
      items.removeAt(index);
    } else {
      items.add(ProviderListItem(
        canonicalTitleId: title.canonicalTitleId ?? '',
        identity: identity,
      ));
    }
    await upsertProviderList(ProviderCustomList(
      id: currentList.id,
      title: currentList.title,
      description: currentList.description,
      items: items,
    ));
  }

  Future<void> upsertProviderList(ProviderCustomList list) async {
    final uid = _uid;
    if (uid == null) {
      throw StateError('A signed-in account is required.');
    }
    _assertProviderWritesEnabled(
      requiresIdentityRegistration:
          list.items.any((item) => item.canonicalTitleId.isEmpty),
    );
    return _enqueueMutation(uid, 'provider-list:${list.id}',
        (generation) async {
      ProviderCustomList? saved;
      await _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'provider_lists',
        key: _cacheKey(uid, 'provider_lists'),
        updateState: (current) => current.copyWith(
          providerLists: [
            ...current.providerLists.where((item) => item.id != list.id),
            if (saved != null) saved!,
          ],
        ),
        serialize: (current) => jsonEncode(
          current.providerLists.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => [
          ...current.where(
            (value) => value is! Map || value['id'] != list.id,
          ),
          if (saved != null) saved!.toJson(),
        ],
        rethrowRemoteErrors: true,
        rethrowWhenCacheBlocked: true,
        action: (dio) async {
          final api = _providerApiFor(dio);
          final registeredItems = <ProviderListItem>[];
          for (final item in list.items) {
            final canonicalTitleId = item.canonicalTitleId.isNotEmpty
                ? item.canonicalTitleId
                : await api.registerIdentity(item.identity);
            registeredItems.add(ProviderListItem(
              canonicalTitleId: canonicalTitleId,
              identity: item.identity,
            ));
          }
          saved = await api.upsertList(ProviderCustomList(
            id: list.id,
            title: list.title,
            description: list.description,
            items: registeredItems,
          ));
        },
      );
    });
  }

  Future<void> createProviderList(String title, String description) async {
    final id =
        'provider-${DateTime.now().microsecondsSinceEpoch}-${_customListIdSequence++}';
    await upsertProviderList(ProviderCustomList(
      id: id,
      title: title.trim(),
      description: description.trim(),
      items: const [],
    ));
  }

  Future<void> deleteProviderList(String id) async {
    final uid = _uid;
    if (uid == null) {
      throw StateError('A signed-in account is required.');
    }
    _assertProviderWritesEnabled(requiresIdentityRegistration: false);
    return _enqueueMutation(uid, 'provider-list:$id', (generation) {
      return _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'provider_lists',
        key: _cacheKey(uid, 'provider_lists'),
        updateState: (current) => current.copyWith(
          providerLists:
              current.providerLists.where((item) => item.id != id).toList(),
        ),
        serialize: (current) => jsonEncode(
          current.providerLists.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => current
            .where((value) => value is! Map || value['id'] != id)
            .toList(),
        rethrowRemoteErrors: true,
        rethrowWhenCacheBlocked: true,
        action: (dio) => _providerApiFor(dio).deleteList(id),
      );
    });
  }

  ProviderApiRepository _providerApiFor(Dio dio) {
    final featureGate = ref.read(providerApiFeatureGateProvider);
    return ProviderApiRepository(dio: dio, featureGate: featureGate);
  }

  void _assertProviderWritesEnabled({
    bool requiresIdentityRegistration = true,
  }) {
    final featureGate = ref.read(providerApiFeatureGateProvider);
    if (!ref.read(remoteSyncEnabledProvider)) {
      throw const ProviderApiFeatureDisabledException(
        'Provider-aware writes require an authenticated backend connection.',
      );
    }
    if (!featureGate.userWritesEnabled) {
      throw ProviderApiFeatureDisabledException(featureGate.userWriteStatus);
    }
    if (requiresIdentityRegistration &&
        !featureGate.identityRegistrationEnabled) {
      throw const ProviderApiFeatureDisabledException(
        'Provider identity registration is disabled until database/index readiness is confirmed.',
      );
    }
  }

  Future<void> createCustomList(String title, String description) async {
    final uid = _uid;
    if (uid == null) return;
    final newList = CustomList(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_customListIdSequence++}',
      title: title.trim(),
      description: description.trim(),
      movieIds: [],
    );
    return _enqueueMutation(uid, 'custom-list:${newList.id}', (generation) {
      return _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'custom_lists',
        key: _cacheKey(uid, 'custom_lists'),
        updateState: (current) => current.copyWith(
          customLists: [
            ...current.customLists.where((item) => item.id != newList.id),
            newList,
          ],
        ),
        serialize: (current) => jsonEncode(
          current.customLists.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => [
          ...current.where(
            (value) => value is! Map || value['id'] != newList.id,
          ),
          newList.toJson(),
        ],
        action: (dio) => dio.post(
          '/api/v1/lists',
          data: newList.toJson(),
          options: _authenticatedOptions,
        ),
      );
    });
  }

  Future<void> deleteCustomList(String id) async {
    final uid = _uid;
    if (uid == null) return;
    return _enqueueMutation(uid, 'custom-list:$id', (generation) {
      return _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'custom_lists',
        key: _cacheKey(uid, 'custom_lists'),
        updateState: (current) => current.copyWith(
          customLists:
              current.customLists.where((list) => list.id != id).toList(),
        ),
        serialize: (current) => jsonEncode(
          current.customLists.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => current
            .where((value) => value is! Map || value['id'] != id)
            .toList(),
        action: (dio) => dio.delete(
          '/api/v1/lists/$id',
          options: _authenticatedOptions,
        ),
      );
    });
  }

  Future<void> toggleMovieInList(String listId, int movieId) async {
    final uid = _uid;
    if (uid == null) return;
    return _enqueueMutation(uid, 'custom-list:$listId', (generation) async {
      CustomList? currentList;
      for (final list in state.customLists) {
        if (list.id == listId) {
          currentList = list;
          break;
        }
      }
      if (currentList == null) return;

      final movies = [...currentList.movieIds];
      if (!movies.remove(movieId)) movies.add(movieId);
      final updatedList = CustomList(
        id: currentList.id,
        title: currentList.title,
        description: currentList.description,
        movieIds: movies,
      );
      await _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'custom_lists',
        key: _cacheKey(uid, 'custom_lists'),
        updateState: (current) => current.copyWith(
          customLists: current.customLists
              .map((list) => list.id == listId ? updatedList : list)
              .toList(),
        ),
        serialize: (current) => jsonEncode(
          current.customLists.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => [
          ...current.where(
            (value) => value is! Map || value['id'] != listId,
          ),
          updatedList.toJson(),
        ],
        action: (dio) => dio.post(
          '/api/v1/lists',
          data: updatedList.toJson(),
          options: _authenticatedOptions,
        ),
      );
    });
  }

  Future<void> saveReview(UserReview review) async {
    final uid = _uid;
    if (uid == null) return;
    return _enqueueMutation(uid, 'review:${review.titleId}',
        (generation) async {
      final authState = ref.read(authControllerProvider);
      final reviewData = <String, dynamic>{
        'titleId': review.titleId,
        'verdict': review.verdict.code,
        'rating': review.rating,
        'body': review.body,
        'containsSpoilers': review.containsSpoilers,
        'createdAt': review.createdAt.toIso8601String(),
      };
      if (authState.firebaseUser?.uid == uid) {
        if (authState.profile?.name.isNotEmpty == true) {
          reviewData['name'] = authState.profile!.name;
        }
        if (authState.profile?.username.isNotEmpty == true) {
          reviewData['username'] = authState.profile!.username;
        }
      }

      await _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'reviews',
        key: _cacheKey(uid, 'reviews'),
        updateState: (current) => current.copyWith(
          reviews: {...current.reviews, review.titleId: review},
        ),
        serialize: (current) => jsonEncode(
          current.reviews.values.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => [
          ...current.where(
            (value) => value is! Map || value['titleId'] != review.titleId,
          ),
          review.toJson(),
        ],
        action: (dio) => dio.post(
          '/api/v1/reviews',
          data: reviewData,
          options: _authenticatedOptions,
        ),
      );
    });
  }

  Future<void> deleteReview(int titleId) async {
    final uid = _uid;
    if (uid == null) return;
    return _enqueueMutation(uid, 'review:$titleId', (generation) {
      return _commitRemoteMutation(
        uid: uid,
        generation: generation,
        cacheType: 'reviews',
        key: _cacheKey(uid, 'reviews'),
        updateState: (current) => current.copyWith(
          reviews: {...current.reviews}..remove(titleId),
        ),
        serialize: (current) => jsonEncode(
          current.reviews.values.map((item) => item.toJson()).toList(),
        ),
        updateCachedRecords: (current) => current
            .where(
              (value) => value is! Map || value['titleId'] != titleId,
            )
            .toList(),
        action: (dio) => dio.delete(
          '/api/v1/reviews/$titleId',
          options: _authenticatedOptions,
        ),
      );
    });
  }

  Future<void> togglePollVote(int pollId) async {
    final uid = _uid;
    if (uid == null) return;
    final generation = _restoreGeneration;
    if (!_isCurrentSession(uid, generation)) return;
    return _commitLocalMutation(
      uid: uid,
      generation: generation,
      cacheType: 'poll_votes',
      updateState: (current) {
        final votes = {...current.pollVotes};
        if (!votes.add(pollId)) votes.remove(pollId);
        return current.copyWith(pollVotes: votes);
      },
      serialize: (current) => jsonEncode(current.pollVotes.toList()),
      updateCachedRecords: (current) => _toggleCachedInt(current, pollId),
    );
  }

  Future<void> toggleCommunityLike(int reviewId) async {
    final uid = _uid;
    if (uid == null) return;
    final generation = _restoreGeneration;
    if (!_isCurrentSession(uid, generation)) return;
    return _commitLocalMutation(
      uid: uid,
      generation: generation,
      cacheType: 'likes',
      updateState: (current) {
        final likes = {...current.likedCommunityReviews};
        if (!likes.add(reviewId)) likes.remove(reviewId);
        return current.copyWith(likedCommunityReviews: likes);
      },
      serialize: (current) =>
          jsonEncode(current.likedCommunityReviews.toList()),
      updateCachedRecords: (current) => _toggleCachedInt(current, reviewId),
    );
  }

  List<dynamic> _toggleCachedInt(List<dynamic> current, int id) {
    final values = <int>{};
    for (final value in current) {
      if (value is! num || !value.isFinite || value != value.toInt()) {
        throw const FormatException('Cached account data is invalid.');
      }
      values.add(value.toInt());
    }
    if (!values.add(id)) values.remove(id);
    return values.toList();
  }

  Options get _authenticatedOptions =>
      Options(extra: const {'requiresFirebaseAuth': true});

  Future<void> _enqueueMutation(
    String uid,
    String operationKey,
    Future<void> Function(int generation) mutation,
  ) {
    final generation = _restoreGeneration;
    final restoreBarrier = _restoreBarrierFor(uid, generation);
    final queueKey = '$uid:$operationKey';
    final previous = _mutationQueues[queueKey] ?? Future<void>.value();
    final operation = previous.then((_) async {
      final restored = await restoreBarrier;
      if (restored && _isCurrentSession(uid, generation)) {
        await mutation(generation);
      }
    });
    final tail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Account mutation failed (${error.runtimeType}).');
      },
    );
    _mutationQueues[queueKey] = tail;
    unawaited(tail.then((_) {
      if (identical(_mutationQueues[queueKey], tail)) {
        _mutationQueues.remove(queueKey);
      }
    }));
    return operation;
  }

  Future<void> _enqueueCacheWrite(
    String uid,
    String key,
    Future<void> Function() write,
  ) {
    final queueKey = '$uid:$key';
    final previous = _cacheWriteQueues[queueKey] ?? Future<void>.value();
    final operation = previous.then((_) => write());
    final tail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Account cache write failed (${error.runtimeType}).');
      },
    );
    _cacheWriteQueues[queueKey] = tail;
    unawaited(tail.then((_) {
      if (identical(_cacheWriteQueues[queueKey], tail)) {
        _cacheWriteQueues.remove(queueKey);
      }
    }));
    return operation;
  }

  Future<void> _commitRemoteMutation({
    required String uid,
    required int generation,
    required String cacheType,
    required String key,
    required AppState Function(AppState current) updateState,
    required String Function(AppState current) serialize,
    required List<dynamic> Function(List<dynamic> current) updateCachedRecords,
    required Future<void> Function(Dio dio) action,
    bool rethrowRemoteErrors = false,
    bool rethrowWhenCacheBlocked = false,
  }) async {
    if (_isCacheBlocked(uid, cacheType)) {
      if (_isCurrentSession(uid, generation)) {
        state =
            state.copyWith(syncError: _cacheRecoveryBlockedMessage(cacheType));
      }
      if (rethrowWhenCacheBlocked) {
        throw StateError(_cacheRecoveryBlockedMessage(cacheType));
      }
      return;
    }
    final remoteSyncEnabled = ref.read(remoteSyncEnabledProvider);
    final preferences = _preferences;
    final firebaseAuth = ref.read(firebaseAuthProvider);
    if (remoteSyncEnabled) {
      try {
        if (!_isCurrentSession(uid, generation)) {
          throw StateError('The active Firebase account changed.');
        }
        await action(ref.read(authenticatedDioProvider(uid)));
      } catch (error) {
        debugPrint('Remote account update failed (${error.runtimeType}).');
        if (_isCurrentSession(uid, generation)) {
          state = state.copyWith(
            syncError: 'The change was not saved. Please try again.',
          );
        }
        if (rethrowRemoteErrors) rethrow;
        return;
      }
    }

    await _enqueueCacheWrite(uid, key, () async {
      if (!_isCurrentSession(uid, generation)) {
        if (remoteSyncEnabled && firebaseAuth.currentUser?.uid != uid) {
          try {
            final raw = await preferences.getString(key);
            final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
            if (decoded is! List) {
              throw const FormatException('Cached account data is invalid.');
            }
            await preferences.setString(
              key,
              jsonEncode(updateCachedRecords(decoded)),
            );
          } catch (error) {
            debugPrint(
              'Inactive account cache update failed (${error.runtimeType}).',
            );
          }
        }
        return;
      }
      final updatedState = updateState(state);
      final value = serialize(updatedState);
      if (!remoteSyncEnabled) {
        try {
          await preferences.setString(key, value);
        } catch (error) {
          debugPrint('Account preference write failed (${error.runtimeType}).');
          if (_isCurrentSession(uid, generation)) {
            state = state.copyWith(
              syncError: 'The change could not be saved on this device.',
            );
          }
          return;
        }
      }

      if (!_isCurrentSession(uid, generation)) return;
      state = updatedState.copyWith(isRestoring: false, clearSyncError: true);
      if (remoteSyncEnabled) {
        try {
          await preferences.setString(key, serialize(state));
        } catch (error) {
          debugPrint('Account preference write failed (${error.runtimeType}).');
          if (_isCurrentSession(uid, generation)) {
            state = state.copyWith(
              syncError:
                  'The change was saved remotely but could not be cached.',
            );
          }
        }
      }
    });
  }

  Future<void> _commitLocalMutation({
    required String uid,
    required int generation,
    required String cacheType,
    required AppState Function(AppState current) updateState,
    required String Function(AppState current) serialize,
    required List<dynamic> Function(List<dynamic> current) updateCachedRecords,
  }) {
    final operation = _applyLocalMutation(
      uid: uid,
      generation: generation,
      cacheType: cacheType,
      updateState: updateState,
      serialize: serialize,
      updateCachedRecords: updateCachedRecords,
    );
    final pending = _pendingLocalMutations.putIfAbsent(uid, () => {});
    final tracked = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Local account mutation failed (${error.runtimeType}).');
      },
    );
    pending.add(tracked);
    unawaited(tracked.then((_) {
      pending.remove(tracked);
      if (pending.isEmpty && identical(_pendingLocalMutations[uid], pending)) {
        _pendingLocalMutations.remove(uid);
      }
    }));
    return operation;
  }

  Future<void> _applyLocalMutation({
    required String uid,
    required int generation,
    required String cacheType,
    required AppState Function(AppState current) updateState,
    required String Function(AppState current) serialize,
    required List<dynamic> Function(List<dynamic> current) updateCachedRecords,
  }) async {
    if (!_isCurrentSession(uid, generation)) return;
    final restored = await _restoreBarrierFor(uid, generation);
    if (!restored) {
      if (!_isActiveUid(uid)) {
        _pendingLocalMutationErrors.putIfAbsent(
          uid,
          () => 'The change could not be saved because account data '
              'could not be restored.',
        );
      }
      return;
    }
    if (_isCacheBlocked(uid, cacheType)) {
      final message = _cacheRecoveryBlockedMessage(cacheType);
      if (_isActiveUid(uid)) {
        state = state.copyWith(syncError: message);
      } else {
        _pendingLocalMutationErrors[uid] = message;
      }
      return;
    }
    final key = _cacheKey(uid, cacheType);
    final preferences = _preferences;
    await _enqueueCacheWrite(uid, key, () async {
      if (!_isCurrentSession(uid, generation)) {
        try {
          final raw = await preferences.getString(key);
          final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
          if (decoded is! List) {
            throw const FormatException('Cached account data is invalid.');
          }
          await preferences.setString(
            key,
            jsonEncode(updateCachedRecords(decoded)),
          );
        } catch (error) {
          debugPrint(
            'Inactive account cache update failed (${error.runtimeType}).',
          );
          _reportLocalMutationFailure(uid, generation);
        }
        return;
      }

      final updatedState = updateState(state);
      try {
        await _preferences.setString(key, serialize(updatedState));
        if (_isCurrentSession(uid, generation)) {
          state =
              updatedState.copyWith(isRestoring: false, clearSyncError: true);
        }
      } catch (error) {
        debugPrint('Account preference write failed (${error.runtimeType}).');
        _reportLocalMutationFailure(uid, generation);
      }
    });
  }

  void _reportLocalMutationFailure(String uid, int generation) {
    const message = 'The change could not be saved on this device.';
    if (_isCurrentSession(uid, generation) ||
        (_isActiveUid(uid) && !state.isRestoring)) {
      state = state.copyWith(syncError: message);
      return;
    }
    _pendingLocalMutationErrors[uid] = message;
  }
}

final appControllerProvider =
    NotifierProvider<AppController, AppState>(AppController.new);
