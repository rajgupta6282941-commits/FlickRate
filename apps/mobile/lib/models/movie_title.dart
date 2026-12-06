import 'title_identity.dart';

class MovieTitle {
  const MovieTitle({
    required this.id,
    required this.title,
    required this.overview,
    required this.releaseYear,
    required this.genres,
    required this.mediaType,
    this.posterPath,
    this.backdropPath,
    this.tmdbRating = 0,
    this.runtimeMinutes,
    this.originalLanguage,
    this.isIndian = false,
    this.identity,
    this.canonicalTitleId,
  });

  final int id;
  final String title;
  final String overview;
  final int releaseYear;
  final List<String> genres;
  final String mediaType;
  final String? posterPath;
  final String? backdropPath;
  final double tmdbRating;
  final int? runtimeMinutes;
  final String? originalLanguage;
  final bool isIndian;
  final TitleIdentity? identity;
  final String? canonicalTitleId;

  bool get isProviderAware => identity != null;

  String get catalogKey => identity?.key ?? 'legacy:$mediaType:$id';

  String get posterUrl => _imageUrl(posterPath, size: 'w500');
  String get backdropUrl => _imageUrl(backdropPath, size: 'w1280');
  String get mediaLabel => mediaType == 'tv' ? 'SERIES' : 'MOVIE';

  static String _imageUrl(String? path, {required String size}) {
    if (path == null) return '';
    final trimmed = path.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('//')) {
      return 'https:$trimmed';
    }
    if (trimmed.startsWith('/')) {
      return 'https://image.tmdb.org/t/p/$size$trimmed';
    }
    return 'https://image.tmdb.org/t/p/$size/$trimmed';
  }

  factory MovieTitle.fromTmdb(Map<String, dynamic> json) {
    final mediaType = (json['media_type'] as String?) ?? 'movie';
    final rawDate =
        (json['release_date'] ?? json['first_air_date']) as String? ?? '';
    final year =
        rawDate.length >= 4 ? int.tryParse(rawDate.substring(0, 4)) ?? 0 : 0;
    final genres = (json['genres'] as List<dynamic>?)
            ?.map((item) => item is Map<String, dynamic>
                ? item['name'] as String? ?? ''
                : '')
            .where((item) => item.isNotEmpty)
            .toList() ??
        <String>[];
    final genreIds = (json['genre_ids'] as List<dynamic>?) ?? const [];
    final mappedGenres = genres.isNotEmpty
        ? genres
        : genreIds
            .map((id) => _genreName(id))
            .where((s) => s.isNotEmpty)
            .toList();

    return MovieTitle(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? json['name'] ?? 'Untitled') as String,
      overview: json['overview'] as String? ?? '',
      releaseYear: year,
      genres: mappedGenres,
      mediaType: mediaType == 'tv' ? 'tv' : 'movie',
      posterPath: json['poster_path'] as String?,
      backdropPath: json['backdrop_path'] as String?,
      tmdbRating: (json['vote_average'] as num?)?.toDouble() ?? 0,
      runtimeMinutes: (json['runtime'] as num?)?.toInt(),
      originalLanguage: json['original_language'] as String?,
      isIndian: ((json['origin_country'] as List<dynamic>?)?.contains('IN') ??
              false) ||
          const {'hi', 'ta', 'te', 'ml', 'kn', 'bn', 'mr'}
              .contains(json['original_language']),
    );
  }

  factory MovieTitle.fromFrameXtv(Map<String, dynamic> json) {
    final type =
        (json['type'] as String?) ?? (json['media_type'] as String?) ?? 'movie';
    final rawYear = json['year']?.toString() ?? '';
    final year = int.tryParse(rawYear) ?? 0;
    final poster = (json['poster'] as String?) ??
        (json['image'] as String?) ??
        (json['poster_path'] as String?);
    final backdrop =
        (json['backdrop'] as String?) ?? (json['backdrop_path'] as String?);
    final rating = double.tryParse(json['rating']?.toString() ?? '') ??
        (json['vote_average'] as num?)?.toDouble() ??
        0.0;

    return MovieTitle(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: (json['title'] ?? json['name'] ?? 'Untitled') as String,
      overview: (json['overview'] as String?) ?? '',
      releaseYear: year,
      genres: const [],
      mediaType: type == 'tv' ? 'tv' : 'movie',
      posterPath: poster,
      backdropPath: backdrop,
      tmdbRating: rating,
      originalLanguage: 'en',
    );
  }

  factory MovieTitle.fromProviderV2(Map<String, dynamic> json) {
    final identity = TitleIdentity.fromJson(json['identity']);
    return _fromProviderFields(
      json,
      identity: identity,
      canonicalTitleId: json['canonicalTitleId'] as String?,
    );
  }

  factory MovieTitle.fromProviderV2Details(Map<String, dynamic> json) {
    final detailFields = json['details'];
    if (detailFields is! Map<String, dynamic>) {
      throw const FormatException('Provider title details are malformed.');
    }
    return _fromProviderFields(
      detailFields,
      identity: TitleIdentity.fromJson(
        detailFields['identity'] ?? json['identity'],
      ),
      canonicalTitleId: json['canonicalTitleId'] as String?,
    );
  }

  static MovieTitle _fromProviderFields(
    Map<String, dynamic> json, {
    required TitleIdentity identity,
    String? canonicalTitleId,
  }) {
    final title = json['title'];
    final overview = json['overview'];
    final releaseDate = json['releaseDate'];
    final posterPath = json['posterPath'];
    final backdropPath = json['backdropPath'];
    final rating = json['rating'];
    final genres = json['genres'];
    if (title is! String ||
        title.trim().isEmpty ||
        (overview != null && overview is! String) ||
        (releaseDate != null && releaseDate is! String) ||
        (posterPath != null && posterPath is! String) ||
        (backdropPath != null && backdropPath is! String) ||
        (rating != null && rating is! num) ||
        (genres != null &&
            (genres is! List || !genres.every((value) => value is String))) ||
        (canonicalTitleId != null && canonicalTitleId.isEmpty)) {
      throw const FormatException('Provider title data is malformed.');
    }
    final date = releaseDate as String? ?? '';
    final year = date.length >= 4 ? int.tryParse(date.substring(0, 4)) ?? 0 : 0;
    final legacyDisplayId = identity.providerIdType == 'number'
        ? int.tryParse(identity.providerId) ?? 0
        : 0;

    return MovieTitle(
      id: legacyDisplayId,
      title: title,
      overview: overview as String? ?? '',
      releaseYear: year,
      genres: (genres as List<dynamic>? ?? const []).cast<String>(),
      mediaType: identity.mediaType,
      posterPath: posterPath as String?,
      backdropPath: backdropPath as String?,
      tmdbRating: (rating as num?)?.toDouble() ?? 0,
      originalLanguage: json['originalLanguage'] as String?,
      identity: identity,
      canonicalTitleId: canonicalTitleId,
    );
  }

  static String _genreName(dynamic id) {
    const genres = <int, String>{
      28: 'Action',
      12: 'Adventure',
      16: 'Animation',
      35: 'Comedy',
      80: 'Crime',
      99: 'Documentary',
      18: 'Drama',
      14: 'Fantasy',
      27: 'Horror',
      9648: 'Mystery',
      10749: 'Romance',
      878: 'Sci-Fi',
      53: 'Thriller',
      10752: 'War',
      37: 'Western',
      10759: 'Action & Adventure',
      10765: 'Sci-Fi & Fantasy',
    };
    return genres[(id as num?)?.toInt()] ?? '';
  }
}
