enum ReviewVerdict {
  goatedFr,
  absoluteCinema,
  peakContent,
  hiddenGem,
  dilSeRecommended,
  worthTheHype,
  timepassProMax,
  oneTimeWatch,
  midAf,
  overhypedBro,
  disappointing,
  skipKarBhai,
}

extension ReviewVerdictCopy on ReviewVerdict {
  String get code => switch (this) {
        ReviewVerdict.goatedFr => 'goated_fr',
        ReviewVerdict.absoluteCinema => 'absolute_cinema',
        ReviewVerdict.peakContent => 'peak_content',
        ReviewVerdict.hiddenGem => 'hidden_gem',
        ReviewVerdict.dilSeRecommended => 'dil_se_recommended',
        ReviewVerdict.worthTheHype => 'worth_the_hype',
        ReviewVerdict.timepassProMax => 'timepass_pro_max',
        ReviewVerdict.oneTimeWatch => 'one_time_watch',
        ReviewVerdict.midAf => 'mid_af',
        ReviewVerdict.overhypedBro => 'overhyped_bro',
        ReviewVerdict.disappointing => 'disappointing',
        ReviewVerdict.skipKarBhai => 'skip_kar_bhai',
      };

  String get label => switch (this) {
        ReviewVerdict.goatedFr => 'GOATED FR',
        ReviewVerdict.absoluteCinema => 'ABSOLUTE CINEMA',
        ReviewVerdict.peakContent => 'PEAK CONTENT',
        ReviewVerdict.hiddenGem => 'HIDDEN GEM',
        ReviewVerdict.dilSeRecommended => 'DIL SE RECOMMENDED',
        ReviewVerdict.worthTheHype => 'WORTH THE HYPE',
        ReviewVerdict.timepassProMax => 'TIMEPASS PRO MAX',
        ReviewVerdict.oneTimeWatch => 'ONE-TIME WATCH',
        ReviewVerdict.midAf => 'MID AF',
        ReviewVerdict.overhypedBro => 'OVERHYPED BRO',
        ReviewVerdict.disappointing => 'KYA HI DEKH LIYA',
        ReviewVerdict.skipKarBhai => 'SKIP KAR BHAI',
      };

  String get emoji => switch (this) {
        ReviewVerdict.goatedFr => '🐐',
        ReviewVerdict.absoluteCinema => '🎬',
        ReviewVerdict.peakContent => '🔥',
        ReviewVerdict.hiddenGem => '💎',
        ReviewVerdict.dilSeRecommended => '❤️',
        ReviewVerdict.worthTheHype => '👀',
        ReviewVerdict.timepassProMax => '🍿',
        ReviewVerdict.oneTimeWatch => '😐',
        ReviewVerdict.midAf => '🥱',
        ReviewVerdict.overhypedBro => '📢',
        ReviewVerdict.disappointing => '💀',
        ReviewVerdict.skipKarBhai => '🚮',
      };

  String get description => switch (this) {
        ReviewVerdict.goatedFr => 'Instant classic. No debate.',
        ReviewVerdict.absoluteCinema =>
          'Craft, story, visuals — everything clicks.',
        ReviewVerdict.peakContent =>
          'Top-tier entertainment from start to end.',
        ReviewVerdict.hiddenGem => 'Criminally under-watched. Put people on.',
        ReviewVerdict.dilSeRecommended =>
          'Loved it. Sending everyone your way.',
        ReviewVerdict.worthTheHype => 'The hype actually makes sense.',
        ReviewVerdict.timepassProMax => 'A fun ride for the vibes.',
        ReviewVerdict.oneTimeWatch => 'Glad I watched it. Once was enough.',
        ReviewVerdict.midAf => 'Not bad, not memorable either.',
        ReviewVerdict.overhypedBro => 'The hype did more than the movie.',
        ReviewVerdict.disappointing => 'Went in excited. Left confused.',
        ReviewVerdict.skipKarBhai => 'Save your time and your popcorn.',
      };

  static ReviewVerdict fromCode(String? code) =>
      ReviewVerdict.values.firstWhere(
        (value) => value.code == code,
        orElse: () => ReviewVerdict.oneTimeWatch,
      );
}

class UserReview {
  const UserReview({
    required this.titleId,
    required this.verdict,
    required this.rating,
    required this.body,
    required this.createdAt,
    this.containsSpoilers = false,
  });

  final int titleId;
  final ReviewVerdict verdict;
  final double rating;
  final String body;
  final DateTime createdAt;
  final bool containsSpoilers;

  Map<String, dynamic> toJson() => {
        'titleId': titleId,
        'verdict': verdict.code,
        'rating': rating,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'containsSpoilers': containsSpoilers,
      };

  factory UserReview.fromJson(Map<String, dynamic> json) => UserReview(
        titleId: (json['titleId'] as num).toInt(),
        verdict: ReviewVerdictCopy.fromCode(json['verdict'] as String?),
        rating: (json['rating'] as num).toDouble(),
        body: json['body'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        containsSpoilers: json['containsSpoilers'] as bool? ?? false,
      );
}
