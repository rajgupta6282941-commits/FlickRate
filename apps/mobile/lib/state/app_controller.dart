import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog_repository.dart';
import '../models/movie_title.dart';
import '../models/review.dart';
import 'auth_controller.dart';

final catalogProvider = FutureProvider<List<MovieTitle>>((ref) {
  return CatalogRepository().trending();
});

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
    this.isRestoring = true,
  });

  final Set<int> watchlistIds;
  final Map<int, UserReview> reviews;
  final Set<int> pollVotes;
  final Set<int> likedCommunityReviews;
  final List<CustomList> customLists;
  final bool isRestoring;

  AppState copyWith({
    Set<int>? watchlistIds,
    Map<int, UserReview>? reviews,
    Set<int>? pollVotes,
    Set<int>? likedCommunityReviews,
    List<CustomList>? customLists,
    bool? isRestoring,
  }) =>
      AppState(
        watchlistIds: watchlistIds ?? this.watchlistIds,
        reviews: reviews ?? this.reviews,
        pollVotes: pollVotes ?? this.pollVotes,
        likedCommunityReviews:
            likedCommunityReviews ?? this.likedCommunityReviews,
        customLists: customLists ?? this.customLists,
        isRestoring: isRestoring ?? this.isRestoring,
      );
}

class AppController extends Notifier<AppState> {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<String?> _safeGet(String key) async {
    try {
      return await _preferences.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeSet(String key, String value) async {
    try {
      await _preferences.setString(key, value);
    } catch (_) {}
  }

  @override
  AppState build() {
    unawaited(_restore());
    return const AppState();
  }

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Future<void> _restore() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        state = const AppState(isRestoring: false);
        return;
      }
      final uid = user.uid;

      final watchlistRaw = await _safeGet('flickrate.watchlist.$uid');
      final reviewsRaw = await _safeGet('flickrate.reviews.$uid');
      final votesRaw = await _safeGet('flickrate.poll_votes.$uid');
      final likesRaw = await _safeGet('flickrate.likes.$uid');
      final listsRaw = await _safeGet('flickrate.custom_lists.$uid');

      var watchlist = (jsonDecode(watchlistRaw ?? '[]') as List<dynamic>)
          .map((value) => (value as num).toInt())
          .toSet();
      final reviewMap = <int, UserReview>{};
      for (final value in jsonDecode(reviewsRaw ?? '[]') as List<dynamic>) {
        if (value is Map<String, dynamic>) {
          final review = UserReview.fromJson(value);
          reviewMap[review.titleId] = review;
        }
      }
      final votes = (jsonDecode(votesRaw ?? '[]') as List<dynamic>)
          .map((value) => (value as num).toInt())
          .toSet();
      final likes = (jsonDecode(likesRaw ?? '[]') as List<dynamic>)
          .map((value) => (value as num).toInt())
          .toSet();
      final customLists = (jsonDecode(listsRaw ?? '[]') as List<dynamic>)
          .map((value) => CustomList.fromJson(value as Map<String, dynamic>))
          .toList();

      try {
        if (apiBaseUrl.isNotEmpty) {
          final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
          final responses = await Future.wait([
            dio.get<Map<String, dynamic>>('/api/v1/watchlist/me',
                options: Options(headers: {'x-firebase-uid': uid})),
            dio.get<Map<String, dynamic>>('/api/v1/reviews/me',
                options: Options(headers: {'x-firebase-uid': uid})),
            dio.get<Map<String, dynamic>>('/api/v1/lists/me',
                options: Options(headers: {'x-firebase-uid': uid})),
          ]);

          final serverWatchlist =
              (responses[0].data?['watchlistIds'] as List<dynamic>? ?? [])
                  .map((v) => (v as num).toInt())
                  .toSet();
          if (serverWatchlist.isNotEmpty) {
            watchlist = serverWatchlist;
            await _safeSet(
                'flickrate.watchlist.$uid', jsonEncode(watchlist.toList()));
          }

          final serverReviews =
              responses[1].data?['reviews'] as List<dynamic>? ?? [];
          if (serverReviews.isNotEmpty) {
            reviewMap.clear();
            for (final r in serverReviews) {
              if (r is Map<String, dynamic>) {
                final review = UserReview(
                  titleId: (r['titleId'] as num).toInt(),
                  verdict: ReviewVerdictCopy.fromCode(r['verdict'] as String?),
                  rating: (r['rating'] as num?)?.toDouble() ?? 4.0,
                  body: r['body'] as String? ?? '',
                  createdAt: r['createdAt'] != null
                      ? DateTime.parse(r['createdAt'] as String)
                      : DateTime.now(),
                  containsSpoilers: r['containsSpoilers'] as bool? ?? false,
                );
                reviewMap[review.titleId] = review;
              }
            }
            await _safeSet(
              'flickrate.reviews.$uid',
              jsonEncode(
                  reviewMap.values.map((item) => item.toJson()).toList()),
            );
          }

          final serverLists =
              responses[2].data?['lists'] as List<dynamic>? ?? [];
          if (serverLists.isNotEmpty) {
            customLists.clear();
            for (final l in serverLists) {
              if (l is Map<String, dynamic>) {
                customLists.add(CustomList.fromJson(l));
              }
            }
            await _safeSet(
              'flickrate.custom_lists.$uid',
              jsonEncode(customLists.map((item) => item.toJson()).toList()),
            );
          }
        }
      } catch (_) {}

      state = AppState(
        watchlistIds: watchlist,
        reviews: reviewMap,
        pollVotes: votes,
        likedCommunityReviews: likes,
        customLists: customLists,
        isRestoring: false,
      );
    } catch (_) {
      state = state.copyWith(isRestoring: false);
    }
  }

  bool isInWatchlist(int titleId) => state.watchlistIds.contains(titleId);

  Future<void> toggleWatchlist(int titleId) async {
    final uid = _uid;
    if (uid == null) return;
    final next = {...state.watchlistIds};
    final adding = next.add(titleId);
    if (!adding) next.remove(titleId);
    state = state.copyWith(watchlistIds: next);
    await _preferences.setString(
        'flickrate.watchlist.$uid', jsonEncode(next.toList()));

    try {
      if (apiBaseUrl.isNotEmpty) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        if (adding) {
          await dio.post('/api/v1/watchlist',
              data: {'titleId': titleId},
              options: Options(headers: {'x-firebase-uid': uid}));
        } else {
          await dio.delete('/api/v1/watchlist/$titleId',
              options: Options(headers: {'x-firebase-uid': uid}));
        }
      }
    } catch (_) {}
  }

  Future<void> createCustomList(String title, String description) async {
    final uid = _uid;
    if (uid == null) return;
    final newList = CustomList(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.trim(),
      description: description.trim(),
      movieIds: [],
    );
    final next = [...state.customLists, newList];
    state = state.copyWith(customLists: next);
    await _safeSet(
      'flickrate.custom_lists.$uid',
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );

    try {
      if (apiBaseUrl.isNotEmpty) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        await dio.post('/api/v1/lists',
            data: newList.toJson(),
            options: Options(headers: {'x-firebase-uid': uid}));
      }
    } catch (_) {}
  }

  Future<void> deleteCustomList(String id) async {
    final uid = _uid;
    if (uid == null) return;
    final next = state.customLists.where((l) => l.id != id).toList();
    state = state.copyWith(customLists: next);
    await _safeSet(
      'flickrate.custom_lists.$uid',
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );

    try {
      if (apiBaseUrl.isNotEmpty) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        await dio.delete('/api/v1/lists/$id',
            options: Options(headers: {'x-firebase-uid': uid}));
      }
    } catch (_) {}
  }

  Future<void> toggleMovieInList(String listId, int movieId) async {
    final uid = _uid;
    if (uid == null) return;
    CustomList? targetList;
    final next = state.customLists.map((list) {
      if (list.id == listId) {
        final movies = [...list.movieIds];
        if (movies.contains(movieId)) {
          movies.remove(movieId);
        } else {
          movies.add(movieId);
        }
        targetList = CustomList(
            id: list.id,
            title: list.title,
            description: list.description,
            movieIds: movies);
        return targetList!;
      }
      return list;
    }).toList();
    state = state.copyWith(customLists: next);
    await _safeSet(
      'flickrate.custom_lists.$uid',
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );

    try {
      if (apiBaseUrl.isNotEmpty && targetList != null) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        await dio.post('/api/v1/lists',
            data: targetList!.toJson(),
            options: Options(headers: {'x-firebase-uid': uid}));
      }
    } catch (_) {}
  }

  Future<void> saveReview(UserReview review) async {
    final next = {...state.reviews, review.titleId: review};
    state = state.copyWith(reviews: next);
    await _safeSet(
      'flickrate.reviews',
      jsonEncode(next.values.map((item) => item.toJson()).toList()),
    );

    try {
      final user = FirebaseAuth.instance.currentUser;
      final authState = ref.read(authControllerProvider);
      if (user != null && apiBaseUrl.isNotEmpty) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        final reviewData = <String, dynamic>{
          'titleId': review.titleId,
          'verdict': review.verdict.code,
          'rating': review.rating,
          'body': review.body,
          'containsSpoilers': review.containsSpoilers,
          'createdAt': review.createdAt.toIso8601String(),
        };
        if (authState.profile?.name != null &&
            authState.profile!.name.isNotEmpty) {
          reviewData['name'] = authState.profile!.name;
        }
        if (authState.profile?.username != null &&
            authState.profile!.username.isNotEmpty) {
          reviewData['username'] = authState.profile!.username;
        }

        await dio.post('/api/v1/reviews',
            data: reviewData,
            options: Options(headers: {'x-firebase-uid': user.uid}));
      }
    } catch (_) {}
  }

  Future<void> deleteReview(int titleId) async {
    final next = {...state.reviews}..remove(titleId);
    state = state.copyWith(reviews: next);
    await _safeSet(
      'flickrate.reviews',
      jsonEncode(next.values.map((item) => item.toJson()).toList()),
    );

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && apiBaseUrl.isNotEmpty) {
        final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
        await dio.delete('/api/v1/reviews/$titleId',
            options: Options(headers: {'x-firebase-uid': user.uid}));
      }
    } catch (_) {}
  }

  Future<void> togglePollVote(int pollId) async {
    final next = {...state.pollVotes};
    if (!next.add(pollId)) next.remove(pollId);
    state = state.copyWith(pollVotes: next);
    await _safeSet('flickrate.poll_votes', jsonEncode(next.toList()));
  }

  Future<void> toggleCommunityLike(int reviewId) async {
    final next = {...state.likedCommunityReviews};
    if (!next.add(reviewId)) next.remove(reviewId);
    state = state.copyWith(likedCommunityReviews: next);
    await _safeSet('flickrate.likes', jsonEncode(next.toList()));
  }
}

final appControllerProvider =
    NotifierProvider<AppController, AppState>(AppController.new);
