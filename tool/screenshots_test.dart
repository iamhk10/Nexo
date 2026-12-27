// Renders the real screens to store/screenshots.
// Run: flutter test --update-goldens tool/screenshots_test.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexo/main.dart';
import 'package:nexo/models/peer_device.dart';
import 'package:nexo/models/transfer_task.dart';
import 'package:nexo/services/app_controller.dart';
import 'package:nexo/services/storage_service.dart';

Future<void> _loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final path in files) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

PeerDevice _peer(String id, String name, DeviceType type) => PeerDevice(
      info: DeviceInfo(
        id: id,
        name: name,
        type: type,
        port: 53317,
        avatar: const {'a': 3, 'b': 0, 'c': 4}[id],
      ),
      host: '192.168.1.20',
    );

Future<AppController> _controller(
  DeviceType type, {
  String? theme,
  bool firstRun = false,
}) async {
  final storage = StorageService();
  if (theme != null) await storage.setThemeMode(theme);
  if (!firstRun) await storage.setOnboarded();
  await storage.setAvatar(1);
  await storage.setDeviceName('Turbo Fox');
  final controller = AppController(storage, deviceType: type)
    ..ready = true
    ..addresses = const ['192.168.1.10'];
  controller
    ..addPeer(_peer('a', 'Office Laptop', DeviceType.windows))
    ..addPeer(_peer('b', 'Pixel', DeviceType.android))
    ..addPeer(_peer('c', 'MacBook', DeviceType.macos));
  await storage.addHistory([
    HistoryEntry(
      fileName: 'Lecture notes.pdf',
      size: 2400000,
      direction: TransferDirection.receive,
      peerName: 'Office Laptop',
      time: DateTime(2026, 12, 20, 10, 30),
    ),
    HistoryEntry(
      fileName: 'Holiday video.mp4',
      size: 734000000,
      direction: TransferDirection.send,
      peerName: 'MacBook',
      time: DateTime(2026, 12, 21, 18, 5),
    ),
  ]);
  return controller;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const symbols = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';
    if (File(symbols).existsSync()) {
      await _loadFont('NexoSymbols', [symbols]);
    }
    await _loadFont('PlusJakartaSans', [
      for (final w in ['Regular', 'SemiBold', 'Bold', 'ExtraBold'])
        'assets/fonts/PlusJakartaSans-$w.ttf',
    ]);
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).path;
    await _loadFont('MaterialIcons', [icons]);
    await _loadFont('packages/material_ui/MaterialIcons', [icons]);
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Size size,
    double ratio,
    Future<AppController> Function() build, {
    Future<void> Function(AppController c)? then,
  }) async {
    debugDisableShadows = false;
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final controller = await build();
    await tester.pumpWidget(NexoApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 100));
    await then?.call(controller);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(NexoApp),
      matchesGoldenFile('../store/screenshots/$name.png'),
    );
    debugDisableShadows = true;
  }

  const phone = Size(360, 720);

  testWidgets('home', (tester) async {
    await shoot(tester, '1_home', phone, 3,
        () => _controller(DeviceType.android));
  });

  testWidgets('home dark', (tester) async {
    await shoot(tester, '2_home_dark', phone, 3,
        () => _controller(DeviceType.android, theme: 'dark'));
  });

  testWidgets('incoming request', (tester) async {
    late AppController c;
    await shoot(
      tester,
      '3_incoming',
      phone,
      3,
      () async => c = await _controller(DeviceType.android),
      then: (controller) async {
        controller.transfers.handleOffer(IncomingOffer(
          offerId: 'offer-000001',
          sender: controller.peers.first,
          files: [
            TransferFile(
                id: 'file-000001',
                name: 'Circuit.png',
                size: 420000,
                mime: 'image/png'),
            TransferFile(
                id: 'file-000002',
                name: 'Demo.mp4',
                size: 52000000,
                mime: 'video/mp4'),
            TransferFile(
                id: 'file-000003', name: 'Report.pdf', size: 1200000),
          ],
        ));
      },
    );
    c.transfers.decline('offer-000001');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('transfer progress', (tester) async {
    await shoot(
      tester,
      '4_progress',
      phone,
      3,
      () => _controller(DeviceType.android),
      then: (c) async {
        final task = TransferTask(
          offerId: 'offer-000002',
          direction: TransferDirection.receive,
          peer: c.peers.first,
          files: [
            TransferFile(
                id: 'file-000001',
                name: 'Movie.mp4',
                size: 1500000000,
                mime: 'video/mp4'),
          ],
        )
          ..status = TransferStatus.transferring
          ..transferred = 930000000
          ..speed = 38.4 * 1024 * 1024;
        c.transfers.tasks.add(task);
        c.showNotice('Receiving');
        c.clearNotice();
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        c.transfers.notifyListeners();
      },
    );
  });

  testWidgets('onboarding', (tester) async {
    await shoot(tester, '6_welcome', phone, 3,
        () => _controller(DeviceType.android, firstRun: true));
  });

  testWidgets('profile', (tester) async {
    await shoot(
      tester,
      '7_profile',
      phone,
      3,
      () => _controller(DeviceType.android),
      then: (_) async {
        await tester.tap(find.byKey(const ValueKey('my-profile')));
        await tester.pump();
      },
    );
  });

  testWidgets('about', (tester) async {
    await shoot(
      tester,
      '8_about',
      phone,
      3,
      () => _controller(DeviceType.android),
      then: (_) async {
        await tester.tap(find.byKey(const ValueKey('my-profile')));
        await tester.pump(const Duration(seconds: 1));
        await tester.scrollUntilVisible(find.text('About Nexo'), 200,
            scrollable: find.byType(Scrollable).last);
        await tester.tap(find.text('About Nexo'));
        await tester.pump();
        await tester.runAsync(() => precacheImage(
              const AssetImage('store/icon_512.png'),
              tester.element(find.byType(NexoApp)),
            ));
      },
    );
  });

  testWidgets('offline', (tester) async {
    await shoot(tester, '9_offline', phone, 3, () async {
      final c = await _controller(DeviceType.android);
      c
        ..addresses = const []
        ..removePeer('a')
        ..removePeer('b')
        ..removePeer('c');
      return c;
    });
  });

  testWidgets('desktop', (tester) async {
    await shoot(tester, '5_desktop', const Size(1200, 760), 1.5,
        () => _controller(DeviceType.windows));
  });
}
