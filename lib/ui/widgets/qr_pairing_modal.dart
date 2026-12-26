import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../services/app_controller.dart';
import 'frosted.dart';

Future<void> showQrPairing(BuildContext context, AppController controller) {
  controller.refreshAddresses();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => _QrPairing(controller: controller),
  );
}

class _QrPairing extends StatefulWidget {
  const _QrPairing({required this.controller});

  final AppController controller;

  @override
  State<_QrPairing> createState() => _QrPairingState();
}

class _QrPairingState extends State<_QrPairing> {
  final _address = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _connect(String value) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.controller.connectTo(value);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      widget.controller.showNotice('Device connected');
    } else {
      setState(() {
        _busy = false;
        _error = 'No Nexo device at that address on this network.';
      });
    }
  }

  Future<void> _scan() async {
    final value = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _Scanner()),
    );
    if (value != null && mounted) await _connect(value);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final mobile = controller.deviceType.isMobile;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Frosted(
          radius: 28,
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final address = controller.addresses.isEmpty
                    ? null
                    : 'http://${controller.addresses.first}:'
                        '${controller.server.port}';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'QR Pairing',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (address == null)
                      Text(
                        'Not connected to Wi-Fi or a hotspot.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.muted),
                      )
                    else ...[
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: QrImageView(data: address, size: 180),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: address));
                          controller.showNotice('Address copied');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: Text(address),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (mobile)
                      FilledButton.icon(
                        onPressed: _busy ? null : _scan,
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: const Text('Scan QR code'),
                      ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      decoration: BoxDecoration(
                        color: context.soft.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _address,
                              keyboardType: TextInputType.url,
                              onSubmitted: _connect,
                              decoration: const InputDecoration(
                                hintText: 'IP address, e.g. 192.168.1.5',
                              ),
                            ),
                          ),
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _connect(_address.text),
                            child: Text(_busy ? '…' : 'Connect'),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: NexoColors.danger),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Scanner extends StatefulWidget {
  const _Scanner();

  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  bool _done = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('Scan the other device'),
        ),
        body: MobileScanner(
          onDetect: (capture) {
            if (_done) return;
            for (final code in capture.barcodes) {
              final value = code.rawValue;
              if (value == null) continue;
              _done = true;
              Navigator.pop(context, value);
              return;
            }
          },
          errorBuilder: (context, error) => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Camera is not available. Allow camera access, or type the '
                'IP address instead.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      );
}
