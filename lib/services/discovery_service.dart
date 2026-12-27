import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';

import '../core/utils/network_utils.dart';
import '../models/peer_device.dart';

const String kServiceType = '_nexo._tcp';

/// Advertises this device over mDNS and reports the other Nexo devices.
class DiscoveryService {
  DiscoveryService({required this.onFound, required this.onLost});

  /// Every address the peer might be reachable on, best first.
  final void Function(DeviceInfo info, List<String> hosts) onFound;
  final void Function(String deviceId) onLost;

  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _events;
  final Map<String, String> _idByService = {};

  /// Returns false when mDNS is not available (for example no Avahi on Linux).
  Future<bool> start(DeviceInfo self) async {
    await stop();
    try {
      final addresses = await localIPv4Addresses();
      final broadcast = BonsoirBroadcast(
        service: BonsoirService(
          name: 'Nexo-${self.id.substring(0, 8)}',
          type: kServiceType,
          port: self.port,
          attributes: {
            'id': self.id,
            'deviceName': self.name,
            'deviceType': self.type.name,
            'port': '${self.port}',
            if (self.avatar != null) 'avatar': '${self.avatar}',
            'ip': addresses.take(3).join(','),
          },
        ),
      );
      _broadcast = broadcast;
      await broadcast.initialize();
      await broadcast.start();

      final discovery = BonsoirDiscovery(type: kServiceType);
      _discovery = discovery;
      await discovery.initialize();
      _events = discovery.eventStream!.listen((event) {
        switch (event) {
          case BonsoirDiscoveryServiceFoundEvent():
            event.service.resolve(discovery.serviceResolver);
          case BonsoirDiscoveryServiceResolvedEvent():
            _resolved(event.service, self.id);
          case BonsoirDiscoveryServiceUpdatedEvent():
            _resolved(event.service, self.id);
          case BonsoirDiscoveryServiceLostEvent():
            final id = _idByService.remove(event.service.name);
            if (id != null) onLost(id);
          default:
            break;
        }
      });
      await discovery.start();
      return true;
    } catch (e) {
      debugPrint('mDNS unavailable: $e');
      return false;
    }
  }

  void _resolved(BonsoirService service, String selfId) {
    final info = DeviceInfo.tryParse(service.attributes);
    if (info == null || info.id == selfId) return;
    _idByService[service.name] = info.id;
    final hosts = <String>{
      ...(service.attributes['ip'] ?? '').split(','),
      ...service.hostAddresses,
    }.where(isLocalIPv4).toList();
    if (hosts.isNotEmpty) onFound(info, hosts);
  }

  Future<void> stop() async {
    await _events?.cancel();
    _events = null;
    try {
      await _discovery?.stop();
      await _broadcast?.stop();
    } catch (e) {
      debugPrint('mDNS stop failed: $e');
    }
    _discovery = null;
    _broadcast = null;
    _idByService.clear();
  }
}
