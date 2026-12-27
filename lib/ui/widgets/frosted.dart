import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Frosted glass surface: blur, translucent fill, 1px border, soft shadow.
class Frosted extends StatelessWidget {
  const Frosted({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: border,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: border,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Material(
            color: context.glass,
            shape: RoundedRectangleBorder(
              borderRadius: border,
              side: BorderSide(color: context.glassBorder),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: border,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round frosted icon button used in headers.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Frosted(
          radius: 24,
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Icon(icon, size: 22, color: context.ink),
        ),
      );
}

/// Pearl (light) or midnight (dark) mesh gradient behind every screen.
class MeshBackground extends StatelessWidget {
  const MeshBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    Widget blob(Alignment at, Color color) => Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: at,
                radius: 0.9,
                colors: [color, color.withValues(alpha: 0)],
              ),
            ),
          ),
        );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: dark
            ? NexoColors.darkBackground.last
            : NexoColors.lightBackground.last,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? NexoColors.darkBackground
                : NexoColors.lightBackground,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            blob(
              const Alignment(-1.1, -0.8),
              NexoColors.glow.withValues(alpha: dark ? 0.14 : 0.12),
            ),
            blob(
              const Alignment(1.2, 0.5),
              const Color(0xFF8B7CF6).withValues(alpha: dark ? 0.10 : 0.09),
            ),
            child,
          ],
        ),
      ),
    );
  }
}
