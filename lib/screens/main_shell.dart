import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/theme.dart';
import '../l10n/app_strings.dart';
import '../services/storage_service.dart';
import '../widgets/keyboard.dart';
import 'cellar_screen.dart';
import 'favorites_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _titles = ['Stappa!', 'La Mia Dispensa', 'Preferiti', 'Storico'];

  ValueNotifier<MenuRequest?>? _menuRequest;

  /// Chi chiede di abbinare un menù viene portato al tab "Abbina".
  void _toHome() => setState(() => _index = 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final requests = AppScope.of(context).menuRequest;
    if (requests == _menuRequest) return;
    _menuRequest?.removeListener(_toHome);
    _menuRequest = requests..addListener(_toHome);
  }

  @override
  void dispose() {
    _menuRequest?.removeListener(_toHome);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _index == 0
            ? const _Brand()
            : Text(context.tr(_titles[_index])),
        actions: [
          if (_index == 0) const _ThemeToggle(),
          IconButton(
            tooltip: context.tr('Impostazioni'),
            icon: Icon(Icons.settings_outlined, color: context.colors.textSecondary),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: KeyboardDismisser(
        child: IndexedStack(
          index: _index,
          children: const [
            HomeScreen(),
            CellarScreen(),
            FavoritesScreen(),
            HistoryScreen()
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          AppScope.of(context).tts.stop();
          setState(() => _index = i);
        },
        destinations: [
          NavigationDestination(
              icon: Icon(Icons.wine_bar_outlined),
              selectedIcon: Icon(Icons.wine_bar, color: context.colors.wine),
              label: context.tr('Abbina')),
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2, color: context.colors.wine),
              label: context.tr('Dispensa')),
          NavigationDestination(
              icon: Icon(Icons.favorite_border),
              selectedIcon: Icon(Icons.favorite, color: context.colors.wine),
              label: context.tr('Preferiti')),
          NavigationDestination(
              icon: Icon(Icons.history),
              selectedIcon: Icon(Icons.history, color: context.colors.wine),
              label: context.tr('Storico')),
        ],
      ),
    );
  }
}

/// Emblema (il tappo dell'icona) e nome dell'app.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(
          key: const ValueKey('brand-logo'),
          borderRadius: BorderRadius.circular(9),
          child: SizedBox.square(
            dimension: 28,
            // Ingrandito: nell'icona il tappo ha molto margine.
            child: Transform.scale(
              scale: 1.45,
              child: Image.asset('assets/icon/app_icon.png', cacheWidth: 128),
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Text('Stappa!'),
      ]);
}

/// ☀️ / 🌙: passa al tema opposto a quello che si sta vedendo.
class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      key: const ValueKey('theme-toggle'),
      tooltip: context.tr(dark ? 'Tema chiaro' : 'Tema scuro'),
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          color: context.colors.textSecondary),
      onPressed: () {
        final state = AppScope.of(context);
        state.updateSettings(state.settings.copyWith(
            themeMode: dark ? AppThemeMode.light : AppThemeMode.dark));
      },
    );
  }
}
