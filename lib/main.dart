import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/app_state.dart';
import 'ui/library_screen.dart';
import 'ui/projects_screen.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SkyBaseApp());
}

class SkyBaseApp extends StatefulWidget {
  const SkyBaseApp({super.key});
  @override
  State<SkyBaseApp> createState() => _SkyBaseAppState();
}

class _SkyBaseAppState extends State<SkyBaseApp> {
  late final Future<AppState> _load = AppState.load();
  final ThemeData _lightTheme = buildTheme(Brightness.light);
  final ThemeData _darkTheme = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppState>(
      future: _load,
      builder: (context, snap) {
        if (snap.hasError) {
          return MaterialApp(
            theme: _darkTheme,
            home: Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Failed to load data:\n${snap.error}'),
                ),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return MaterialApp(
            title: 'SkyBase',
            debugShowCheckedModeBanner: false,
            theme: _darkTheme,
            home: const _Splash(),
          );
        }
        // Provider sits ABOVE MaterialApp so every pushed route can read AppState.
        return ChangeNotifierProvider<AppState>.value(
          value: snap.data!,
          // Only rebuild the app shell when the theme setting changes, not on every tick-off.
          child: Selector<AppState, ThemeMode>(
            selector: (_, s) => s.themeMode,
            builder: (context, mode, _) => MaterialApp(
              title: 'SkyBase',
              debugShowCheckedModeBanner: false,
              theme: _lightTheme,
              darkTheme: _darkTheme,
              themeMode: mode,
              home: const _Home(),
            ),
          ),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'SkyBase',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              color: context.pal.accent,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 18),
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ],
      ),
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home();
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [LibraryScreen(), ProjectsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            label: 'Projects',
          ),
        ],
      ),
    );
  }
}
