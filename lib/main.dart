import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'core/theme.dart';
import 'l10n/app_strings.dart';
import 'screens/main_shell.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await StorageService.create();
  runApp(StappaApp(state: AppState(storage)));
}

class StappaApp extends StatelessWidget {
  final AppState state;
  const StappaApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      // Si ricostruisce quando cambiano tema o lingua.
      child: Builder(builder: (context) {
        final settings = AppScope.of(context).settings;
        return LanguageScope(
          language: settings.language,
          child: MaterialApp(
          title: 'Stappa!',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildAppTheme(Brightness.dark),
          themeMode: switch (settings.themeMode) {
            AppThemeMode.system => ThemeMode.system,
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.dark => ThemeMode.dark,
          },
          locale: settings.language.locale,
          supportedLocales: [for (final l in AppLanguage.values) l.locale],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const MainShell(),
        ));
      }),
    );
  }
}
