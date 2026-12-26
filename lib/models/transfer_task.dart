import 'dart:typed_data';

import 'peer_device.dart';

final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_-]{8,64}$');

bool isValidTransferId(Object? value) =>
    value is String && _idPattern.hasMatch(value);

class TransferFile {
  TransferFile({
    required this.id,
    required this.name,
    required this.size,
    this.mime = 'application/octet-stream',
    this.hasThumbnail = false,
    this.path,
    this.thumbnail,
  });

  final String id;

  /// File name, or a `/` separated relative path for folder transfers.
  final String name;
  final int size;
  final String mime;
  final bool hasThumbnail;

  /// Local path: the source on the sender, the saved file on the receiver.
  String? path;

  /// PNG preview, only held by the sender.
  final Uint8List? thumbnail;

  String get baseName => name.split('/').last;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'mime': mime,
        'hasThumbnail': hasThumbnail,
      };

  static TransferFile? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final size = json['size'];
    if (!isValidTransferId(id)) return null;
    if (name is! String || name.isEmpty || name.length > 1024) return null;
    if (size is! int || size < 0) return null;
    final mime = json['mime'];
    return TransferFile(
      id: id as String,
      name: name,
      size: size,
      mime: mime is String ? mime : 'application/octet-stream',
      hasThumbnail: json['hasThumbnail'] == true,
    );
  }
}

/// A request from another device to send files to this one.
class IncomingOffer {
  const IncomingOffer({
    required this.offerId,
    required this.sender,
    required this.files,
  });

  static const int maxFiles = 2000;

  final String offerId;
  final PeerDevice sender;
  final List<TransferFile> files;

  /// [host] is taken from the connection, never from the request body.
  static IncomingOffer? tryParse(Object? json, String host) {
    if (json is! Map) return null;
    final offerId = json['offerId'];
    final sender = DeviceInfo.tryParse(json['sender']);
    final rawFiles = json['files'];
    if (!isValidTransferId(offerId) || sender == null) return null;
    if (rawFiles is! List || rawFiles.isEmpty || rawFiles.length > maxFiles) {
      return null;
    }
    final files = <TransferFile>[];
    final ids = <String>{};
    for (final raw in rawFiles) {
      final file = TransferFile.tryParse(raw);
      if (file == null || !ids.add(file.id)) return null;
      files.add(file);
    }
    return IncomingOffer(
      offerId: offerId as String,
      sender: PeerDevice(info: sender, host: host),
      files: files,
    );
  }
}

enum TransferDirection { send, receive }

enum TransferStatus {
  pending,
  transferring,
  completed,
  declined,
  cancelled,
  failed;

  bool get isFinished => index >= completed.index;
}

class TransferTask {
  TransferTask({
    required this.offerId,
    required this.direction,
    required this.peer,
    required this.files,
  });

  final String offerId;
  final TransferDirection direction;
  final PeerDevice peer;
  final List<TransferFile> files;

  TransferStatus status = TransferStatus.pending;
  int transferred = 0;

  /// Bytes per second.
  double speed = 0;
  String? error;

  bool get isIncoming => direction == TransferDirection.receive;

  int get totalBytes => files.fold(0, (sum, f) => sum + f.size);

  double get progress {
    if (status == TransferStatus.completed) return 1;
    final total = totalBytes;
    return total == 0 ? 0 : (transferred / total).clamp(0.0, 1.0);
  }

  Duration? get eta {
    if (speed <= 0) return null;
    return Duration(seconds: ((totalBytes - transferred) / speed).ceil());
  }
}

class HistoryEntry {
  const HistoryEntry({
    required this.fileName,
    required this.size,
    required this.direction,
    required this.peerName,
    required this.time,
    this.path,
  });

  final String fileName;
  final int size;
  final TransferDirection direction;
  final String peerName;
  final DateTime time;
  final String? path;

  Map<String, dynamic> toMap() => {
        'fileName': fileName,
        'size': size,
        'direction': direction.name,
        'peerName': peerName,
        'time': time.millisecondsSinceEpoch,
        'path': path,
      };

  factory HistoryEntry.fromMap(Map<dynamic, dynamic> map) => HistoryEntry(
        fileName: map['fileName'] as String? ?? 'file',
        size: map['size'] as int? ?? 0,
        direction: TransferDirection.values.asNameMap()[map['direction']] ??
            TransferDirection.receive,
        peerName: map['peerName'] as String? ?? 'Device',
        time: DateTime.fromMillisecondsSinceEpoch(map['time'] as int? ?? 0),
        path: map['path'] as String?,
      );
}
