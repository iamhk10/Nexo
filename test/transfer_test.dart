// Runs two complete Nexo "devices" against each other over loopback.
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexo/core/utils/network_utils.dart';
import 'package:nexo/models/peer_device.dart';
import 'package:nexo/models/transfer_task.dart';
import 'package:nexo/services/local_server_service.dart';
import 'package:nexo/services/transfer_manager.dart';

class Node {
  Node(this.name, this.folder);

  final String name;
  final Directory folder;
  final List<HistoryEntry> history = [];
  final List<String> texts = [];
  late final TransferManager manager;
  late final LocalServerService server;

  DeviceInfo get info => DeviceInfo(
        id: 'id-$name',
        name: name,
        type: DeviceType.linux,
        port: server.port,
      );

  PeerDevice get asPeer => PeerDevice(info: info, host: '127.0.0.1');

  Future<void> start() async {
    manager = TransferManager(
      self: () => info,
      saveDirectory: () async => folder,
      onHistory: (entries) async => history.addAll(entries),
    );
    server = LocalServerService(
      self: () => info,
      onOffer: manager.handleOffer,
      onStatus: manager.handleRemoteStatus,
      onText: (text, _) => texts.add(text),
      onPeerSeen: (_) {},
    );
    manager.server = server;
    await server.start(preferred: 0);
  }

  Future<void> stop() async {
    manager.dispose();
    await server.stop();
  }
}

Future<void> waitFor(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 20)) fail('Timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  late Directory root;
  late Node sender;
  late Node receiver;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('nexo_test');
    sender = Node('sender', await Directory('${root.path}/out').create());
    receiver = Node('receiver', await Directory('${root.path}/in').create());
    await sender.start();
    await receiver.start();
  });

  tearDown(() async {
    await sender.stop();
    await receiver.stop();
    await root.delete(recursive: true);
  });

  Future<TransferFile> file(String name, int size) async {
    final random = Random(size);
    final source = File('${sender.folder.path}/${randomId(6)}');
    await source.writeAsBytes(
      List<int>.generate(size, (_) => random.nextInt(256)),
    );
    return TransferFile(
      id: randomId(),
      name: name,
      size: size,
      path: source.path,
    );
  }

  test('accepted files arrive byte for byte', () async {
    final files = [
      await file('big.bin', 6 * 1024 * 1024),
      await file('album/a.txt', 100),
      await file('album/deep/b.txt', 0),
      await file('../../evil.txt', 10),
    ];
    final sending = sender.manager.send(receiver.asPeer, files);
    await waitFor(() => receiver.manager.tasks.isNotEmpty);
    final incoming = receiver.manager.tasks.single;
    receiver.manager.accept(incoming.offerId);
    await sending;
    await waitFor(
      () => sender.manager.tasks.single.status.isFinished &&
          incoming.status.isFinished,
    );

    expect(incoming.status, TransferStatus.completed);
    expect(sender.manager.tasks.single.status, TransferStatus.completed);
    for (var i = 0; i < files.length; i++) {
      final saved = incoming.files[i].path!;
      expect(saved, startsWith(receiver.folder.path));
      expect(
        await File(saved).readAsBytes(),
        await File(files[i].path!).readAsBytes(),
      );
    }
    expect(await File('${root.path}/evil.txt').exists(), isFalse);
    expect(receiver.history, hasLength(4));
    expect(sender.history, hasLength(4));
  });

  test('declining sends nothing', () async {
    final sending =
        sender.manager.send(receiver.asPeer, [await file('a.bin', 50)]);
    await waitFor(() => receiver.manager.tasks.isNotEmpty);
    receiver.manager.decline(receiver.manager.tasks.single.offerId);
    await sending;
    expect(sender.manager.tasks.single.status, TransferStatus.declined);
    expect(receiver.folder.listSync(), isEmpty);
  });

  test('sender can withdraw an offer', () async {
    final sending =
        sender.manager.send(receiver.asPeer, [await file('a.bin', 50)]);
    await waitFor(() => receiver.manager.tasks.isNotEmpty);
    sender.manager.cancel(sender.manager.tasks.single.offerId);
    await sending;
    await waitFor(() => receiver.manager.tasks.single.status.isFinished);
    expect(receiver.manager.tasks.single.status, TransferStatus.cancelled);
  });

  test('server refuses unaccepted downloads and browser requests', () async {
    final shared = await file('secret.bin', 20);
    sender.server.share('offer-123456', SharedOffer([shared], (_, _) {}));
    final dio = createLanDio()..options.validateStatus = (_) => true;
    final url = sender.asPeer.uri('/download/${shared.id}').toString();

    expect((await dio.get<dynamic>(url)).statusCode, 403);
    final unknown = sender.asPeer.uri('/download/nope').toString();
    expect((await dio.get<dynamic>(unknown)).statusCode, 404);
    final fromBrowser = await dio.get<dynamic>(
      sender.asPeer.uri('/ping').toString(),
      options: Options(headers: {'origin': 'http://evil.example'}),
    );
    expect(fromBrowser.statusCode, 403);
    dio.close();
  });

  test('beamed text is delivered', () async {
    final dio = createLanDio();
    await dio.postUri<void>(
      receiver.asPeer.uri('/beam-text'),
      data: {'text': 'https://example.com', 'sender': sender.info.toJson()},
    );
    expect(receiver.texts, ['https://example.com']);
    dio.close();
  });
}
