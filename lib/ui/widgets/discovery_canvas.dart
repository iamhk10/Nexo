import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import '../../services/app_controller.dart';
import 'avatar.dart';
import 'breathing_ripple.dart';
import 'peer_bubble.dart';

/// This device in the middle, ripples around it, peers floating nearby.
class DiscoveryCanvas extends StatelessWidget {
  const DiscoveryCanvas({
    super.key,
    required this.controller,
    required this.onPeerTap,
  });

  final AppController controller;
  final void Function(PeerDevice peer) onPeerTap;

  /// Bubble positions in degrees for one to six peers.
  static const _angles = <List<double>>[
    [-90],
    [-150, -30],
    [-90, 30, 150],
    [-135, -45, 45, 135],
    [-90, -18, 54, 126, 198],
    [-90, -30, 30, 90, 150, 210],
  ];

  Widget _bubble(PeerDevice peer) => PeerBubble(
        key: ValueKey(peer.id),
        peer: peer,
        onTap: () => onPeerTap(peer),
      );

  @override
  Widget build(BuildContext context) {
    final peers = controller.peers;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final fits = peers.length <= 6 && w >= 320 && h >= 390;
        return ClipRect(
          child: Stack(
            children: [
              const Positioned.fill(child: BreathingRipple()),
              if (peers.isEmpty || fits)
                Center(child: _Me(controller: controller)),
              if (peers.isEmpty && h >= 260 && controller.addresses.isNotEmpty)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 12,
                  child: _Searching(mdns: controller.mdnsAvailable),
                ),
              if (peers.isNotEmpty && fits)
                for (var i = 0; i < peers.length; i++)
                  _place(peers[i], _angles[peers.length - 1][i], w, h),
              // Many devices or little room: a simple scrolling grid.
              if (peers.isNotEmpty && !fits)
                Positioned.fill(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [for (final p in peers) _bubble(p)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _place(PeerDevice peer, double degrees, double w, double h) {
    final radians = degrees * math.pi / 180;
    final rx = math.min((w - PeerBubble.width) / 2 - 8, 260.0);
    final ry = math.min((h - PeerBubble.height) / 2 - 8, 230.0);
    return Positioned(
      key: ValueKey('slot-${peer.id}'),
      left: w / 2 + math.cos(radians) * rx - PeerBubble.width / 2,
      top: h / 2 + math.sin(radians) * ry - PeerBubble.height / 2,
      child: _bubble(peer),
    );
  }
}

class _Me extends StatelessWidget {
  const _Me({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) => Container(
        width: 88,
        height: 88,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.glass,
          border: Border.all(color: context.glassBorder, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: NexoColors.glow.withValues(alpha: 0.3),
              blurRadius: 32,
            ),
          ],
        ),
        child: NexoAvatar(index: controller.avatar, size: 76),
      );
}

class _Searching extends StatelessWidget {
  const _Searching({required this.mdns});

  final bool mdns;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            mdns ? 'Looking for nearby devices' : 'Auto discovery is off',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            mdns
                ? 'Open Nexo on a device on the same Wi-Fi or hotspot.'
                : 'Connect with the QR button using an IP address.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.muted),
          ),
        ],
      );
}
