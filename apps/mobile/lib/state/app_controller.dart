import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog_repository.dart';
import '../models/movie_title.dart';
import '../models/review.dart';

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

  @override
  AppState build() {
    unawaited(_restore());
    return const AppState();
  }

  Future<void> _restore() async {
    try {
      final watchlistRaw = await _preferences.getString('flickrate.watchlist');
      final reviewsRaw = await _preferences.getString('flickrate.reviews');
      final votesRaw = await _preferences.getString('flickrate.poll_votes');
      final likesRaw = await _preferences.getString('flickrate.likes');
      final listsRaw = await _preferences.getString('flickrate.custom_lists');

      final watchlist = (jsonDecode(watchlistRaw ?? '[]') as List<dynamic>)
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

      state = state.copyWith(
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
    final next = {...state.watchlistIds};
    if (!next.add(titleId)) next.remove(titleId);
    state = state.copyWith(watchlistIds: next);
    await _preferences.setString(
        'flickrate.watchlist', jsonEncode(next.toList()));
  }

  Future<void> createCustomList(String title, String description) async {
    final newList = CustomList(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.trim(),
      description: description.trim(),
      movieIds: [],
    );
    final next = [...state.customLists, newList];
    state = state.copyWith(customLists: next);
    await _preferences.setString(
      'flickrate.custom_lists',
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> deleteCustomList(String id) async {
    final next = state.customLists.where((l) => l.id != id).toList();
    state = state.copyWith(customLists: next);
    await _preferences.setString(
      'flickrate.custom_lists',
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> toggleMovieInList(String listId, int movieId) async {
    final next = state.customLists.map((list) {
      if (list.id == listId) {
        final movies = [...list.movieIds];
        if (movies.contains(movieId)) {
          movies.remove(movieId);
        } else {
          movies.add(movieId);
        }
        return CustomList(
            id: list.id,
            title: list.title,
            description: list.description,
            movieIds: movies);
      }
      return list;
    }).toList();
    state = state.copyWith(customLists: next);
    await _preferences.setString(
      'flickrate.custom_lists',
      jsonEncode(next.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> saveReview(UserReview review) async {
    final next = {...state.reviews, review.titleId: review};
    state = state.copyWith(reviews: next);
    await _preferences.setString(
      'flickrate.reviews',
      jsonEncode(next.values.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> deleteReview(int titleId) async {
    final next = {...state.reviews}..remove(titleId);
    state = state.copyWith(reviews: next);
    await _preferences.setString(
      'flickrate.reviews',
      jsonEncode(next.values.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> togglePollVote(int pollId) async {
    final next = {...state.pollVotes};
    if (!next.add(pollId)) next.remove(pollId);
    state = state.copyWith(pollVotes: next);
    await _preferences.setString(
        'flickrate.poll_votes', jsonEncode(next.toList()));
  }

  Future<void> toggleCommunityLike(int reviewId) async {
    final next = {...state.likedCommunityReviews};
    if (!next.add(reviewId)) next.remove(reviewId);
    state = state.copyWith(likedCommunityReviews: next);
    await _preferences.setString('flickrate.likes', jsonEncode(next.toList()));
  }
}

final appControllerProvider =
    NotifierProvider<AppController, AppState>(AppController.new);
