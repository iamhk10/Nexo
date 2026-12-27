import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/platform/native_bridge.dart';
import '../core/utils/file_utils.dart';
import '../core/utils/network_utils.dart';
import '../models/avatars.dart';
import '../models/peer_device.dart';
import '../models/transfer_task.dart';
import 'discovery_service.dart';
import 'local_server_service.dart';
import 'storage_service.dart';
import 'transfer_manager.dart';

/// Text or a link beamed from another device.
class BeamedText {
  const BeamedText(this.text, this.from);
  final String text;
  final String from;
}

/// A local file chosen for sending.
typedef PickedItem = ({String path, String name});

/// Application state shared by all screens.
class AppController extends ChangeNotifier {
  AppController(this.storage, {DeviceType? deviceType})
      : deviceType = deviceType ?? DeviceType.current {
    transfers = TransferManager(
      self: () => self,
      saveDirectory: _saveDirectory,
      onHistory: (entries) async {
        await storage.addHistory(entries);
        notifyListeners();
      },
    );
    server = LocalServerService(
      self: () => self,
      onOffer: transfers.handleOffer,
      onStatus: transfers.handleRemoteStatus,
      onText: (text, from) {
        addPeer(from);
        beamed = BeamedText(text, from.name);
        notifyListeners();
      },
      onPeerSeen: addPeer,
    );
    transfers.server = server;
    transfers.addListener(_transfersChanged);
  }

  final StorageService storage;
  final DeviceType deviceType;
  late final TransferManager transfers;
  late final LocalServerService server;
  late final DiscoveryService discovery = DiscoveryService(
    onFound: _found,
    onLost: removePeer,
  );

  final Map<String, PeerDevice> _peers = {};
  final Map<String, int> _misses = {};
  Timer? _heartbeat;
  bool _keepingScreenOn = false;
  final Map<String, TransferStatus> _seenStatus = {};

  List<String> addresses = const [];
  List<PickedItem> pending = const [];
  BeamedText? beamed;
  String? notice;
  bool preparing = false;
  bool ready = false;
  bool mdnsAvailable = true;

  List<PeerDevice> get peers => _peers.values.toList();

  String get deviceName => storage.deviceName ?? deviceType.defaultName;

  DeviceInfo get self => DeviceInfo(
        id: storage.deviceId,
        name: deviceName,
        type: deviceType,
        port: server.port,
        avatar: avatar,
      );

  /// Until one is chosen, a stable pick based on the device ID.
  int get avatar =>
      storage.avatar ??
      storage.deviceId.codeUnits.fold<int>(0, (a, b) => a + b) %
          kAvatarNames.length;

  Future<void> saveProfile(String name, int avatar) async {
    final clean = name.trim();
    if (clean.isNotEmpty) {
      await storage.setDeviceName(
        clean.length > 40 ? clean.substring(0, 40) : clean,
      );
    }
    await storage.setAvatar(avatar);
    notifyListeners();
    // Tell nearby devices straight away.
    if (ready) {
      mdnsAvailable = await discovery.start(self);
      for (final peer in peers) {
        unawaited(_ping(peer.host, peer.info.port));
      }
    }
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    await storage.setOnboarded();
    notifyListeners();
    await init();
  }

  Future<void> openUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    var opened = false;
    if (uri != null && (uri.isScheme('http') || uri.isScheme('https'))) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint('Link failed: $e');
      }
    }
    if (!opened) showNotice('Could not open the link');
  }

  Future<void> init() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        // Copies left behind by earlier sessions.
        await FilePicker.clearTemporaryFiles();
      }
    } catch (_) {}
    try {
      await NativeBridge.requestLocalNetwork();
      await server.start();
      mdnsAvailable = await discovery.start(self);
      ready = true;
    } catch (e) {
      debugPrint('Start failed: $e');
      showNotice('Could not start sharing. Check your network and reopen Nexo.');
    }
    await refreshAddresses();
    _heartbeat = Timer.periodic(const Duration(seconds: 7), (_) => _beat());
    NativeBridge.listenForShares(_takeShared);
    await _takeShared();
  }

  Future<void> refreshAddresses() async {
    addresses = await localIPv4Addresses();
    notifyListeners();
  }

  void showNotice(String message) {
    notice = message;
    notifyListeners();
  }

  void clearNotice() {
    notice = null;
    notifyListeners();
  }

  /// A buzz for a new request and for a finished transfer.
  void _haptics() {
    for (final task in transfers.tasks) {
      if (_seenStatus[task.offerId] == task.status) continue;
      _seenStatus[task.offerId] = task.status;
      if (task.isIncoming && task.status == TransferStatus.pending) {
        unawaited(HapticFeedback.heavyImpact());
      } else if (task.status == TransferStatus.completed) {
        unawaited(HapticFeedback.mediumImpact());
      }
    }
  }

  void _transfersChanged() {
    _haptics();
    final active = transfers.hasActive;
    if (active != _keepingScreenOn) {
      _keepingScreenOn = active;
      unawaited(NativeBridge.keepScreenOn(active).catchError((_) {}));
    }
    notifyListeners();
  }

  // -------------------------------------------------------------------- peers

  void addPeer(PeerDevice peer) {
    if (peer.id == storage.deviceId) return;
    final old = _peers[peer.id];
    _misses.remove(peer.id);
    _peers[peer.id] = peer;
    if (old == null || old.name != peer.name || old.host != peer.host) {
      notifyListeners();
    }
  }

  void removePeer(String id) {
    if (_peers.remove(id) != null) notifyListeners();
  }

  Future<PeerDevice?> _ping(String host, int port) async {
    try {
      final uri = Uri(
        scheme: 'http',
        host: host,
        port: port,
        path: '/ping',
        queryParameters: {
          for (final e in self.toJson().entries) e.key: '${e.value}',
        },
      );
      final response = await transfers.dio
          .getUri<Map<String, dynamic>>(uri)
          .timeout(const Duration(seconds: 4));
      final info = DeviceInfo.tryParse(response.data);
      return info == null ? null : PeerDevice(info: info, host: host);
    } catch (_) {
      return null;
    }
  }

  Future<void> _found(DeviceInfo info, List<String> hosts) async {
    for (final host in hosts) {
      final peer = await _ping(host, info.port);
      if (peer != null && peer.id == info.id) {
        addPeer(peer);
        return;
      }
    }
  }

  /// Keeps the device list honest and tells peers we are still here.
  Future<void> _beat() async {
    await checkNetwork();
    for (final peer in peers) {
      final alive = await _ping(peer.host, peer.info.port);
      if (alive != null && alive.id == peer.id) {
        addPeer(alive);
      } else if (!transfers.hasActive) {
        final misses = (_misses[peer.id] ?? 0) + 1;
        _misses[peer.id] = misses;
        if (misses >= 2) removePeer(peer.id);
      }
    }
  }

  /// Re-announces this device after switching Wi-Fi or hotspot.
  Future<void> checkNetwork() async {
    final current = await localIPv4Addresses();
    if (listEquals(current, addresses)) return;
    addresses = current;
    if (ready && !transfers.hasActive) {
      mdnsAvailable = await discovery.start(self);
    }
    notifyListeners();
  }

  /// Connects by address or scanned QR code, for routers that block mDNS.
  Future<bool> connectTo(String input) async {
    final address = parseAddress(input);
    if (address == null) return false;
    final peer = await _ping(address.host, address.port);
    if (peer == null || peer.id == storage.deviceId) return false;
    addPeer(peer);
    return true;
  }

  Future<void> setThemeMode(String mode) async {
    await storage.setThemeMode(mode);
    notifyListeners();
  }

  // ------------------------------------------------------------------ sending

  Future<List<PickedItem>> pickFiles({bool mediaOnly = false}) async {
    preparing = true;
    notifyListeners();
    try {
      final files = await FilePicker.pickFiles(
        type: mediaOnly ? FileType.media : FileType.any,
      );
      return [
        for (final f in files)
          if (f.path != null) (path: f.path!, name: f.name),
      ];
    } catch (e) {
      showNotice('Could not open the file picker.');
      return const [];
    } finally {
      preparing = false;
      notifyListeners();
    }
  }

  /// Desktop only: mobile systems do not allow listing arbitrary folders.
  Future<List<PickedItem>> pickFolder() async {
    // ignore: deprecated_member_use
    final path = await FilePicker.getDirectoryPath();
    if (path == null) return const [];
    return itemsFromPaths([path]);
  }

  Future<List<PickedItem>> itemsFromPaths(List<String> paths) async {
    final items = <PickedItem>[];
    for (final path in paths) {
      try {
        if (await FileSystemEntity.isDirectory(path)) {
          items.addAll([
            for (final f in await listFolder(path))
              (path: f.path, name: f.name),
          ]);
        } else {
          items.add((path: path, name: path.split(RegExp(r'[/\\]')).last));
        }
      } on FileSystemException {
        showNotice('Some items could not be read.');
      }
    }
    return items;
  }

  void setPending(List<PickedItem> items) {
    pending = items;
    notifyListeners();
  }

  Future<void> sendItems(PeerDevice peer, List<PickedItem> items) async {
    if (items.isEmpty) return;
    if (items.length > IncomingOffer.maxFiles) {
      showNotice('You can send up to ${IncomingOffer.maxFiles} files at once.');
      return;
    }
    preparing = true;
    notifyListeners();
    final files = <TransferFile>[];
    var previews = 0;
    for (final item in items) {
      try {
        final size = await File(item.path).length();
        final mime = lookupMimeType(item.name) ?? 'application/octet-stream';
        Uint8List? thumbnail;
        if (previews < 12 &&
            mime.startsWith('image/') &&
            size < 25 * 1024 * 1024) {
          thumbnail = await _thumbnail(item.path);
          if (thumbnail != null) previews++;
        }
        files.add(TransferFile(
          id: randomId(),
          name: item.name,
          size: size,
          mime: mime,
          path: item.path,
          thumbnail: thumbnail,
          hasThumbnail: thumbnail != null,
        ));
      } on FileSystemException {
        showNotice('Could not read ${item.name}');
      }
    }
    preparing = false;
    pending = const [];
    notifyListeners();
    unawaited(transfers.send(peer, files));
  }

  Future<Uint8List?> _thumbnail(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(path);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final codec = await descriptor.instantiateCodec(targetWidth: 200);
      final frame = await codec.getNextFrame();
      final data =
          await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<bool> sendText(PeerDevice peer, String text) async {
    try {
      await transfers.dio.postUri<void>(
        peer.uri('/beam-text'),
        data: {'text': text, 'sender': self.toJson()},
      );
      showNotice('Sent to ${peer.name}');
      return true;
    } catch (_) {
      showNotice('Could not reach ${peer.name}');
      return false;
    }
  }

  Future<void> sayHi(PeerDevice peer) =>
      sendText(peer, '👋 Hi from $deviceName!');

  /// Offers the same files to every nearby device.
  Future<void> sendToAll(List<PickedItem> items) async {
    for (final peer in peers) {
      await sendItems(peer, items);
    }
  }

  void dismissText() {
    beamed = null;
    notifyListeners();
  }

  Future<void> copyBeamed() async {
    final text = beamed?.text;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    beamed = null;
    showNotice('Copied to clipboard');
  }

  /// Text shared into Nexo waits here until the dock picks it up.
  String? draftText;

  String? takeDraftText() {
    final text = draftText;
    draftText = null;
    return text;
  }

  Future<void> _takeShared() async {
    try {
      final shared = await NativeBridge.takeSharedContent();
      if (shared.isEmpty) return;
      if (shared.files.isNotEmpty) pending = shared.files;
      if (shared.files.isEmpty) draftText = shared.text;
      notifyListeners();
    } catch (e) {
      debugPrint('Share failed: $e');
    }
  }

  // ------------------------------------------------------------------ history

  Future<void> openPath(String path) async {
    var opened = false;
    try {
      opened = await NativeBridge.openFile(path);
    } catch (e) {
      debugPrint('Open failed: $e');
    }
    if (!opened) showNotice('No app can open this file. It is in: $path');
  }

  Future<void> clearHistory() async {
    await storage.clearHistory();
    notifyListeners();
  }

  Future<Directory> _saveDirectory() async {
    final candidates = <Future<String?> Function()>[
      if (Platform.isAndroid) NativeBridge.publicDownloads,
      if (Platform.isAndroid)
        () async => (await getExternalStorageDirectory())?.path,
      if (!Platform.isAndroid && !Platform.isIOS)
        () async => (await getDownloadsDirectory())?.path,
      () async => (await getApplicationDocumentsDirectory()).path,
    ];
    for (final candidate in candidates) {
      try {
        final base = await candidate();
        if (base == null) continue;
        final dir = Directory('$base${Platform.pathSeparator}Nexo');
        await dir.create(recursive: true);
        final probe = File('${dir.path}${Platform.pathSeparator}.probe');
        await probe.writeAsString('');
        await probe.delete();
        return dir;
      } catch (e) {
        debugPrint('Save location unavailable: $e');
      }
    }
    throw const FileSystemException('No writable folder');
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    unawaited(discovery.stop());
    unawaited(server.stop());
    transfers.removeListener(_transfersChanged);
    transfers.dispose();
    super.dispose();
  }
}
