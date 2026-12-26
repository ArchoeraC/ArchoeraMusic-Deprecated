import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'blocs/blocs.dart';
import 'core/ipc_service.dart';
import 'pages/pages.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SharedPreferences
  final prefs = await SharedPreferences.getInstance();

  // Start backend IPC service
  try {
    await IpcService.instance.start();
    debugPrint('[Main] Backend API started successfully');
  } catch (e, stackTrace) {
    debugPrint('[Main] Warning: Backend start failed: $e');
    debugPrint('[Main] Stack trace: $stackTrace');
    // Continue without backend - search will fail but UI still works
  }

  runApp(ArchoeraMusicApp(prefs: prefs));
}

class ArchoeraMusicApp extends StatelessWidget {
  final SharedPreferences prefs;
  const ArchoeraMusicApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => PlayerCubit()),
        BlocProvider(create: (_) => SearchCubit()),
        BlocProvider(create: (_) => SettingsCubit(prefs)),
      ],
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, settings) {
          return MaterialApp(
            title: 'Archoera Music',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _getThemeMode(settings.themeMode),
            home: const MainLayout(),
          );
        },
      ),
    );
  }

  ThemeMode _getThemeMode(String theme) {
    switch (theme) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
