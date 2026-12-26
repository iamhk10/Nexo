import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

import '../core/utils/file_utils.dart';
import '../core/utils/network_utils.dart';
import '../models/peer_device.dart';
import '../models/transfer_task.dart';
import 'local_server_service.dart';

/// Peers are on the LAN, so system proxies must never be used.
Dio createLanDio() {
  final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 6)));
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () => HttpClient()..findProxy = (_) => 'DIRECT',
  );
  return dio;
}

class _SpeedMeter {
  final Stopwatch _watch = Stopwatch()..start();
  int _lastBytes = 0;
  double _speed = 0;

  double update(int bytes) {
    final ms = _watch.elapsedMilliseconds;
    if (ms >= 500) {
      final now = (bytes - _lastBytes) * 1000 / ms;
      _speed = _speed == 0 ? now : _speed * 0.6 + now * 0.4;
      _lastBytes = bytes;
      _watch.reset();
    }
    return _speed;
  }
}

class _Session {
  final _SpeedMeter meter = _SpeedMeter();
  final CancelToken cancel = CancelToken();
  final Map<String, int> sent = {};
  Completer<bool>? decision;
  Timer? watchdog;
  DateTime lastActivity = DateTime.now();
}

/// Owns every transfer: offers, downloads, progress, speed and cancellation.
class TransferManager extends ChangeNotifier {
  TransferManager({
    required this.self,
    required this.saveDirectory,
    required this.onHistory,
    Dio? dio,
    this.decisionTimeout = const Duration(seconds: 55),
    this.stallTimeout = const Duration(seconds: 45),
  }) : dio = dio ?? createLanDio();

  final DeviceInfo Function() self;
  final Future<Directory> Function() saveDirectory;
  final Future<void> Function(List<HistoryEntry> entries) onHistory;
  final Dio dio;
  final Duration decisionTimeout;
  final Duration stallTimeout;

  late LocalServerService server;

  final List<TransferTask> tasks = [];
  final Map<String, _Session> _sessions = {};
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  bool get hasActive => tasks.any((t) => !t.status.isFinished);

  TransferTask? _task(String offerId) {
    for (final t in tasks) {
      if (t.offerId == offerId) return t;
    }
    return null;
  }

  void _progressChanged() {
    final now = DateTime.now();
    if (now.difference(_lastNotify).inMilliseconds < 80) return;
    _lastNotify = now;
    notifyListeners();
  }

  // ------------------------------------------------------------------ sending

  Future<void> send(PeerDevice peer, List<TransferFile> files) async {
    if (files.isEmpty) return;
    final task = TransferTask(
      offerId: randomId(),
      direction: TransferDirection.send,
      peer: peer,
      files: files,
    );
    final session = _Session();
    _sessions[task.offerId] = session;
    tasks.add(task);
    final share = SharedOffer(files, (fileId, bytes) {
      session.sent[fileId] = bytes;
      session.lastActivity = DateTime.now();
      if (task.status != TransferStatus.transferring) return;
      task.transferred = session.sent.values.fold(0, (a, b) => a + b);
      task.speed = session.meter.update(task.transferred);
      _progressChanged();
    });
    server.share(task.offerId, share);
    notifyListeners();

    try {
      final response = await dio.postUri<Map<String, dynamic>>(
        peer.uri('/offer'),
        data: {
          'offerId': task.offerId,
          'sender': self().toJson(),
          'files': [for (final f in files) f.toJson()],
        },
        options: Options(
          contentType: Headers.jsonContentType,
          receiveTimeout: decisionTimeout + const Duration(seconds: 10),
        ),
        cancelToken: session.cancel,
      );
      if (task.status.isFinished) return;
      if (response.data?['accepted'] != true) {
        _finish(task, TransferStatus.declined);
        return;
      }
      share.accepted = true;
      task.status = TransferStatus.transferring;
      session.lastActivity = DateTime.now();
      session.watchdog = Timer.periodic(const Duration(seconds: 5), (_) {
        if (DateTime.now().difference(session.lastActivity) < stallTimeout) {
          return;
        }
        // All bytes left this device but the final confirmation got lost.
        final allSent = task.transferred >= task.totalBytes;
        _finish(
          task,
          allSent ? TransferStatus.completed : TransferStatus.failed,
          error: allSent ? null : 'Connection lost',
        );
      });
      notifyListeners();
    } on DioException catch (e) {
      if (task.status.isFinished) return;
      _finish(
        task,
        TransferStatus.failed,
        error: e.response?.statusCode == 429
            ? '${peer.name} is busy'
            : 'Could not reach ${peer.name}',
      );
    }
  }

  // ---------------------------------------------------------------- receiving

  /// Waits for the user to accept or decline [offer].
  Future<bool> handleOffer(IncomingOffer offer) async {
    if (_sessions.containsKey(offer.offerId)) return false;
    final task = TransferTask(
      offerId: offer.offerId,
      direction: TransferDirection.receive,
      peer: offer.sender,
      files: offer.files,
    );
    final session = _Session()..decision = Completer<bool>();
    _sessions[task.offerId] = session;
    tasks.add(task);
    notifyListeners();

    final accepted = await session.decision!.future.timeout(
      decisionTimeout,
      onTimeout: () => false,
    );
    if (!accepted) {
      if (!task.status.isFinished) _finish(task, TransferStatus.declined);
      return false;
    }
    task.status = TransferStatus.transferring;
    notifyListeners();
    unawaited(_download(task, session));
    return true;
  }

  void accept(String offerId) => _decide(offerId, true);
  void decline(String offerId) => _decide(offerId, false);

  void _decide(String offerId, bool accepted) {
    final decision = _sessions[offerId]?.decision;
    if (decision != null && !decision.isCompleted) decision.complete(accepted);
  }

  Future<void> _download(TransferTask task, _Session session) async {
    final sep = Platform.pathSeparator;
    File? partial;
    try {
      final base = await saveDirectory();
      // Keeps an incoming folder from merging into an existing one.
      final folders = <String, String>{};
      var done = 0;
      for (final file in task.files) {
        final segments = safeSegments(file.name);
        if (segments.length > 1) {
          segments[0] = folders[segments.first] ??=
              await uniqueName(base, segments.first);
        }
        final dir = Directory(
          [base.path, ...segments.sublist(0, segments.length - 1)].join(sep),
        );
        await dir.create(recursive: true);
        final temp = File('${dir.path}$sep.${randomId(6)}.nexopart');
        partial = temp;
        await dio.download(
          task.peer.uri('/download/${file.id}').toString(),
          temp.path,
          cancelToken: session.cancel,
          options: Options(receiveTimeout: const Duration(seconds: 30)),
          onReceiveProgress: (received, _) {
            task.transferred = done + received;
            task.speed = session.meter.update(task.transferred);
            _progressChanged();
          },
        );
        if (await temp.length() != file.size) {
          throw const FileSystemException('Incomplete file');
        }
        final name = await uniqueName(dir, segments.last);
        file.path = (await temp.rename('${dir.path}$sep$name')).path;
        partial = null;
        done += file.size;
        task.transferred = done;
      }
      if (task.status.isFinished) return;
      _finish(task, TransferStatus.completed);
      await _notifyPeer(task, 'completed');
    } catch (e) {
      try {
        await partial?.delete();
      } on FileSystemException {
        // Nothing was written.
      }
      if (task.status.isFinished) return;
      _finish(
        task,
        TransferStatus.failed,
        error: e is FileSystemException
            ? 'Could not save the file'
            : 'Connection lost',
      );
      await _notifyPeer(task, 'failed');
    }
  }

  // ------------------------------------------------------------------- shared

  Future<void> _notifyPeer(TransferTask task, String status) async {
    try {
      await dio.postUri<void>(
        task.peer.uri('/status'),
        data: {'offerId': task.offerId, 'status': status},
        options: Options(
          contentType: Headers.jsonContentType,
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
    } on DioException {
      // The other side will time out on its own.
    }
  }

  void cancel(String offerId) {
    final task = _task(offerId);
    if (task == null || task.status.isFinished) return;
    _finish(task, TransferStatus.cancelled);
    unawaited(_notifyPeer(task, 'cancelled'));
  }

  /// A status update sent by the other device.
  void handleRemoteStatus(String offerId, String status) {
    final task = _task(offerId);
    if (task == null || task.status.isFinished) return;
    switch (status) {
      case 'completed' when !task.isIncoming:
        _finish(task, TransferStatus.completed);
      case 'cancelled':
        _finish(task, TransferStatus.cancelled);
      case 'failed':
        _finish(task, TransferStatus.failed, error: 'Failed on other device');
    }
  }

  void _finish(TransferTask task, TransferStatus status, {String? error}) {
    final session = _sessions[task.offerId];
    task.status = status;
    task.error = error;
    task.speed = 0;
    session?.watchdog?.cancel();
    final decision = session?.decision;
    if (decision != null && !decision.isCompleted) decision.complete(false);
    if (status != TransferStatus.completed) session?.cancel.cancel();
    server.unshare(task.offerId);
    if (status == TransferStatus.completed) {
      task.transferred = task.totalBytes;
    }
    final saved = [
      for (final f in task.files)
        if (status == TransferStatus.completed ||
            (task.isIncoming && f.path != null))
          HistoryEntry(
            fileName: f.name,
            size: f.size,
            direction: task.direction,
            peerName: task.peer.name,
            time: DateTime.now(),
            // Sent files on phones are temporary copies, so no path is kept.
            path: task.isIncoming || !self().type.isMobile ? f.path : null,
          ),
    ];
    if (saved.isNotEmpty) unawaited(onHistory(saved));
    notifyListeners();
  }

  void dismiss(String offerId) {
    tasks.removeWhere((t) => t.offerId == offerId && t.status.isFinished);
    if (_task(offerId) == null) _sessions.remove(offerId);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final session in _sessions.values) {
      session.watchdog?.cancel();
      session.cancel.cancel();
    }
    dio.close(force: true);
    super.dispose();
  }
}
