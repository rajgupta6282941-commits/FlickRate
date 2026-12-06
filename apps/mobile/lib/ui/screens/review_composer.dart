import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/provider_api_repository.dart';
import '../../models/movie_title.dart';
import '../../models/review.dart';
import '../../state/app_controller.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/verdict_card.dart';
import '../widgets/flick_image.dart';

class ReviewComposer extends ConsumerStatefulWidget {
  const ReviewComposer({required this.movie, this.existing, super.key});
  final MovieTitle movie;
  final UserReview? existing;

  @override
  ConsumerState<ReviewComposer> createState() => _ReviewComposerState();
}

class _ReviewComposerState extends ConsumerState<ReviewComposer> {
  late final TextEditingController _textController;
  ReviewVerdict? _verdict;
  late double _rating;
  late bool _spoilers;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.existing?.body ?? '');
    _verdict = widget.existing?.verdict;
    _rating = widget.existing?.rating ?? 4.0;
    _spoilers = widget.existing?.containsSpoilers ?? false;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final verdict = _verdict;
    if (verdict == null || _saving) return;
    setState(() => _saving = true);
    final review = UserReview(
      titleId: widget.movie.id,
      verdict: verdict,
      rating: _rating,
      body: _textController.text.trim(),
      createdAt: DateTime.now(),
      containsSpoilers: _spoilers,
    );
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (widget.movie.identity == null) {
        await ref.read(appControllerProvider.notifier).saveReview(review);
      } else {
        await ref.read(appControllerProvider.notifier).saveProviderReview(
              title: widget.movie,
              verdict: verdict,
              rating: _rating,
              body: _textController.text.trim(),
              containsSpoilers: _spoilers,
            );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(
          content: Text('Your verdict has been published!'),
          behavior: SnackBarBehavior.floating));
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(
          content: Text(providerApiErrorMessage(error)),
          behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      decoration: const BoxDecoration(
          color: FlickColors.background2,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: FlickColors.line))),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 20, bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 18),
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 44,
                height: 64,
                child: FlickImage(imageUrl: widget.movie.posterUrl),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(
                      widget.existing == null
                          ? 'Drop your verdict'
                          : 'Edit your verdict',
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(widget.movie.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: FlickColors.lavenderBright,
                          fontWeight: FontWeight.w800,
                          fontSize: 12))
                ])),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded, color: FlickColors.muted),
            ),
          ]),
          const SizedBox(height: 18),
          Flexible(
              child: SingleChildScrollView(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                const Text('YOUR RATING',
                    style: TextStyle(
                        color: FlickColors.muted,
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                GlassPanel(
                  padding: const EdgeInsets.all(14),
                  radius: 18,
                  child: Row(children: [
                    const Icon(Icons.star_rounded,
                        color: FlickColors.gold, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Slider(
                        value: _rating,
                        min: 0.5,
                        max: 5.0,
                        divisions: 9,
                        activeColor: FlickColors.gold,
                        inactiveColor: FlickColors.line,
                        onChanged: (val) => setState(() => _rating = val),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_rating.toStringAsFixed(1)} / 5',
                      style: const TextStyle(
                        color: FlickColors.gold,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 20),
                const Text('CHOOSE YOUR VERDICT',
                    style: TextStyle(
                        color: FlickColors.muted,
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.55,
                  ),
                  itemCount: ReviewVerdict.values.length,
                  itemBuilder: (context, index) {
                    final verdict = ReviewVerdict.values[index];
                    return VerdictCard(
                      verdict: verdict,
                      selected: _verdict == verdict,
                      onTap: () => setState(() => _verdict = verdict),
                    );
                  },
                ),
                const SizedBox(height: 20),
                const Text('YOUR REVIEW (OPTIONAL)',
                    style: TextStyle(
                        color: FlickColors.muted,
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                TextField(
                  controller: _textController,
                  maxLines: 4,
                  maxLength: 500,
                  style: const TextStyle(color: FlickColors.text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Share your honest take with the community…',
                    hintStyle:
                        const TextStyle(color: FlickColors.muted, fontSize: 12),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.035),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: FlickColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: FlickColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: FlickColors.lavenderBright),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Checkbox(
                    value: _spoilers,
                    activeColor: FlickColors.lavender,
                    checkColor: FlickColors.background,
                    onChanged: (val) =>
                        setState(() => _spoilers = val ?? false),
                  ),
                  const Text('Contains spoilers',
                      style: TextStyle(color: FlickColors.muted, fontSize: 12)),
                ]),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _verdict == null || _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: FlickColors.lavender,
                      foregroundColor: FlickColors.background,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: FlickColors.background),
                          )
                        : Text(
                            widget.existing != null
                                ? 'Update Verdict'
                                : 'Publish Verdict',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5)),
                  ),
                ),
              ]))),
        ]),
      ),
    );
  }
}
