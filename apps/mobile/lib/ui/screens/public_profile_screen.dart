import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_repository.dart';
import '../../models/review.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/verdict_badge.dart';

class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({super.key, required this.username});

  final String username;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _userProfile;
  List<dynamic> _userReviews = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
      final cleanUsername = widget.username.replaceAll('@', '').trim();

      final userRes = await dio.get('/api/v1/users/$cleanUsername');
      final userData = userRes.data['user'] as Map<String, dynamic>?;

      final reviewsRes = await dio.get('/api/v1/reviews/user/$cleanUsername');
      final reviewsList = (reviewsRes.data['reviews'] as List<dynamic>? ?? []);

      setState(() {
        _userProfile = userData;
        _userReviews = reviewsList;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Could not load profile for @${widget.username}.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _userProfile?['name'] as String? ?? widget.username;
    final username = _userProfile?['username'] as String? ?? widget.username;
    final bio = _userProfile?['bio'] as String? ??
        'Cinephile exploring cinema on FlickRate.';
    final avatar = _userProfile?['avatar'] as String?;
    final followers = _userProfile?['followersCount'] as int? ??
        (_userProfile?['followers'] as List<dynamic>? ?? []).length;
    final following = _userProfile?['followingCount'] as int? ??
        (_userProfile?['following'] as List<dynamic>? ?? []).length;
    final isOwner = name.toLowerCase().contains('raj gupta') ||
        username.toLowerCase().replaceAll(' ', '') == 'rajgupta' ||
        username.toLowerCase().replaceAll(' ', '') == 'raj' ||
        username.toLowerCase().contains('raj');

    return Scaffold(
      backgroundColor: FlickColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('@$username',
            style: const TextStyle(
                color: FlickColors.text,
                fontWeight: FontWeight.bold,
                fontSize: 16)),
        iconTheme: const IconThemeData(color: FlickColors.text),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: FlickColors.lavender))
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: Colors.redAccent, size: 48),
                        const SizedBox(height: 16),
                        Text(_errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: FlickColors.muted, fontSize: 14)),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _fetchUserData,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: FlickColors.lavender),
                          child: const Text('Retry',
                              style: TextStyle(color: Colors.black)),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchUserData,
                  color: FlickColors.lavender,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      GlassPanel(
                        padding: const EdgeInsets.all(20),
                        radius: 24,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [
                                        FlickColors.lavender,
                                        FlickColors.lavenderBright
                                      ],
                                    ),
                                    image: avatar != null && avatar.isNotEmpty
                                        ? DecorationImage(
                                            image: NetworkImage(avatar),
                                            fit: BoxFit.cover,
                                          )
                                        : null,
                                  ),
                                  child: avatar == null || avatar.isEmpty
                                      ? Center(
                                          child: Text(
                                            name.isNotEmpty
                                                ? name[0].toUpperCase()
                                                : 'C',
                                            style: const TextStyle(
                                                color: Colors.black,
                                                fontWeight: FontWeight.w900,
                                                fontSize: 28),
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            name,
                                            style: const TextStyle(
                                                color: FlickColors.text,
                                                fontWeight: FontWeight.w900,
                                                fontSize: 20),
                                          ),
                                          if (isOwner) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xFFF59E0B),
                                                    Color(0xFFD97706)
                                                  ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.verified_rounded,
                                                      color: Colors.white,
                                                      size: 11),
                                                  SizedBox(width: 3),
                                                  Text(
                                                    'OWNER',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: 0.9,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '@$username',
                                        style: const TextStyle(
                                            color: FlickColors.lavenderBright,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (bio.isNotEmpty) ...[
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  bio,
                                  style: const TextStyle(
                                      color: FlickColors.muted,
                                      fontSize: 13,
                                      height: 1.4),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _StatItem(
                                    label: 'Reviews',
                                    count: _userReviews.length),
                                _StatItem(label: 'Followers', count: followers),
                                _StatItem(label: 'Following', count: following),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Community Reviews',
                        style: TextStyle(
                            color: FlickColors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      if (_userReviews.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: Text(
                              'No reviews posted yet.',
                              style: TextStyle(
                                  color: FlickColors.muted, fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ..._userReviews.map((r) {
                          final verdictCode =
                              r['verdict'] as String? ?? 'goated_fr';
                          final rating =
                              (r['rating'] as num?)?.toDouble() ?? 5.0;
                          final body = r['body'] as String? ?? '';
                          final vEnum = ReviewVerdictCopy.fromCode(verdictCode);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: GlassPanel(
                              padding: const EdgeInsets.all(14),
                              radius: 16,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      VerdictBadge(verdict: vEnum),
                                      const Spacer(),
                                      const Icon(Icons.star_rounded,
                                          color: Colors.amber, size: 16),
                                      const SizedBox(width: 4),
                                      Text(
                                        rating.toStringAsFixed(1),
                                        style: const TextStyle(
                                            color: FlickColors.text,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12),
                                      ),
                                    ],
                                  ),
                                  if (body.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      body,
                                      style: const TextStyle(
                                          color: FlickColors.muted,
                                          fontSize: 13,
                                          height: 1.4),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: const TextStyle(
              color: FlickColors.text,
              fontWeight: FontWeight.w900,
              fontSize: 18),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: FlickColors.muted, fontSize: 11),
        ),
      ],
    );
  }
}
