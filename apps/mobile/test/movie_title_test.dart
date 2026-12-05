import 'package:flutter_test/flutter_test.dart';
import 'package:flickrate_mobile/models/movie_title.dart';

void main() {
  test('TMDB movie payload maps to a FlickRate title', () {
    final movie = MovieTitle.fromTmdb({
      'id': 872585,
      'media_type': 'movie',
      'title': 'Oppenheimer',
      'overview': 'A physicist leads a historic scientific project.',
      'release_date': '2023-07-21',
      'poster_path': '/poster.jpg',
      'vote_average': 8.1,
      'genre_ids': [18, 36],
      'original_language': 'en',
    });

    expect(movie.id, 872585);
    expect(movie.title, 'Oppenheimer');
    expect(movie.releaseYear, 2023);
    expect(movie.mediaType, 'movie');
    expect(movie.posterUrl, 'https://image.tmdb.org/t/p/w500/poster.jpg');
    expect(movie.genres, contains('Drama'));
  });

  test('Indian original languages are marked as Indian titles', () {
    final movie = MovieTitle.fromTmdb({
      'id': 1,
      'media_type': 'movie',
      'title': 'Sample Hindi film',
      'original_language': 'hi',
      'release_date': '2020-01-01',
    });
    expect(movie.isIndian, isTrue);
  });
}
