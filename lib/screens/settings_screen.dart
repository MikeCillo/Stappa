import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../l10n/app_strings.dart';
import '../widgets/keyboard.dart';
import '../services/storage_service.dart';
import '../widgets/filter_chips.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _key;
  late final TextEditingController _territory;
  late final TextEditingController _custom;
  late String _modelId;
  bool _obscure = true;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final s = AppScope.of(context).settings;
    _key = TextEditingController(text: s.apiKey)..addListener(() => setState(() {}));
    _territory = TextEditingController(text: s.territory);
    _custom = TextEditingController(text: s.customModelId);
    _modelId = s.modelId;
  }

  @override
  void dispose() {
    _key.dispose();
    _territory.dispose();
    _custom.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = AppScope.of(context);
    await state.updateSettings(state.settings.copyWith(
      apiKey: _key.text.trim(),
      territory: _territory.text.trim(),
      modelId: _modelId,
      customModelId: _custom.text.trim(),
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Impostazioni salvate'))));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final configured =
        _key.text.trim().isNotEmpty || AppConstants.geminiApiKeyFromEnv.isNotEmpty;
    final state = AppScope.of(context);
    final settings = state.settings;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Impostazioni'))),
      body: KeyboardDismisser(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            // Aspetto e lingua hanno effetto subito, senza "Salva".
            Text(context.tr('Aspetto'), style: serif(size: 17)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in AppThemeMode.values)
                ChoicePill(
                    key: ValueKey('theme-${m.name}'),
                    label: context.tr(m.label),
                    selected: settings.themeMode == m,
                    onTap: () => state
                        .updateSettings(settings.copyWith(themeMode: m))),
            ]),
            const SizedBox(height: 24),
            Text(context.tr('Lingua dell\'app'), style: serif(size: 17)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in AppLanguage.values)
                ChoicePill(
                    key: ValueKey('language-${l.name}'),
                    label: l.label,
                    selected: settings.language == l,
                    onTap: () =>
                        state.updateSettings(settings.copyWith(language: l))),
            ]),
            const SizedBox(height: 24),
            Text('Gemini API Key', style: serif(size: 17)),
            const SizedBox(height: 10),
            TextField(
              onTapOutside: dismissOnTapOutside,
              controller: _key,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: context.tr('Incolla la tua chiave'),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TypeBadge(
                label: context.tr(configured ? 'Configurata' : 'Mancante'),
                color: configured ? context.colors.green : context.colors.wine,
                icon: configured ? Icons.check_circle_outline : Icons.error_outline,
              ),
            ),
            const SizedBox(height: 24),
            Text(context.tr('Territorio predefinito'), style: serif(size: 17)),
            const SizedBox(height: 10),
            TextField(
              onTapOutside: dismissOnTapOutside,
              controller: _territory,
              decoration: InputDecoration(
                hintText:
                    '${context.tr('es.')} ${AppConstants.defaultTerritory}',
                helperText: context.tr(
                    'Precaricato quando attivi «Filtra per territorio»'),
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 24),
            Text(context.tr('Modello AI'), style: serif(size: 17)),
            const SizedBox(height: 10),
            RadioGroup<String>(
              groupValue: _modelId,
              onChanged: (v) => setState(() => _modelId = v ?? _modelId),
              child: Column(children: [
                for (final m in AppConstants.modelPresets)
                  RadioListTile<String>(
                    value: m.id,
                    contentPadding: EdgeInsets.zero,
                    activeColor: context.colors.wine,
                    title: Text(m.label, style: sans(weight: FontWeight.w600)),
                    subtitle: Text(context.tr(m.description),
                        style: sans(size: 12.5, color: context.colors.textSecondary)),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            TextField(
              onTapOutside: dismissOnTapOutside,
              controller: _custom,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: context.tr('Model ID personalizzato (opzionale)'),
                hintText: '${context.tr('es.')} gemini-3.6-flash',
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: _save, child: Text(context.tr('Salva'))),
            const SizedBox(height: 28),
            Center(
                child: Text(context.tr('Bevi responsabilmente'),
                    style: sans(size: 12, color: context.colors.textSecondary))),
          ],
        ),
      ),
    );
  }
}
