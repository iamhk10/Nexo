import 'package:material_ui/material_ui.dart';

import '../../core/platform/native_bridge.dart';
import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import '../../services/app_controller.dart';
import 'frosted.dart';

/// Shown when this device has no Wi-Fi or hotspot to share over.
class NetworkCard extends StatelessWidget {
  const NetworkCard({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final android = controller.deviceType == DeviceType.android;
    return Frosted(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: NexoColors.danger),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Not connected',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Connect both devices to the same Wi-Fi, or turn on the hotspot '
            'on one and join it from the other.',
            style: TextStyle(fontSize: 12.5, color: context.muted),
          ),
          if (android) ...[
            const SizedBox(height: 10),
            const NetworkButtons(),
          ],
        ],
      ),
    );
  }
}

/// Opens the Android Wi-Fi and hotspot settings.
class NetworkButtons extends StatelessWidget {
  const NetworkButtons({super.key});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Expanded(
            child: FilledButton(
              onPressed: NativeBridge.openWifiSettings,
              child: Text('Wi-Fi'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: context.soft,
                foregroundColor: context.ink,
              ),
              onPressed: NativeBridge.openHotspotSettings,
              child: const Text('Hotspot'),
            ),
          ),
        ],
      );
}
