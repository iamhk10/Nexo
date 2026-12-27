import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'services/app_controller.dart';
import 'services/storage_service.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/widgets/huawei_transfer_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Plus Jakarta Sans'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
  });
  final storage = StorageService();
  try {
    await storage.open();
  } catch (e) {
    debugPrint('Storage unavailable, using memory: $e');
  }
  final controller = AppController(storage);
  runApp(NexoApp(controller: controller));
  // On first launch sharing starts when onboarding is finished.
  if (storage.onboarded) unawaited(controller.init());
}

class NexoApp extends StatefulWidget {
  const NexoApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<NexoApp> createState() => _NexoAppState();
}

class _NexoAppState extends State<NexoApp> {
  late String _mode = widget.controller.storage.themeMode;
  late bool _onboarded = widget.controller.storage.onboarded;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
  }

  void _onChange() {
    final mode = widget.controller.storage.themeMode;
    final onboarded = widget.controller.storage.onboarded;
    if (mode != _mode || onboarded != _onboarded) {
      setState(() {
        _mode = mode;
        _onboarded = onboarded;
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nexo',
        debugShowCheckedModeBanner: false,
        theme: buildNexoTheme(Brightness.light),
        darkTheme: buildNexoTheme(Brightness.dark),
        themeMode: ThemeMode.values.asNameMap()[_mode] ?? ThemeMode.light,
        builder: (context, child) => TransferOverlay(
          controller: widget.controller,
          child: child!,
        ),
        home: _onboarded
            ? HomeScreen(controller: widget.controller)
            : OnboardingScreen(controller: widget.controller),
      );
}
