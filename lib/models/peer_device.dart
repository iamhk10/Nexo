import 'dart:io' show Platform;

/// Default port every Nexo device tries to listen on.
const int kDefaultPort = 53317;

enum DeviceType {
  android,
  ios,
  windows,
  macos,
  linux;

  static DeviceType parse(Object? value) =>
      DeviceType.values.asNameMap()[value] ?? DeviceType.android;

  static DeviceType get current {
    if (Platform.isIOS) return DeviceType.ios;
    if (Platform.isWindows) return DeviceType.windows;
    if (Platform.isMacOS) return DeviceType.macos;
    if (Platform.isLinux) return DeviceType.linux;
    return DeviceType.android;
  }

  bool get isMobile => this == android || this == ios;

  String get label => switch (this) {
        android => 'Android',
        ios => 'iOS',
        windows => 'Windows',
        macos => 'macOS',
        linux => 'Linux',
      };

  String get defaultName => isMobile ? 'Nexo-Phone' : 'Nexo-Laptop';
}

/// What a device says about itself.
class DeviceInfo {
  const DeviceInfo({
    required this.id,
    required this.name,
    required this.type,
    required this.port,
    this.avatar,
  });

  final String id;
  final String name;
  final DeviceType type;
  final int port;

  /// Chosen avatar; null for peers running an older version.
  final int? avatar;

  Map<String, dynamic> toJson() => {
        'id': id,
        'deviceName': name,
        'deviceType': type.name,
        'port': port,
        if (avatar != null) 'avatar': avatar,
      };

  /// Returns null when [json] is not a valid device description.
  static DeviceInfo? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['deviceName'];
    final port = int.tryParse('${json['port']}');
    if (id is! String || id.isEmpty || id.length > 64) return null;
    if (name is! String || name.trim().isEmpty) return null;
    if (port == null || port < 1 || port > 65535) return null;
    final trimmed = name.trim();
    final avatar = int.tryParse('${json['avatar']}');
    return DeviceInfo(
      id: id,
      name: trimmed.length > 40 ? trimmed.substring(0, 40) : trimmed,
      type: DeviceType.parse(json['deviceType']),
      port: port,
      avatar: avatar != null && avatar >= 0 && avatar < 1000 ? avatar : null,
    );
  }
}

/// A device reachable on the local network.
class PeerDevice {
  const PeerDevice({required this.info, required this.host});

  final DeviceInfo info;
  final String host;

  String get id => info.id;
  String get name => info.name;
  DeviceType get type => info.type;
  int? get avatar => info.avatar;

  Uri uri(String path, [Map<String, String>? query]) => Uri(
        scheme: 'http',
        host: host,
        port: info.port,
        path: path,
        queryParameters: query,
      );
}
