import 'package:flutter_test/flutter_test.dart';
import 'package:flickrate_mobile/models/review.dart';

void main() {
  group('Review verdicts', () {
    test('every verdict has a stable, unique backend code', () {
      final codes = ReviewVerdict.values.map((value) => value.code).toList();
      expect(codes.toSet().length, ReviewVerdict.values.length);
      expect(codes, contains('goated_fr'));
      expect(codes, contains('skip_kar_bhai'));
    });

    test('unknown code safely falls back to one-time watch', () {
      expect(ReviewVerdictCopy.fromCode('unknown'), ReviewVerdict.oneTimeWatch);
    });

    test('review JSON round trip preserves user content and spoiler flag', () {
      final original = UserReview(
        titleId: 872585,
        verdict: ReviewVerdict.absoluteCinema,
        rating: 4.5,
        body: 'The sound design is unreal.',
        createdAt: DateTime.utc(2026, 12, 5, 12),
        containsSpoilers: true,
      );
      final restored = UserReview.fromJson(original.toJson());

      expect(restored.titleId, original.titleId);
      expect(restored.verdict, original.verdict);
      expect(restored.rating, original.rating);
      expect(restored.body, original.body);
      expect(restored.containsSpoilers, isTrue);
    });
  });
}
