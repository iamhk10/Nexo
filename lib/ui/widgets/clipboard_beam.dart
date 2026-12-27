import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/peer_device.dart';
import '../../services/app_controller.dart';
import 'frosted.dart';
import 'peer_bubble.dart';

/// Lets the user choose a device; returns at once when there is only one.
Future<PeerDevice?> choosePeer(
  BuildContext context,
  AppController controller,
) async {
  final peers = controller.peers;
  if (peers.isEmpty) {
    controller.showNotice('No devices found yet');
    return null;
  }
  if (peers.length == 1) return peers.single;
  return showModalBottomSheet<PeerDevice>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final peer in peers)
            ListTile(
              leading: DeviceBadge(type: peer.type, size: 40),
              title: Text(peer.name),
              subtitle: Text(peer.type.label),
              onTap: () => Navigator.pop(context, peer),
            ),
        ],
      ),
    ),
  );
}

/// Text/link sender: a floating pill on phones, a card on desktop.
class ClipboardBeam extends StatefulWidget {
  const ClipboardBeam({
    super.key,
    required this.controller,
    this.expanded = false,
  });

  final AppController controller;
  final bool expanded;

  @override
  State<ClipboardBeam> createState() => _ClipboardBeamState();
}

class _ClipboardBeamState extends State<ClipboardBeam> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_takeDraft);
    _takeDraft();
  }

  void _takeDraft() {
    final draft = widget.controller.takeDraftText();
    if (draft != null) _text.text = draft;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_takeDraft);
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final value = data?.text;
    if (value != null && value.isNotEmpty) {
      _text.text = value;
    } else {
      widget.controller.showNotice('Clipboard is empty');
    }
  }

  Future<void> _send() async {
    final value = _text.text;
    if (value.trim().isEmpty) {
      widget.controller.showNotice('Type or paste something first');
      return;
    }
    if (value.length > 60000) {
      widget.controller.showNotice('Text is too long. Send it as a file.');
      return;
    }
    final peer = await choosePeer(context, widget.controller);
    if (peer == null) return;
    if (await widget.controller.sendText(peer, value) && mounted) {
      _text.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final paste = IconButton(
      onPressed: _paste,
      tooltip: 'Paste',
      icon: Icon(Icons.content_paste_rounded, color: context.muted),
    );
    final send = FilledButton(onPressed: _send, child: const Text('Send'));
    final field = TextField(
      controller: _text,
      minLines: widget.expanded ? 4 : 1,
      maxLines: widget.expanded ? 6 : 3,
      style: TextStyle(fontSize: 14, color: context.ink),
      decoration: InputDecoration(
        hintText: 'Beam Clipboard / Text',
        hintStyle: TextStyle(color: context.muted),
      ),
    );

    if (!widget.expanded) {
      return Frosted(
        radius: 36,
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            paste,
            Expanded(child: field),
            const SizedBox(width: 8),
            send,
          ],
        ),
      );
    }
    return Frosted(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Clipboard Beam',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 12),
          field,
          const SizedBox(height: 12),
          Row(children: [paste, const Spacer(), send]),
        ],
      ),
    );
  }
}
