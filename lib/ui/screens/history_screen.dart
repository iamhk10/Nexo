import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../services/app_controller.dart';
import '../widgets/frosted.dart';
import '../widgets/history_tile.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.controller});

  final AppController controller;

  Future<void> _confirmClear(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('Received files stay on this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (yes == true) await controller.clearHistory();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: MeshBackground(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final history = controller.storage.history;
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              GlassIconButton(
                                icon: Icons.arrow_back_rounded,
                                label: 'Back',
                                onTap: () => Navigator.pop(context),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  'Transfer History',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: context.ink,
                                  ),
                                ),
                              ),
                              if (history.isNotEmpty)
                                GlassIconButton(
                                  icon: Icons.delete_outline_rounded,
                                  label: 'Clear history',
                                  onTap: () => _confirmClear(context),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: history.isEmpty
                              ? Center(
                                  child: Text(
                                    'Files you send and receive show up here.',
                                    style: TextStyle(color: context.muted),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    24,
                                  ),
                                  itemCount: history.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, i) => Frosted(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 2,
                                    ),
                                    child: HistoryTile(
                                      entry: history[i],
                                      controller: controller,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
}
