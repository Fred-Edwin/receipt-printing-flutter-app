import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'config/theme.dart';
import 'providers/app_provider.dart';
import 'screens/setup_screen.dart';
import 'screens/printer_discovery_screen.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  _initForegroundTask();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppProvider()..init(),
      child: const WendoPrinterApp(),
    ),
  );
}

void _initForegroundTask() {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'wendo_printer',
      channelName: 'Wendo Printer Service',
      channelDescription: 'Listening for print jobs',
      channelImportance: NotificationChannelImportance.LOW,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(3000),
      autoRunOnBoot: true,
      autoRunOnMyPackageReplaced: true,
      allowWifiLock: true,
    ),
  );
}

class WendoPrinterApp extends StatelessWidget {
  const WendoPrinterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wendo Printer',
      theme: AppTheme.theme,
      debugShowCheckedModeBanner: false,
      home: const _AppRouter(),
      routes: {
        '/setup': (ctx) => SetupScreen(
              isEditing: ModalRoute.of(ctx)?.settings.arguments == true,
            ),
        '/printer-discovery': (ctx) => const PrinterDiscoveryScreen(),
        '/home': (ctx) => const HomeScreen(),
      },
    );
  }
}

class _AppRouter extends StatelessWidget {
  const _AppRouter();

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        if (!provider.isConfigured) {
          return const SetupScreen();
        }
        if (!provider.isPrinterSaved) {
          return const PrinterDiscoveryScreen();
        }
        return const HomeScreen();
      },
    );
  }
}
