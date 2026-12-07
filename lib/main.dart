import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:ipo_radar_monitor/screens/dashboard_screen.dart';
import 'package:ipo_radar_monitor/services/services.dart';
import 'package:ipo_radar_monitor/state/ipo_monitor_controller.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  }

  final preferences = await PreferencesService.create();
  final service = IpoRadarService();
  final controller = IpoMonitorController(
    service: service,
    preferences: preferences,
  );
  unawaited(controller.initialize());

  runApp(IpoRadarApp(controller: controller));
}

/// Top-level application widget for IPO Radar Monitor.
class IpoRadarApp extends StatelessWidget {
  final IpoMonitorController controller;

  const IpoRadarApp({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'IPO Radar Monitor',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: controller.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: DashboardScreen(controller: controller),
        );
      },
    );
  }
}
