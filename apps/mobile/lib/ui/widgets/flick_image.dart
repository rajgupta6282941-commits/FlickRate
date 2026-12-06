import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';

class FlickImage extends StatelessWidget {
  const FlickImage({
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    super.key,
  });

  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return const _Fallback();
    }
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      width: width,
      height: height,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (context, url) => const _Fallback(isLoading: true),
      errorWidget: (context, url, error) => Image.network(
        imageUrl,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => const _Fallback(),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({this.isLoading = false});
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
          size: 30,
        ),
      );
}
