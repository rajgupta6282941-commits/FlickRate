import 'review.dart';
import 'title_identity.dart';

class ProviderUserReview {
  const ProviderUserReview({
    required this.canonicalTitleId,
    required this.identity,
    required this.verdict,
    required this.rating,
    required this.body,
    required this.createdAt,
    this.containsSpoilers = false,
  });

  final String canonicalTitleId;
  final TitleIdentity identity;
  final ReviewVerdict verdict;
  final double rating;
  final String body;
  final DateTime createdAt;
  final bool containsSpoilers;

  factory ProviderUserReview.fromJson(Map<String, dynamic> json) {
    final canonicalTitleId = json['canonicalTitleId'];
    final verdict = json['verdict'];
    final rating = json['rating'];
    final body = json['body'];
    final createdAt = json['createdAt'];
    final containsSpoilers = json['containsSpoilers'];
    if (canonicalTitleId is! String ||
        canonicalTitleId.isEmpty ||
        verdict is! String ||
        rating is! num ||
        !rating.isFinite ||
        (body != null && body is! String) ||
        createdAt is! String ||
        (containsSpoilers != null && containsSpoilers is! bool)) {
      throw const FormatException('Provider review response is malformed.');
    }
    return ProviderUserReview(
      canonicalTitleId: canonicalTitleId,
      identity: TitleIdentity.fromJson(json['identity']),
      verdict: ReviewVerdictCopy.fromCode(verdict),
      rating: rating.toDouble(),
      body: body as String? ?? '',
      createdAt: DateTime.tryParse(createdAt) ??
          (throw const FormatException('Provider review date is invalid.')),
      containsSpoilers: containsSpoilers as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'canonicalTitleId': canonicalTitleId,
        'identity': identity.toJson(),
        'verdict': verdict.code,
        'rating': rating,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'containsSpoilers': containsSpoilers,
      };
}

class ProviderCustomList {
  const ProviderCustomList({
    required this.id,
    required this.title,
    required this.description,
    required this.items,
  });

  final String id;
  final String title;
  final String description;
  final List<ProviderListItem> items;

  factory ProviderCustomList.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final description = json['description'];
    final items = json['items'];
    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        description is! String ||
        items is! List) {
      throw const FormatException('Provider custom list is malformed.');
    }
    return ProviderCustomList(
      id: id,
      title: title,
      description: description,
      items: items.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Provider list item is malformed.');
        }
        return ProviderListItem.fromJson(item);
      }).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'items': items.map((item) => item.toJson()).toList(),
      };
}

class ProviderListItem {
  const ProviderListItem({
    required this.canonicalTitleId,
    required this.identity,
  });

  final String canonicalTitleId;
  final TitleIdentity identity;

  factory ProviderListItem.fromJson(Map<String, dynamic> json) {
    final canonicalTitleId = json['canonicalTitleId'];
    if (canonicalTitleId is! String || canonicalTitleId.isEmpty) {
      throw const FormatException('Provider list item identity is missing.');
    }
    return ProviderListItem(
      canonicalTitleId: canonicalTitleId,
      identity: TitleIdentity.fromJson(json['identity']),
    );
  }

  Map<String, dynamic> toJson() => {
        'canonicalTitleId': canonicalTitleId,
        'identity': identity.toJson(),
      };
}

class ProviderWatchlistItem {
  const ProviderWatchlistItem({
    required this.canonicalTitleId,
    required this.identity,
    required this.addedAt,
  });

  final String canonicalTitleId;
  final TitleIdentity identity;
  final DateTime? addedAt;

  factory ProviderWatchlistItem.fromJson(Map<String, dynamic> json) {
    final canonicalTitleId = json['canonicalTitleId'];
    final addedAt = json['addedAt'];
    if (canonicalTitleId is! String ||
        canonicalTitleId.isEmpty ||
        (addedAt != null && addedAt is! String)) {
      throw const FormatException('Provider watchlist item is malformed.');
    }
    return ProviderWatchlistItem(
      canonicalTitleId: canonicalTitleId,
      identity: TitleIdentity.fromJson(json['identity']),
      addedAt: addedAt is String ? DateTime.tryParse(addedAt) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'canonicalTitleId': canonicalTitleId,
        'identity': identity.toJson(),
        if (addedAt != null) 'addedAt': addedAt!.toIso8601String(),
      };
}
