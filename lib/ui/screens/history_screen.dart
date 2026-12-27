import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/transfer_task.dart';
import '../../services/app_controller.dart';
import '../widgets/frosted.dart';
import '../widgets/history_tile.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  /// Null shows everything.
  TransferDirection? _filter;

  AppController get controller => widget.controller;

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
                    final history = [
                      for (final e in controller.storage.history)
                        if (_filter == null || e.direction == _filter) e,
                    ];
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
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final (value, label) in const [
                              (null, 'All'),
                              (TransferDirection.send, 'Sent'),
                              (TransferDirection.receive, 'Received'),
                            ])
                              ChoiceChip(
                                label: Text(label),
                                selected: _filter == value,
                                onSelected: (_) =>
                                    setState(() => _filter = value),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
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
