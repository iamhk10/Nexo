import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import '../core/utils/network_utils.dart';
import '../models/peer_device.dart';
import '../models/transfer_task.dart';

/// Files this device has offered to one peer.
class SharedOffer {
  SharedOffer(List<TransferFile> files, this.onSent)
      : files = {for (final f in files) f.id: f};

  final Map<String, TransferFile> files;

  /// Total bytes of one file that have been streamed so far.
  final void Function(String fileId, int sentBytes) onSent;

  /// Downloads are refused until the receiver has accepted.
  bool accepted = false;
}

/// The HTTP server every Nexo device runs for its peers.
class LocalServerService {
  LocalServerService({
    required this.self,
    required this.onOffer,
    required this.onText,
    required this.onPeerSeen,
    required this.onStatus,
  });

  final DeviceInfo Function() self;
  final Future<bool> Function(IncomingOffer offer) onOffer;
  final void Function(String text, PeerDevice from) onText;
  final void Function(PeerDevice peer) onPeerSeen;
  final void Function(String offerId, String status) onStatus;

  static const int _maxOfferBytes = 2 * 1024 * 1024;
  static const int _maxTextBytes = 256 * 1024;

  final Map<String, SharedOffer> _shares = {};
  HttpServer? _server;
  int _openOffers = 0;

  int get port => _server?.port ?? kDefaultPort;

  void share(String offerId, SharedOffer offer) => _shares[offerId] = offer;
  void unshare(String offerId) => _shares.remove(offerId);

  /// Binds to [preferred], or one of the next ports if it is taken.
  Future<int> start({int preferred = kDefaultPort}) async {
    final router = Router()
      ..get('/', _root)
      ..get('/ping', _ping)
      ..post('/offer', _offer)
      ..get('/thumbnail/<fileId>', _thumbnail)
      ..get('/download/<fileId>', _download)
      ..post('/beam-text', _beamText)
      ..post('/status', _status);
    final handler =
        const Pipeline().addMiddleware(_guard).addHandler(router.call);
    for (var p = preferred;; p++) {
      try {
        final server =
            await shelf_io.serve(handler, InternetAddress.anyIPv4, p);
        _server = server;
        return server.port;
      } on SocketException {
        if (p >= preferred + 9) rethrow;
      }
    }
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  static String _remoteHost(Request request) =>
      (request.context['shelf.io.connection_info'] as HttpConnectionInfo?)
          ?.remoteAddress
          .address ??
      '';

  /// Only local-network clients, and no browser pages (which send `Origin`).
  Handler _guard(Handler inner) => (request) {
        if (!isLocalIPv4(_remoteHost(request)) ||
            request.headers.containsKey('origin')) {
          return Response.forbidden('Forbidden');
        }
        return inner(request);
      };

  static Response _json(Object body) => Response.ok(
        jsonEncode(body),
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  static Future<Object?> _readJson(Request request, int limit) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in request.read()) {
      bytes.add(chunk);
      if (bytes.length > limit) return null;
    }
    try {
      return jsonDecode(utf8.decode(bytes.takeBytes()));
    } on FormatException {
      return null;
    }
  }

  Response _root(Request request) => Response.ok(
        'Nexo is running. Open the Nexo app on your other device to connect.',
      );

  Response _ping(Request request) {
    final caller = DeviceInfo.tryParse(request.url.queryParameters);
    if (caller != null && caller.id != self().id) {
      onPeerSeen(PeerDevice(info: caller, host: _remoteHost(request)));
    }
    return _json(self().toJson());
  }

  Future<Response> _offer(Request request) async {
    final offer = IncomingOffer.tryParse(
      await _readJson(request, _maxOfferBytes),
      _remoteHost(request),
    );
    if (offer == null) return Response.badRequest();
    if (_openOffers >= 3) return Response(429);
    _openOffers++;
    try {
      return _json({'accepted': await onOffer(offer)});
    } finally {
      _openOffers--;
    }
  }

  TransferFile? _sharedFile(String fileId) {
    for (final offer in _shares.values) {
      final file = offer.files[fileId];
      if (file != null) return file;
    }
    return null;
  }

  Response _thumbnail(Request request, String fileId) {
    final bytes = _sharedFile(fileId)?.thumbnail;
    if (bytes == null) return Response.notFound('No preview');
    return Response.ok(bytes, headers: {'content-type': 'image/png'});
  }

  Future<Response> _download(Request request, String fileId) async {
    for (final offer in _shares.values) {
      final file = offer.files[fileId];
      final path = file?.path;
      if (file == null || path == null) continue;
      if (!offer.accepted) return Response.forbidden('Not accepted');
      final source = File(path);
      if (!await source.exists()) return Response.notFound('File moved');
      var sent = 0;
      offer.onSent(fileId, 0);
      // Streamed straight from disk, so size is not limited by memory.
      final stream = source.openRead(0, file.size).map((chunk) {
        sent += chunk.length;
        offer.onSent(fileId, sent);
        return chunk;
      });
      return Response.ok(
        stream,
        headers: {
          'content-type': file.mime,
          'content-length': '${file.size}',
        },
        context: {'shelf.io.buffer_output': false},
      );
    }
    return Response.notFound('Unknown file');
  }

  Future<Response> _beamText(Request request) async {
    final body = await _readJson(request, _maxTextBytes);
    if (body is! Map) return Response.badRequest();
    final text = body['text'];
    final sender = DeviceInfo.tryParse(body['sender']);
    if (text is! String || text.isEmpty || sender == null) {
      return Response.badRequest();
    }
    onText(text, PeerDevice(info: sender, host: _remoteHost(request)));
    return _json({'ok': true});
  }

  Future<Response> _status(Request request) async {
    final body = await _readJson(request, 1024);
    if (body is! Map) return Response.badRequest();
    final offerId = body['offerId'];
    final status = body['status'];
    if (!isValidTransferId(offerId) || status is! String) {
      return Response.badRequest();
    }
    onStatus(offerId as String, status);
    return _json({'ok': true});
  }
}
