import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import '../../services/app_controller.dart';
import '../widgets/clipboard_beam.dart';
import '../widgets/discovery_canvas.dart';
import '../widgets/frosted.dart';
import '../widgets/history_tile.dart';
import '../widgets/peer_bubble.dart';
import '../widgets/qr_pairing_modal.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _dragging = false;

  AppController get c => widget.controller;

  Future<void> _onPeerTap(PeerDevice peer) async {
    if (c.pending.isNotEmpty) {
      await c.sendItems(peer, c.pending);
      return;
    }
    final mobile = c.deviceType.isMobile;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (context) {
        Widget option(String value, IconData icon, String label) => ListTile(
              leading: Icon(icon, color: NexoColors.blue),
              title: Text(label),
              onTap: () => Navigator.pop(context, value),
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DeviceBadge(type: peer.type),
                const SizedBox(height: 8),
                Text(
                  'Send to ${peer.name}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                if (mobile)
                  option(
                    'media',
                    Icons.photo_library_rounded,
                    'Photos & videos',
                  ),
                option('files', Icons.insert_drive_file_rounded, 'Files'),
                if (!mobile)
                  option('folder', Icons.folder_rounded, 'Folder'),
                option(
                  'clipboard',
                  Icons.content_paste_go_rounded,
                  'Send my clipboard',
                ),
              ],
            ),
          ),
        );
      },
    );
    switch (action) {
      case 'media':
        await c.sendItems(peer, await c.pickFiles(mediaOnly: true));
      case 'files':
        await c.sendItems(peer, await c.pickFiles());
      case 'folder':
        await c.sendItems(peer, await c.pickFolder());
      case 'clipboard':
        final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
        if (text == null || text.isEmpty) {
          c.showNotice('Clipboard is empty');
        } else {
          await c.sendText(peer, text);
        }
    }
  }

  Future<void> _editDevice() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _DeviceDialog(controller: c),
    );
    if (name != null) await c.rename(name);
  }

  void _openHistory() => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => HistoryScreen(controller: c),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final screen = Scaffold(
      body: MeshBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) => LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 700;
                return Column(
                  children: [
                    _header(wide),
                    Expanded(child: wide ? _wide() : _narrow()),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    if (c.deviceType.isMobile) return screen;
    return DropTarget(
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDrop: (details) async {
        setState(() => _dragging = false);
        final paths = <String>[];
        for (final item in details.items) {
          if (item is DropFileItem) {
            paths.add(item.file.path);
          } else if (item is DropDirectoryItem) {
            final path = item.localPath;
            if (path != null) paths.add(path);
          }
        }
        c.setPending(await c.itemsFromPaths(paths));
      },
      child: Stack(
        children: [
          screen,
          if (_dragging) const Positioned.fill(child: _DropHint()),
        ],
      ),
    );
  }

  Widget _header(bool wide) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 16, 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nexo',
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _StatusPill(
                    ready: c.ready,
                    name: c.deviceName,
                    onTap: _editDevice,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GlassIconButton(
              icon: Icons.qr_code_rounded,
              label: 'QR pairing',
              onTap: () => showQrPairing(context, c),
            ),
            const SizedBox(width: 10),
            GlassIconButton(
              icon: Icons.history_rounded,
              label: 'Transfer history',
              onTap: _openHistory,
            ),
          ],
        ),
      );

  Widget _canvas() => DiscoveryCanvas(controller: c, onPeerTap: _onPeerTap);

  Widget _pendingBar() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Frosted(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${c.pending.length == 1 ? c.pending.first.name : '${c.pending.length} files'}'
                  ' ready. Tap a device.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => c.setPending(const []),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      );

  Widget _narrow() => Column(
        children: [
          Expanded(child: _canvas()),
          if (c.pending.isNotEmpty) _pendingBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: ClipboardBeam(controller: c),
          ),
        ],
      );

  Widget _wide() {
    final history = c.storage.history.take(20).toList();
    return Row(
      children: [
        Expanded(
          flex: 65,
          child: Column(
            children: [
              Expanded(child: _canvas()),
              if (c.pending.isNotEmpty)
                _pendingBar()
              else if (!c.deviceType.isMobile)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Drop files or folders anywhere in this window',
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          flex: 35,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 8, 16, 16),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: ClipboardBeam(controller: c, expanded: true),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Frosted(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Recent Transfers',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: context.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (history.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Nothing yet.',
                              style: TextStyle(color: context.muted),
                            ),
                          ),
                        for (final entry in history)
                          HistoryTile(entry: entry, controller: c),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.ready,
    required this.name,
    required this.onTap,
  });

  final bool ready;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Frosted(
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.circle,
              size: 9,
              color: ready ? NexoColors.mint : context.muted,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                ready ? 'Ready to receive as "$name"' : 'Starting…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.ink,
                ),
              ),
            ),
          ],
        ),
      );
}

class _DeviceDialog extends StatefulWidget {
  const _DeviceDialog({required this.controller});

  final AppController controller;

  @override
  State<_DeviceDialog> createState() => _DeviceDialogState();
}

class _DeviceDialogState extends State<_DeviceDialog> {
  late final _name = TextEditingController(text: widget.controller.deviceName);
  late String _theme = widget.controller.storage.themeMode;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('This device'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Device name'),
                onSubmitted: (value) => Navigator.pop(context, value),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final mode in const ['light', 'dark', 'system'])
                    ChoiceChip(
                      label: Text(
                        '${mode[0].toUpperCase()}${mode.substring(1)}',
                      ),
                      selected: _theme == mode,
                      onSelected: (_) {
                        setState(() => _theme = mode);
                        widget.controller.setThemeMode(mode);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Nexo',
              applicationVersion: '1.0.0',
            ),
            child: const Text('Licenses'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _name.text),
            child: const Text('Save'),
          ),
        ],
      );
}

class _DropHint extends StatelessWidget {
  const _DropHint();

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ColoredBox(
          color: NexoColors.blue.withValues(alpha: 0.16),
          child: const Center(
            child: Material(
              color: NexoColors.blue,
              shape: StadiumBorder(),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                child: Text(
                  'Drop to share',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
