import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_theme.dart';
import '../../services/app_controller.dart';
import '../widgets/frosted.dart';
import '../widgets/page_frame.dart';

/// Extra family for the Greek and Cyrillic letters in the developer name. The
/// system fonts cover them on devices; screenshot tests register one.
const _symbols = ['NexoSymbols'];

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final title = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: context.ink,
    );
    final dim = TextStyle(fontSize: 13, color: context.muted);
    Widget link(IconData icon, String label, String url) => OutlinedButton.icon(
          onPressed: () => controller.openUrl(url),
          icon: Icon(icon, size: 18),
          label: Text(label),
        );

    return PageFrame(
      title: 'About',
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Image.asset('store/icon_512.png', width: 96, height: 96),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Nexo',
          textAlign: TextAlign.center,
          style: title.copyWith(fontSize: 32),
        ),
        Text(
          'Share nearby. No internet.\nVersion ${AppInfo.version}',
          textAlign: TextAlign.center,
          style: dim,
        ),
        const SizedBox(height: 18),
        Frosted(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('About', style: title),
              const SizedBox(height: 8),
              Text(
                'Nexo sends photos, videos, files and clipboard text straight '
                'from one device to another over Wi-Fi or a hotspot.',
                style: dim,
              ),
              const SizedBox(height: 10),
              for (final point in const [
                'Works without internet',
                'No ads, no sign-up, no tracking by the developer',
                'Nothing is uploaded to any server of ours',
                'You accept or decline every incoming file',
              ])
                Text('•  $point', style: TextStyle(color: context.ink)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Frosted(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Developer', style: dim),
                    Text(
                      AppInfo.developer,
                      style: title.copyWith(
                        fontSize: 22,
                        color: NexoColors.blue,
                        fontFamilyFallback: _symbols,
                      ),
                    ),
                  ],
                ),
              ),
              link(Icons.code_rounded, 'GitHub', AppInfo.profileUrl),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            link(Icons.code_rounded, 'Source', AppInfo.sourceUrl),
            link(Icons.privacy_tip_outlined, 'Privacy', AppInfo.privacyUrl),
            OutlinedButton.icon(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Nexo',
                applicationVersion: AppInfo.version,
              ),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: const Text('Licenses'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'More apps by ${AppInfo.developer}',
          style: title.copyWith(fontFamilyFallback: _symbols),
        ),
        const SizedBox(height: 8),
        for (final app in AppInfo.moreApps)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Frosted(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Color(app.color),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      app.name[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(app.name, style: title.copyWith(fontSize: 15)),
                        Text(app.description, style: dim),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => controller.openUrl(app.url),
                    child: Text(app.hasRelease ? 'Get' : 'Open'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text('Made with ♥ in India', textAlign: TextAlign.center, style: dim),
      ],
    );
  }
}
