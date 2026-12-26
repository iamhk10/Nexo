import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_utils.dart';
import '../../models/transfer_task.dart';
import '../../services/app_controller.dart';

class HistoryTile extends StatelessWidget {
  const HistoryTile({super.key, required this.entry, required this.controller});

  final HistoryEntry entry;
  final AppController controller;

  String get _when {
    final t = entry.time;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} '
        '${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final sent = entry.direction == TransferDirection.send;
    final path = entry.path;
    final color = sent ? NexoColors.blue : NexoColors.mint;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: path == null ? null : () => controller.openPath(path),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.14),
        child: Icon(
          sent ? Icons.north_east_rounded : Icons.south_west_rounded,
          color: color,
        ),
      ),
      title: Text(
        entry.fileName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w600, color: context.ink),
      ),
      subtitle: Text(
        '${formatBytes(entry.size)} · ${sent ? 'to' : 'from'} '
        '${entry.peerName}\n$_when',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: context.muted),
      ),
    );
  }
}
