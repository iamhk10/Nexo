import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../models/peer_device.dart';

final Random _random = Random.secure();

/// Unguessable URL-safe identifier.
String randomId([int bytes = 16]) => base64Url
    .encode(List<int>.generate(bytes, (_) => _random.nextInt(256)))
    .replaceAll('=', '');

/// True for addresses that can only belong to the local network.
bool isLocalIPv4(String ip) {
  final parts = ip.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.any((p) => p == null || p < 0 || p > 255)) {
    return false;
  }
  final a = parts[0]!, b = parts[1]!;
  return a == 10 ||
      a == 127 ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 192 && b == 168) ||
      (a == 169 && b == 254) ||
      (a == 100 && b >= 64 && b <= 127);
}

/// Local IPv4 addresses, Wi-Fi / hotspot / Ethernet first.
Future<List<String>> localIPv4Addresses() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    int rank(NetworkInterface i) {
      final name = i.name.toLowerCase();
      if (RegExp(r'docker|veth|virbr|vmnet|vbox|vethernet|tun|utun|rmnet|ccmni')
          .hasMatch(name)) {
        return 2;
      }
      if (RegExp(r'wlan|wi-?fi|^en|^eth|^ap|swlan').hasMatch(name)) return 0;
      return 1;
    }

    interfaces.sort((a, b) => rank(a).compareTo(rank(b)));
    return [
      for (final i in interfaces)
        if (rank(i) < 2)
          for (final a in i.addresses)
            if (isLocalIPv4(a.address)) a.address,
    ];
  } on SocketException {
    return const [];
  }
}

/// Accepts `192.168.1.5`, `192.168.1.5:53317` or `http://192.168.1.5:53317`.
({String host, int port})? parseAddress(String input) {
  var text = input.trim();
  if (text.isEmpty) return null;
  if (!text.contains('://')) text = 'http://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || uri.scheme != 'http' || !isLocalIPv4(uri.host)) {
    return null;
  }
  final port = uri.hasPort ? uri.port : kDefaultPort;
  if (port < 1 || port > 65535) return null;
  return (host: uri.host, port: port);
}
