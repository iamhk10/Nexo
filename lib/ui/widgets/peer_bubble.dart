import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import 'avatar.dart';
import 'frosted.dart';

IconData deviceIcon(DeviceType type) => switch (type) {
      DeviceType.android => Icons.smartphone_rounded,
      DeviceType.ios => Icons.phone_iphone_rounded,
      DeviceType.windows => Icons.laptop_windows_rounded,
      DeviceType.macos => Icons.laptop_mac_rounded,
      DeviceType.linux => Icons.computer_rounded,
    };

/// Glossy, slightly raised icon badge.
class DeviceBadge extends StatelessWidget {
  const DeviceBadge({super.key, required this.type, this.size = 52});

  final DeviceType type;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6AA8FF), NexoColors.blue, Color(0xFF0641B8)],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: NexoColors.blue.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Icon(deviceIcon(type), color: Colors.white, size: size * 0.48),
      );
}

/// A peer's avatar with its system as a small corner badge.
class PeerAvatar extends StatelessWidget {
  const PeerAvatar({super.key, required this.peer, this.size = 52});

  final PeerDevice peer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatar = peer.avatar;
    if (avatar == null) return DeviceBadge(type: peer.type, size: size);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          NexoAvatar(index: avatar, size: size),
          Positioned(
            right: -4,
            bottom: -4,
            child: DeviceBadge(type: peer.type, size: size * 0.42),
          ),
        ],
      ),
    );
  }
}

/// A nearby device floating around the ripple. Bounces when pressed.
class PeerBubble extends StatefulWidget {
  const PeerBubble({super.key, required this.peer, required this.onTap});

  static const double width = 112;
  static const double height = 130;

  final PeerDevice peer;
  final VoidCallback onTap;

  @override
  State<PeerBubble> createState() => _PeerBubbleState();
}

class _PeerBubbleState extends State<PeerBubble>
    with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();
  late final AnimationController _scale =
      AnimationController.unbounded(vsync: this, value: 1);

  void _spring(double target) => _scale.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 420, damping: 16),
          _scale.value,
          target,
          _scale.velocity,
        ),
      );

  @override
  void dispose() {
    _float.dispose();
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = (widget.peer.id.hashCode % 100) / 100;
    return AnimatedBuilder(
      animation: Listenable.merge([_float, _scale]),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, math.sin((_float.value + phase) * 2 * math.pi) * 4),
        child: Transform.scale(scale: _scale.value, child: child),
      ),
      child: Listener(
        onPointerDown: (_) => _spring(0.9),
        onPointerUp: (_) => _spring(1),
        onPointerCancel: (_) => _spring(1),
        child: SizedBox(
          width: PeerBubble.width,
          height: PeerBubble.height,
          child: Frosted(
            radius: 30,
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            onTap: widget.onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PeerAvatar(peer: widget.peer),
                const SizedBox(height: 8),
                Text(
                  widget.peer.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
                Text(
                  widget.peer.type.label,
                  style: TextStyle(fontSize: 11, color: context.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
