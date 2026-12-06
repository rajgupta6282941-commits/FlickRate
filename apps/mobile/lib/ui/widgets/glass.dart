import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.blur = 18,
    this.color,
    this.border = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final Color? color;
  final bool border;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: color ?? Colors.white.withValues(alpha: 0.065),
              borderRadius: BorderRadius.circular(radius),
              border: border ? Border.all(color: FlickColors.line) : null,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.075),
                  Colors.white.withValues(alpha: 0.025)
                ],
              ),
            ),
            child: child,
          ),
        ),
      );
}

class AmbientBackground extends StatelessWidget {
  const AmbientBackground({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          const Positioned(
              top: -180,
              right: -100,
              child: _GlowOrb(color: Color(0x2FA99BFF), size: 360)),
          const Positioned(
              bottom: 120,
              left: -190,
              child: _GlowOrb(color: Color(0x1676D7BF), size: 320)),
          Positioned.fill(child: child),
        ],
      );
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 65, sigmaY: 65),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
        ),
      );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title,
      {super.key, this.subtitle, this.action, this.onAction});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ]),
            ),
            if (action != null)
              TextButton(
                  onPressed: onAction,
                  child: Text(action!,
                      style: const TextStyle(
                          color: FlickColors.lavender,
                          fontWeight: FontWeight.w700))),
          ],
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
      {required this.label,
      required this.onPressed,
      super.key,
      this.icon,
      this.expand = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon ?? Icons.bolt_rounded, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: FlickColors.lavender,
        foregroundColor: FlickColors.background,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
