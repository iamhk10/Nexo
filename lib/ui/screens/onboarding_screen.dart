import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import '../../services/app_controller.dart';
import '../widgets/avatar_picker.dart';
import '../widgets/frosted.dart';
import '../widgets/guide_steps.dart';
import '../widgets/network_card.dart';

/// First launch: choose an avatar, learn the steps, allow access.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  late final _name = TextEditingController(text: widget.controller.deviceName);
  late int _avatar = widget.controller.avatar;
  int _page = 0;

  AppController get c => widget.controller;

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (_page < 2) {
      await _pages.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    await c.saveProfile(_name.text, _avatar);
    await c.finishOnboarding();
  }

  Widget _page_(String title, String subtitle, List<Widget> children) =>
      ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 28,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(subtitle, style: TextStyle(color: context.muted)),
          const SizedBox(height: 20),
          ...children,
        ],
      );

  List<Widget> _access() {
    final android = c.deviceType == DeviceType.android;
    Widget item(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Frosted(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: NexoColors.blue),
              title: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
              subtitle: Text(text, style: TextStyle(color: context.muted)),
            ),
          ),
        );
    return [
      item(
        Icons.lan_rounded,
        'Local network',
        'To find nearby devices. Allow it if your phone asks.',
      ),
      if (android)
        item(
          Icons.folder_rounded,
          'Storage (older Android only)',
          'To save received files in Download/Nexo.',
        ),
      if (c.deviceType.isMobile)
        item(
          Icons.photo_camera_rounded,
          'Camera',
          'Asked only when you scan a QR code.',
        ),
      if (android) ...[
        const SizedBox(height: 8),
        Text(
          'Turn on Wi-Fi, or a hotspot if there is no Wi-Fi around:',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: context.muted),
        ),
        const SizedBox(height: 10),
        const NetworkButtons(),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: MeshBackground(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    Expanded(
                      child: PageView(
                        controller: _pages,
                        onPageChanged: (i) => setState(() => _page = i),
                        children: [
                          _page_(
                            'Hi! Who are you?',
                            'Friends nearby see this avatar and name.',
                            [
                              AvatarPicker(
                                selected: _avatar,
                                name: _name,
                                onSelected: (i) => setState(() => _avatar = i),
                              ),
                            ],
                          ),
                          _page_(
                            'How sharing works',
                            'Four quick steps.',
                            const [GuideSteps()],
                          ),
                          _page_(
                            'Almost ready',
                            'Nexo only asks for what it needs.',
                            _access(),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              width: i == _page ? 24 : 8,
                              height: 8,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: i == _page
                                    ? NexoColors.blue
                                    : context.soft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          const Spacer(),
                          FilledButton(
                            onPressed: _next,
                            child: Text(_page == 2 ? 'Start sharing' : 'Next'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
