import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_utils.dart';
import '../../models/transfer_task.dart';
import '../../services/app_controller.dart';
import 'frosted.dart';
import 'peer_bubble.dart';

/// Sits above every screen: transfer sheet, beamed text banner and notices.
class TransferOverlay extends StatefulWidget {
  const TransferOverlay({
    super.key,
    required this.controller,
    required this.child,
  });

  final AppController controller;
  final Widget child;

  @override
  State<TransferOverlay> createState() => _TransferOverlayState();
}

class _TransferOverlayState extends State<TransferOverlay> {
  final Set<String> _minimized = {};
  Timer? _noticeTimer;
  String? _shownNotice;

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChange);
  }

  void _onChange() {
    if (c.notice != _shownNotice) {
      _shownNotice = c.notice;
      _noticeTimer?.cancel();
      if (c.notice != null) {
        _noticeTimer = Timer(const Duration(seconds: 3), c.clearNotice);
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _noticeTimer?.cancel();
    super.dispose();
  }

  /// Requests needing an answer come first, then running, then finished ones.
  TransferTask? get _current {
    final tasks = c.transfers.tasks;
    for (final t in tasks) {
      if (t.isIncoming && t.status == TransferStatus.pending) return t;
    }
    for (final t in tasks.reversed) {
      if (!t.status.isFinished) return t;
    }
    return tasks.isEmpty ? null : tasks.last;
  }

  @override
  Widget build(BuildContext context) {
    final task = _current;
    final needsAnswer = task != null &&
        task.isIncoming &&
        task.status == TransferStatus.pending;
    final hidden = task != null &&
        !needsAnswer &&
        !task.status.isFinished &&
        _minimized.contains(task.offerId);
    final text = c.beamed;
    final notice = c.notice;

    return Stack(
      children: [
        widget.child,
        if (needsAnswer)
          const ModalBarrier(dismissible: false, color: Color(0x55000000)),
        Positioned(
          left: 12,
          right: 12,
          // Stays above the keyboard so Accept is never hidden.
          bottom: MediaQuery.viewInsetsOf(context).bottom,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 1.3),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
                child: task == null
                    ? const SizedBox.shrink()
                    : ConstrainedBox(
                        key: ValueKey('${task.offerId}-$hidden'),
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: hidden
                            ? _MiniPill(
                                task: task,
                                onTap: () => setState(
                                  () => _minimized.remove(task.offerId),
                                ),
                              )
                            : TransferSheet(
                                task: task,
                                controller: c,
                                onMinimize: () => setState(
                                  () => _minimized.add(task.offerId),
                                ),
                              ),
                      ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: 0,
          child: SafeArea(
            bottom: false,
            minimum: const EdgeInsets.only(top: 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (c.preparing) const _Toast('Preparing files…'),
                    if (notice != null) _Toast(notice),
                    if (text != null) _TextBanner(text: text, controller: c),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Frosted(
          radius: 30,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.ink,
            ),
          ),
        ),
      );
}

class _TextBanner extends StatelessWidget {
  const _TextBanner({required this.text, required this.controller});

  final BeamedText text;
  final AppController controller;

  @override
  Widget build(BuildContext context) => Frosted(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'From ${text.from}',
              style: TextStyle(fontSize: 12, color: context.muted),
            ),
            const SizedBox(height: 4),
            Text(
              text.text,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.ink),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: controller.dismissText,
                  child: const Text('Dismiss'),
                ),
                if (RegExp(r'^https?://\S+$', caseSensitive: false)
                    .hasMatch(text.text.trim()))
                  TextButton(
                    onPressed: () => controller.openUrl(text.text),
                    child: const Text('Open link'),
                  ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: controller.copyBeamed,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy'),
                ),
              ],
            ),
          ],
        ),
      );
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.task, required this.onTap});

  final TransferTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Frosted(
        radius: 30,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                value: task.progress,
                strokeWidth: 3,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${(task.progress * 100).floor()}% · '
              '${formatSpeed(task.speed)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.ink,
                fontFeatures: kTabular,
              ),
            ),
          ],
        ),
      );
}

IconData fileIcon(String mime) {
  if (mime.startsWith('image/')) return Icons.image_rounded;
  if (mime.startsWith('video/')) return Icons.movie_rounded;
  if (mime.startsWith('audio/')) return Icons.music_note_rounded;
  if (mime.contains('zip') || mime.contains('compressed')) {
    return Icons.folder_zip_rounded;
  }
  return Icons.insert_drive_file_rounded;
}

/// Huawei Share style bottom sheet for one transfer.
class TransferSheet extends StatelessWidget {
  const TransferSheet({
    super.key,
    required this.task,
    required this.controller,
    required this.onMinimize,
  });

  final TransferTask task;
  final AppController controller;
  final VoidCallback onMinimize;

  String get _summary {
    final count = task.files.length;
    final what = count == 1 ? task.files.first.baseName : '$count files';
    return '$what · ${formatBytes(task.totalBytes)}';
  }

  String get _title {
    final name = task.peer.name;
    return switch (task.status) {
      TransferStatus.pending =>
        task.isIncoming ? '$name wants to share' : 'Waiting for $name…',
      TransferStatus.transferring =>
        task.isIncoming ? 'Receiving from $name' : 'Sending to $name',
      TransferStatus.completed =>
        task.isIncoming ? 'Received from $name' : 'Sent to $name',
      TransferStatus.declined => 'Declined',
      TransferStatus.cancelled => 'Transfer cancelled',
      TransferStatus.failed => task.error ?? 'Transfer failed',
    };
  }

  @override
  Widget build(BuildContext context) {
    final asking = task.isIncoming && task.status == TransferStatus.pending;
    return Frosted(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      // Scrolls on very short (landscape) screens.
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (asking) ...[
            PeerAvatar(peer: task.peer, size: 56),
            const SizedBox(height: 10),
          ],
          Text(
            _title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _summary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.muted, fontFeatures: kTabular),
          ),
          const SizedBox(height: 18),
          if (asking)
            _Thumbnails(task: task)
          else
            _ProgressRing(task: task),
          if (task.status == TransferStatus.transferring) ...[
            const SizedBox(height: 12),
            Text(
              '${(task.progress * 100).floor()}%  ·  '
              '${formatSpeed(task.speed)}  ·  ${formatEta(task.eta)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.ink,
                fontFeatures: kTabular,
              ),
            ),
          ],
          const SizedBox(height: 18),
          _buttons(context),
        ],
        ),
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    final soft = FilledButton.styleFrom(
      backgroundColor: context.soft,
      foregroundColor: context.ink,
    );
    Widget pair(Widget a, Widget b) => Row(
          children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ],
        );
    final id = task.offerId;

    if (task.status.isFinished) {
      final done = FilledButton(
        style: soft,
        onPressed: () => controller.transfers.dismiss(id),
        child: const Text('Done'),
      );
      final path = task.files.first.path;
      if (task.status == TransferStatus.completed &&
          task.isIncoming &&
          path != null) {
        return pair(
          done,
          FilledButton(
            onPressed: () => controller.openPath(path),
            child: const Text('Open File'),
          ),
        );
      }
      return SizedBox(width: double.infinity, child: done);
    }
    if (task.isIncoming && task.status == TransferStatus.pending) {
      return pair(
        FilledButton(
          style: soft,
          onPressed: () => controller.transfers.decline(id),
          child: const Text('Decline'),
        ),
        FilledButton(
          onPressed: () => controller.transfers.accept(id),
          child: const Text('Accept'),
        ),
      );
    }
    return pair(
      FilledButton(
        style: soft,
        onPressed: () => controller.transfers.cancel(id),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: onMinimize, child: const Text('Hide')),
    );
  }
}

class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.task});

  final TransferTask task;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 84,
        child: Center(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            shrinkWrap: true,
            itemCount: math.min(task.files.length, 30),
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final file = task.files[i];
              final icon = Icon(
                fileIcon(file.mime),
                color: NexoColors.blue,
                size: 34,
              );
              return Container(
                width: 84,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: context.soft.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: file.hasThumbnail
                    ? Image.network(
                        task.peer.uri('/thumbnail/${file.id}').toString(),
                        fit: BoxFit.cover,
                        cacheWidth: 200,
                        errorBuilder: (_, _, _) => icon,
                      )
                    : icon,
              );
            },
          ),
        ),
      );
}

/// Progress ring that turns into an emerald check mark when finished.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.task});

  final TransferTask task;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (task.status.isFinished) {
      final ok = task.status == TransferStatus.completed;
      child = TweenAnimationBuilder<double>(
        key: ValueKey(task.status),
        tween: Tween(begin: 0.3, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (context, v, child) =>
            Transform.scale(scale: v, child: child),
        child: CircleAvatar(
          radius: 42,
          backgroundColor: ok ? NexoColors.mint : NexoColors.danger,
          child: Icon(
            ok ? Icons.check_rounded : Icons.close_rounded,
            color: Colors.white,
            size: 46,
          ),
        ),
      );
    } else {
      child = SizedBox.square(
        dimension: 84,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: task.status == TransferStatus.pending
                    ? null
                    : task.progress,
                strokeWidth: 6,
                strokeCap: StrokeCap.round,
                color: NexoColors.blue,
                backgroundColor: context.soft,
              ),
            ),
            Icon(
              fileIcon(task.files.first.mime),
              color: NexoColors.blue,
              size: 34,
            ),
          ],
        ),
      );
    }
    return SizedBox(height: 84, child: Center(child: child));
  }
}
