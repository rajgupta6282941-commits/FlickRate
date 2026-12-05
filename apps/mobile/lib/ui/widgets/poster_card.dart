import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/movie_title.dart';
import '../theme.dart';

class PosterCard extends StatelessWidget {
  const PosterCard(
      {required this.movie, required this.onTap, super.key, this.width = 142});
  final MovieTitle movie;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(
              aspectRatio: 0.685,
              child: Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: SizedBox.expand(
                    child: movie.posterUrl.isEmpty
                        ? const _PosterFallback()
                        : CachedNetworkImage(
                            imageUrl: movie.posterUrl,
                            fit: BoxFit.cover,
                            fadeInDuration: const Duration(milliseconds: 220),
                            placeholder: (context, url) =>
                                const _PosterFallback(isLoading: true),
                            errorWidget: (context, url, error) =>
                                const _PosterFallback(),
                          ),
                  ),
                ),
                Positioned(
                    left: 8, top: 8, child: _TypePill(label: movie.mediaLabel)),
                if (movie.tmdbRating > 0)
                  Positioned(
                      right: 8,
                      bottom: 8,
                      child: _RatingPill(rating: movie.tmdbRating)),
              ]),
            ),
            const SizedBox(height: 9),
            Text(movie.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: FlickColors.text)),
            const SizedBox(height: 3),
            Text(
                '${movie.releaseYear == 0 ? 'Coming soon' : movie.releaseYear}  ·  ${movie.genres.isEmpty ? 'Entertainment' : movie.genres.first}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: FlickColors.muted)),
          ]),
        ),
      );
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback({this.isLoading = false});
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Container(
        color: FlickColors.surface2,
        alignment: Alignment.center,
        child: Icon(
            isLoading
                ? Icons.movie_creation_outlined
                : Icons.local_movies_rounded,
            color: FlickColors.lavender.withValues(alpha: 0.6),
            size: 34),
      );
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.58),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.white24)),
        child: Text(label,
            style: const TextStyle(
                fontSize: 8,
                color: Colors.white,
                letterSpacing: 0.7,
                fontWeight: FontWeight.w900)),
      );
}

class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.rating});
  final double rating;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, color: FlickColors.gold, size: 13),
          const SizedBox(width: 3),
          Text(rating.toStringAsFixed(1),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800)),
        ]),
      );
}
