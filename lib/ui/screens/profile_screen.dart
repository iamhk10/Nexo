import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_utils.dart';
import '../../models/transfer_task.dart';
import '../../services/app_controller.dart';
import '../widgets/avatar_picker.dart';
import '../widgets/frosted.dart';
import '../widgets/guide_steps.dart';
import '../widgets/page_frame.dart';
import 'about_screen.dart';

/// Avatar, name, theme, sharing stats, help and About.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _name = TextEditingController(text: widget.controller.deviceName);
  late int _avatar = widget.controller.avatar;
  late String _theme = widget.controller.storage.themeMode;

  AppController get c => widget.controller;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    await c.saveProfile(_name.text, _avatar);
    if (mounted) c.showNotice('Profile saved');
  }

  void _open(Widget screen) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  Widget _stat(String value, String label) => Expanded(
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.ink,
                fontFeatures: kTabular,
              ),
            ),
            Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final history = c.storage.history;
    final sent =
        history.where((e) => e.direction == TransferDirection.send).length;
    final bytes = history.fold<int>(0, (sum, e) => sum + e.size);

    Widget row(IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Frosted(
            onTap: onTap,
            child: Row(
              children: [
                Icon(icon, color: NexoColors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.ink,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: context.muted),
              ],
            ),
          ),
        );

    return PageFrame(
      title: 'My profile',
      children: [
        AvatarPicker(
          selected: _avatar,
          name: _name,
          onSelected: (i) => setState(() => _avatar = i),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: const Text('Save profile')),
        const SizedBox(height: 16),
        Frosted(
          child: Row(
            children: [
              _stat('$sent', 'Sent'),
              _stat('${history.length - sent}', 'Received'),
              _stat(formatBytes(bytes), 'Shared'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final mode in const ['light', 'dark', 'system'])
              ChoiceChip(
                label: Text('${mode[0].toUpperCase()}${mode.substring(1)}'),
                selected: _theme == mode,
                onSelected: (_) {
                  setState(() => _theme = mode);
                  c.setThemeMode(mode);
                },
              ),
          ],
        ),
        row(
          Icons.help_outline_rounded,
          'How to use Nexo',
          () => _open(
            const PageFrame(title: 'How to use', children: [GuideSteps()]),
          ),
        ),
        row(
          Icons.info_outline_rounded,
          'About Nexo',
          () => _open(AboutScreen(controller: c)),
        ),
      ],
    );
  }
}
