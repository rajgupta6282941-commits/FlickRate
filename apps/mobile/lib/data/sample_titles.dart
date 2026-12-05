import '../models/movie_title.dart';

/// Curated real-title fallback catalog. Metadata and poster paths are TMDB records;
/// live catalogue/search results are fetched from the backend when configured.
const sampleTitles = <MovieTitle>[
  MovieTitle(
    id: 693134,
    title: 'Dune: Part Two',
    releaseYear: 2024,
    overview:
        'Paul Atreides unites with Chani and the Fremen while seeking revenge against the conspirators who destroyed his family.',
    genres: ['Sci-Fi', 'Adventure', 'Drama'],
    mediaType: 'movie',
    posterPath: '/1pdfLvkbY9ohJlCjQH2CZjjYVvJ.jpg',
    backdropPath: '/xOMo8BRK7PfcJv9JCnx7s5hj0PX.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 872585,
    title: 'Oppenheimer',
    releaseYear: 2023,
    overview:
        'The story of J. Robert Oppenheimer and his role in the development of the atomic bomb.',
    genres: ['Drama', 'History', 'Thriller'],
    mediaType: 'movie',
    posterPath: '/ptpr0kGAckfQkJeJIt8st5dglvd.jpg',
    backdropPath: '/fm6KqXpk3M2HVveHwCrBSSBaO0V.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 346698,
    title: 'Barbie',
    releaseYear: 2023,
    overview:
        'Barbie and Ken leave their perfect world and discover the joys and complications of life in the real world.',
    genres: ['Comedy', 'Adventure', 'Fantasy'],
    mediaType: 'movie',
    posterPath: '/iuFNMS8U5cb6xfzi51Dbkovj7vM.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 569094,
    title: 'Spider-Man: Across the Spider-Verse',
    releaseYear: 2023,
    overview:
        'Miles Morales travels across the Multiverse and meets a team of Spider-People charged with protecting it.',
    genres: ['Animation', 'Action', 'Adventure'],
    mediaType: 'movie',
    posterPath: '/8Vt6mWEReuy4Of61Lnj5Xj0E3t.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 545611,
    title: 'Everything Everywhere All at Once',
    releaseYear: 2022,
    overview:
        'An exhausted laundromat owner is swept into an adventure across the multiverse to save existence.',
    genres: ['Action', 'Adventure', 'Sci-Fi'],
    mediaType: 'movie',
    posterPath: '/w3LxiVYdWWJgFh7HiS9d6Y5bBzH.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 157336,
    title: 'Interstellar',
    releaseYear: 2014,
    overview:
        'A team of explorers travels beyond this galaxy to discover whether mankind has a future among the stars.',
    genres: ['Adventure', 'Drama', 'Sci-Fi'],
    mediaType: 'movie',
    posterPath: '/gEU2QniE6E77NI6lCU6MxlNBvIx.jpg',
    backdropPath: '/xJHokMbljvjADYdit5fK5VQsXEG.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 27205,
    title: 'Inception',
    releaseYear: 2010,
    overview:
        'A skilled thief who steals secrets through dream-sharing technology is given a chance to have his past crimes erased.',
    genres: ['Action', 'Sci-Fi', 'Adventure'],
    mediaType: 'movie',
    posterPath: '/oYuLEt3zVCKq57qu2F8dT7NIa6f.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 155,
    title: 'The Dark Knight',
    releaseYear: 2008,
    overview:
        'Batman faces the Joker, a criminal mastermind who plunges Gotham into anarchy.',
    genres: ['Action', 'Crime', 'Drama'],
    mediaType: 'movie',
    posterPath: '/qJ2tW6WMUDux911r6m7haRef0WH.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 496243,
    title: 'Parasite',
    releaseYear: 2019,
    overview:
        'The struggling Kim family gradually infiltrates the household of the wealthy Park family.',
    genres: ['Thriller', 'Drama', 'Comedy'],
    mediaType: 'movie',
    posterPath: '/7IiTTgloJzvGI1TAYymCfbfl3vT.jpg',
    originalLanguage: 'ko',
  ),
  MovieTitle(
    id: 579974,
    title: 'RRR',
    releaseYear: 2022,
    overview:
        'A fearless warrior and a determined force officer form an unlikely friendship in a fictional story set in the 1920s.',
    genres: ['Action', 'Drama'],
    mediaType: 'movie',
    posterPath: '/wE0I6efAW4cDDmZQWtwZMOW44EJ.jpg',
    originalLanguage: 'te',
    isIndian: true,
  ),
  MovieTitle(
    id: 20453,
    title: '3 Idiots',
    releaseYear: 2009,
    overview:
        'Two friends search for their missing college companion and revisit memories of their student days.',
    genres: ['Comedy', 'Drama'],
    mediaType: 'movie',
    posterPath: '/66A9MqXOyVFCssoloscw79z8Tew.jpg',
    originalLanguage: 'hi',
    isIndian: true,
  ),
  MovieTitle(
    id: 360814,
    title: 'Dangal',
    releaseYear: 2016,
    overview:
        'A former wrestler trains his daughters to become competitive wrestlers and challenge expectations.',
    genres: ['Drama', 'Family', 'Sport'],
    mediaType: 'movie',
    posterPath: '/cJRPOLEeyFLOJVvcke8d7c3E0gL.jpg',
    originalLanguage: 'hi',
    isIndian: true,
  ),
  MovieTitle(
    id: 372058,
    title: 'Your Name.',
    releaseYear: 2016,
    overview:
        'Two teenagers mysteriously begin swapping bodies and form a connection that crosses time and distance.',
    genres: ['Animation', 'Romance', 'Drama'],
    mediaType: 'movie',
    posterPath: '/q719jXXEzOoYaps6babgKnONONX.jpg',
    originalLanguage: 'ja',
  ),
  MovieTitle(
    id: 129,
    title: 'Spirited Away',
    releaseYear: 2001,
    overview:
        'A young girl enters a world ruled by gods, witches and spirits and must find a way to return to her family.',
    genres: ['Animation', 'Fantasy', 'Adventure'],
    mediaType: 'movie',
    posterPath: '/39wmItIWsg5sZMyRUHLkWBcuVCM.jpg',
    originalLanguage: 'ja',
  ),
  MovieTitle(
    id: 414906,
    title: 'The Batman',
    releaseYear: 2022,
    overview:
        'Batman investigates corruption in Gotham City while pursuing a killer who targets the city elite.',
    genres: ['Crime', 'Mystery', 'Thriller'],
    mediaType: 'movie',
    posterPath: '/74xTEgt7R36Fpooo50r9T25onhq.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 940721,
    title: 'Godzilla Minus One',
    releaseYear: 2023,
    overview:
        'In postwar Japan, a new terror emerges as Godzilla threatens a country already devastated by war.',
    genres: ['Science Fiction', 'Horror', 'Action'],
    mediaType: 'movie',
    posterPath: '/hU0eRvtCujp2v7wYiY1Xmnw8Z0.jpg',
    originalLanguage: 'ja',
  ),
  MovieTitle(
    id: 313369,
    title: 'La La Land',
    releaseYear: 2016,
    overview:
        'An aspiring actress and a jazz musician fall in love while pursuing their dreams in Los Angeles.',
    genres: ['Comedy', 'Drama', 'Romance'],
    mediaType: 'movie',
    posterPath: '/uDO8zWDhfWwoFdKS4fzkUJt0Rf0.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 244786,
    title: 'Whiplash',
    releaseYear: 2014,
    overview:
        'A young drummer enrolls at a music conservatory where an instructor pushes him beyond his limits.',
    genres: ['Drama', 'Music'],
    mediaType: 'movie',
    posterPath: '/7fn624j5lj3xTme2SgiLCeuedmO.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 66732,
    title: 'Stranger Things',
    releaseYear: 2016,
    overview:
        'A group of young friends uncover supernatural mysteries and secret experiments in their small Indiana town.',
    genres: ['Drama', 'Sci-Fi & Fantasy', 'Mystery'],
    mediaType: 'tv',
    posterPath: '/49WJfeN0moxb9IPfgn8AIqMGskD.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 1396,
    title: 'Breaking Bad',
    releaseYear: 2008,
    overview:
        'A chemistry teacher diagnosed with cancer turns to manufacturing methamphetamine to secure his family’s future.',
    genres: ['Drama', 'Crime'],
    mediaType: 'tv',
    posterPath: '/3xnWaLQxesInx5TaMB9fMxc8gN0.jpg',
    originalLanguage: 'en',
  ),
  MovieTitle(
    id: 94605,
    title: 'Arcane',
    releaseYear: 2021,
    overview:
        'Two sisters are caught on opposite sides of a conflict between the cities of Piltover and Zaun.',
    genres: ['Animation', 'Action & Adventure', 'Sci-Fi & Fantasy'],
    mediaType: 'tv',
    posterPath: '/fqldf2t8ztc9aiwn3k6mlX3tvRT.jpg',
    originalLanguage: 'en',
  ),
];
