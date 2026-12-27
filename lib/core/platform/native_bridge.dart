import 'dart:io';

import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';

/// Things handed to Nexo from Android's "Share" sheet.
class SharedContent {
  const SharedContent({this.files = const [], this.text});

  final List<({String path, String name})> files;
  final String? text;

  bool get isEmpty => files.isEmpty && (text == null || text!.isEmpty);
}

/// The few platform features Flutter does not provide. See MainActivity.kt.
class NativeBridge {
  static const MethodChannel _channel = MethodChannel('nexo/native');

  static void listenForShares(Future<void> Function() onArrived) {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'sharedArrived') await onArrived();
    });
  }

  static Future<SharedContent> takeSharedContent() async {
    if (!Platform.isAndroid) return const SharedContent();
    final map = await _channel.invokeMapMethod<String, dynamic>('takeShared');
    if (map == null) return const SharedContent();
    return SharedContent(
      text: map['text'] as String?,
      files: [
        for (final f in (map['files'] as List? ?? const []))
          (path: (f as Map)['path'] as String, name: f['name'] as String),
      ],
    );
  }

  /// Android 17+ asks the user before an app may talk to the local network.
  static Future<void> requestLocalNetwork() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<bool>('requestLocalNetwork');
  }

  /// Public `Download` folder, asking for storage access on old Android.
  static Future<String?> publicDownloads() async {
    if (!Platform.isAndroid) return null;
    return _channel.invokeMethod<String>('publicDownloads');
  }

  static Future<void> keepScreenOn(bool on) async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('keepScreenOn', on);
  }

  static Future<void> openWifiSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openWifi');
  }

  static Future<void> openHotspotSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openHotspot');
  }

  /// Returns false when no app can open the file.
  static Future<bool> openFile(String path) async {
    if (Platform.isAndroid) {
      return await _channel.invokeMethod<bool>('openFile', path) ?? false;
    }
    final result = await OpenFilex.open(path);
    return result.type == ResultType.done;
  }
}
