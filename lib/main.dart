import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'state/app_state.dart';
import 'ui/connect_page.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AstrBotConsoleApp());
}

class AstrBotConsoleApp extends StatelessWidget {
  const AstrBotConsoleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..init(),
      child: Consumer<AppState>(
        builder: (context, app, _) {
          return MaterialApp(
            title: 'AstrBot 控制台',
            debugShowCheckedModeBanner: false,
            themeMode: app.themeMode,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            home: const _Root(),
          );
        },
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.isConnected) return const HomePage();
    return const ConnectPage();
  }
}
