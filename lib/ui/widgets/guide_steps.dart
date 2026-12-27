import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'frosted.dart';

/// "How it works", used by onboarding and the help screen.
class GuideSteps extends StatelessWidget {
  const GuideSteps({super.key});

  static const _steps = <(IconData, String, String)>[
    (
      Icons.wifi_rounded,
      'Get on one network',
      'Both devices on the same Wi-Fi, or one joins the other\'s hotspot. '
          'No internet or mobile data is needed.',
    ),
    (
      Icons.devices_rounded,
      'Open Nexo on both',
      'Each device appears on the other\'s screen. Not there? Tap the QR '
          'button and scan, or type the IP address.',
    ),
    (
      Icons.north_east_rounded,
      'To send',
      'Tap a device, then pick photos, videos or files. Text and links go in '
          'the box at the bottom. You can also use Share → Nexo in other apps.',
    ),
    (
      Icons.south_west_rounded,
      'To receive',
      'Keep Nexo open and tap Accept. Files are saved in Download/Nexo.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < _steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Frosted(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: NexoColors.blue,
                      child: Icon(_steps[i].$1, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${i + 1}. ${_steps[i].$2}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: context.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _steps[i].$3,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}
