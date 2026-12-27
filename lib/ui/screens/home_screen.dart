import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import '../../services/app_controller.dart';
import '../widgets/avatar.dart';
import '../widgets/clipboard_beam.dart';
import '../widgets/discovery_canvas.dart';
import '../widgets/frosted.dart';
import '../widgets/history_tile.dart';
import '../widgets/network_card.dart';
import '../widgets/peer_bubble.dart';
import '../widgets/qr_pairing_modal.dart';
import 'history_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _dragging = false;
  late final AppLifecycleListener _lifecycle;

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    // Re-check Wi-Fi when coming back from system settings.
    _lifecycle = AppLifecycleListener(onResume: c.checkNetwork);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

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
                PeerAvatar(peer: peer),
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
                option('hi', Icons.waving_hand_rounded, 'Say hi'),
              ],
            ),
          ),
        );
      },
    );
    switch (action) {
      case 'hi':
        await c.sayHi(peer);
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

  void _openProfile() => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ProfileScreen(controller: c),
        ),
      );

  Future<void> _sendToAll() async {
    var items = c.pending;
    if (items.isEmpty) items = await c.pickFiles();
    await c.sendToAll(items);
  }

  Widget _everyoneButton() => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: FilledButton.icon(
          onPressed: _sendToAll,
          icon: const Icon(Icons.groups_rounded, size: 20),
          label: Text('Send to everyone (${c.peers.length})'),
        ),
      );

  Widget _networkCard() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: NetworkCard(controller: c),
      );

  bool get _offline => c.ready && c.addresses.isEmpty;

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
      onDragDone: (details) async {
        setState(() => _dragging = false);
        final paths = [for (final item in details.files) item.path];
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Semantics(
                  key: const ValueKey('my-profile'),
                  container: true,
                  button: true,
                  label: 'My profile',
                  child: GestureDetector(
                    onTap: _openProfile,
                    child: NexoAvatar(index: c.avatar, size: 46),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nexo',
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: context.ink,
                    ),
                  ),
                ),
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
            const SizedBox(height: 6),
            // Its own row, so a long device name stays readable.
            _StatusPill(
              ready: c.ready,
              name: c.deviceName,
              onTap: _openProfile,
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
          if (c.peers.length > 1) _everyoneButton(),
          if (c.pending.isNotEmpty) _pendingBar(),
          if (_offline) _networkCard(),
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
              if (c.peers.length > 1) _everyoneButton(),
              if (_offline) _networkCard(),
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
