import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/core/constants.dart';
import 'package:stappa/core/territories.dart';
import 'package:stappa/core/theme.dart';
import 'package:stappa/l10n/app_strings.dart';
import 'package:stappa/l10n/translations.dart';
import 'package:stappa/main.dart';
import 'package:stappa/models/bottle.dart';
import 'package:stappa/models/favorite_bottle.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/screens/result_screen.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';
import 'package:stappa/services/storage_service.dart';
import 'package:stappa/widgets/filter_chips.dart';
import 'package:stappa/widgets/zone_picker_sheet.dart';

/// Chiamate al motore vocale, per controllare la lingua impostata.
final _tts = <MethodCall>[];

Future<AppState> _state([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  return AppState(await StorageService.create());
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<AppState> _app(WidgetTester tester,
    {Map<String, Object> prefs = const {}, Size size = const Size(375, 740)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = await _state(prefs);
  await tester.pumpWidget(StappaApp(state: state));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _scrollHome(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 150,
      scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(NavigationBar))).brightness;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() {
    _tts.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'),
            (call) async {
      _tts.add(call);
      if (call.method == 'speak') {
        // Senza il completamento la lettura resta "in corso": va bene così.
      }
      return 1;
    });
  });

  group('Tema', () {
    testWidgets('toggle in Home, selettore in Impostazioni e persistenza',
        (tester) async {
      final state = await _app(tester);
      expect(state.settings.themeMode, AppThemeMode.system);
      expect(_brightness(tester), Brightness.light);

      await _tap(tester, find.byKey(const ValueKey('theme-toggle')));
      expect(state.settings.themeMode, AppThemeMode.dark);
      expect(_brightness(tester), Brightness.dark);
      expect(state.storage.loadSettings().themeMode, AppThemeMode.dark);

      await _tap(tester, find.byTooltip('Impostazioni'));
      await _tap(tester, find.byKey(const ValueKey('theme-light')));
      expect(state.settings.themeMode, AppThemeMode.light);
      await _tap(tester, find.byKey(const ValueKey('theme-system')));
      expect(state.storage.loadSettings().themeMode, AppThemeMode.system);
      // "Salva" non azzera le scelte di aspetto e lingua.
      await _tap(tester, find.byKey(const ValueKey('theme-dark')));
      await _tap(tester, find.byKey(const ValueKey('language-fr')));
      await tester.scrollUntilVisible(find.byType(FilledButton), 150,
          scrollable: find
              .descendant(
                  of: find.byType(ListView), matching: find.byType(Scrollable))
              .first);
      await _tap(tester, find.byType(FilledButton));
      expect(state.storage.loadSettings().themeMode, AppThemeMode.dark);
      expect(state.storage.loadSettings().language, AppLanguage.fr);
    });

    testWidgets('Sistema segue il telefono', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await _app(tester);
      expect(_brightness(tester), Brightness.dark);
    });

    testWidgets('tutte le schede in scuro, senza eccezioni', (tester) async {
      final state = await _app(tester, prefs: {
        'settings_v1': jsonEncode({'themeMode': 'dark'}),
      });
      await state.upsertBottle(const Bottle(
          id: '1', name: 'Fiano', category: BottleCategory.wine, abv: 13));
      await state.addFavorite(FavoriteBottle.fromBottle(state.cellar.first));
      expect(_brightness(tester), Brightness.dark);
      expect(
          Theme.of(tester.element(find.byType(NavigationBar)))
              .scaffoldBackgroundColor,
          AppColors.dark.background);
      await _scrollHome(tester, find.text('Consigliami cosa stappare'));
      for (final tab in ['Dispensa', 'Preferiti', 'Storico']) {
        await _tap(tester, find.text(tab));
      }
      await _tap(tester, find.text('Preferiti'));
      await _tap(tester, find.text('Fiano'));
      expect(tester.takeException(), isNull);
    });

    test('impostazioni salvate da versioni precedenti', () async {
      final state = await _state({
        'settings_v1': jsonEncode({'territory': 'Sannio'}),
      });
      expect(state.settings.themeMode, AppThemeMode.system);
      expect(state.settings.language, AppLanguage.it);
      expect(state.settings.territory, 'Sannio');
    });
  });

  group('Lingua', () {
    testWidgets('it → en → es → fr aggiorna le etichette, non i dati',
        (tester) async {
      final state = await _app(tester);
      for (final (lang, title, tag, nav) in [
        (AppLanguage.it, 'Dimmi cosa mangi o che serata è', 'Mare', 'Storico'),
        (
          AppLanguage.en,
          "Tell me what you're eating or the occasion",
          'Seafood',
          'History'
        ),
        (AppLanguage.es, 'Dime qué comes o qué plan tienes', 'Mar', 'Historial'),
        (
          AppLanguage.fr,
          "Dites-moi ce que vous mangez ou l'occasion",
          'Mer',
          'Historique'
        ),
      ]) {
        await state.updateSettings(state.settings.copyWith(language: lang));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget, reason: lang.name);
        expect(find.widgetWithText(FilterChip, tag), findsOneWidget);
        expect(find.text(nav), findsOneWidget);
        expect(state.storage.loadSettings().language, lang);
        expect(tester.takeException(), isNull);
      }
      // Il chip tradotto seleziona il valore italiano.
      await _tap(tester, find.widgetWithText(FilterChip, 'Mer'));
      await _scrollHome(
          tester, find.text('Que dois-je déboucher ?'));
      await _tap(tester, find.text('Que dois-je déboucher ?'));
      final result = tester.widget<ResultScreen>(find.byType(ResultScreen));
      expect(result.request.tags, ['Mare']);
      expect(result.request.occasion, 'Cena');
    });

    test('il prompt Gemini chiede la lingua scelta', () async {
      const r = PairingRequest(occasion: 'Cena', menu: 'fritto');
      final system = GeminiSommelierProvider.buildSystemPrompt(r);
      expect(GeminiSommelierProvider.localize(system, AppLanguage.it), system);
      expect(GeminiSommelierProvider.buildUserPrompt(r, const []),
          isNot(contains('Rispondi interamente')));
      for (final l in [AppLanguage.en, AppLanguage.es, AppLanguage.fr]) {
        Map<String, dynamic>? body;
        final ai = GeminiSommelierProvider(
          apiKey: 'k',
          modelId: 'm',
          language: l,
          client: MockClient((req) async {
            body = jsonDecode(req.body);
            return http.Response('{}', 429);
          }),
        );
        await expectLater(
            ai.suggestPairings(r),
            throwsA(predicate((e) =>
                '$e' ==
                AppStrings(l)(
                    'Troppe richieste (limite raggiunto). Attendi un momento e riprova.'))));
        final sys = body!['system_instruction']['parts'][0]['text'] as String;
        final user = body!['contents'][0]['parts'][0]['text'] as String;
        expect(sys, contains('rispondi interamente in ${l.promptName}'));
        expect(sys, isNot(contains('Parli in italiano')));
        expect(user, contains('Rispondi interamente in ${l.promptName}.'));
      }
    });

    test('lettura vocale nella lingua scelta', () async {
      final state = await _state();
      for (final l in [AppLanguage.en, AppLanguage.es, AppLanguage.fr]) {
        await state.updateSettings(state.settings.copyWith(language: l));
        _tts.clear();
        state.tts.toggle('x-${l.name}', 'ciao');
        await pumpEventQueue();
        expect(
            _tts.where((c) => c.method == 'setLanguage').single.arguments,
            l.ttsCode);
        await state.tts.stop();
      }
      expect(AppLanguage.values.map((l) => l.ttsCode),
          ['it-IT', 'en-US', 'es-ES', 'fr-FR']);
    });

    test('ogni stringa a schermo ha le tre traduzioni', () {
      // Letterali passati direttamente a tr(...).
      final call = RegExp(r"\btr\(\s*'((?:[^'\\\n]|\\.)*)'");
      final missing = <String>{};
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        for (final m in call.allMatches(f.readAsStringSync())) {
          final key = m[1]!.replaceAll(r"\'", "'").replaceAll(r'\n', '\n');
          if (!translations.containsKey(key)) missing.add(key);
        }
      }
      // Valori mostrati tramite variabile.
      final values = [
        ...AppConstants.occasions,
        ...AppConstants.quickTags,
        ...AppConstants.loadingPhrases,
        ...AppConstants.modelPresets.map((m) => m.description),
        AppConstants.menuHint,
        AppConstants.afterDinnerHint,
        for (final List<FilterOption> l in [
          WineStyle.values,
          WineColor.values,
          BeerStyle.values,
          Dessert.values,
          AfterDinnerType.values,
          AfterDinnerStyle.values,
          BubbleColor.values,
          BubbleStyle.values,
        ])
          ...l.map((e) => e.label),
        ...DrinkChoice.values.map((e) => e.label),
        ...PriceRange.values.map((e) => e.label),
        for (final c in BottleCategory.values) ...[
          c.label,
          c.filterLabel,
          c.shortLabel,
        ],
        ...AppThemeMode.values.map((e) => e.label),
        ...wineCountries,
        ...beerCountries,
        ...spiritCountries,
      ];
      missing.addAll(values.where((v) => !translations.containsKey(v)));
      expect(missing, isEmpty);
      expect(translations.values.every((v) => v.length == 3), isTrue);
    });
  });

  group('Occasione a lista', () {
    testWidgets('cinque voci visibili insieme; Fine Pasto e Cena',
        (tester) async {
      await _app(tester);
      final selector = find.byKey(const ValueKey('occasion-selector'));
      await _tap(tester, selector);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('occasions')),
              matching: find.byType(ListTile)),
          findsNWidgets(5));
      for (final o in AppConstants.occasions) {
        expect(find.byKey(ValueKey('occasion-$o')).hitTestable(),
            findsOneWidget,
            reason: o);
      }
      expect(find.byTooltip('Chiudi'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('occasion-Fine Pasto')));
      expect(find.byKey(const ValueKey('quick-tags')), findsNothing);
      expect(find.descendant(of: selector, matching: find.text('Fine Pasto')),
          findsOneWidget);
      await _tap(tester, selector);
      await _tap(tester, find.byKey(const ValueKey('occasion-Cena')));
      expect(find.byKey(const ValueKey('quick-tags')), findsOneWidget);
    });
  });

  group('Territori esteri', () {
    test('presenti una volta sola', () {
      final all = [...wineCountries, ...beerCountries, ...spiritCountries];
      expect(all.toSet().length, all.length);
      expect(
          all,
          containsAll(
              'Irlanda,Scozia,Turchia,Inghilterra,Regno Unito,Galles,Belgio,Germania,Austria,Olanda (Paesi Bassi),Danimarca,Repubblica Ceca,Francia,Borgogna,Bordeaux,Champagne,Loira,Alsazia,Spagna,Portogallo,Grecia,Svizzera,Ungheria,Slovenia,Croazia,Georgia,Libano,Israele,Polonia,Norvegia,Svezia,Finlandia,Stati Uniti,California,Oregon,Canada,Messico,Cile,Argentina,Uruguay,Brasile,Cuba,Giamaica,Repubblica Dominicana,Barbados,Martinica,Giappone,Australia,Nuova Zelanda,Sudafrica,India'
                  .split(',')));
    });

    testWidgets('ricerca immediata, anche col nome tradotto', (tester) async {
      var chosen = <String>[];
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () =>
                    showZonePicker(context, const [], (z) => chosen = z),
                child: const Text('apri'))),
      ));
      await _tap(tester, find.text('apri'));
      for (final zone in [
        'Irlanda',
        'Scozia',
        'Turchia',
        'Portogallo',
        'California',
        'Stati Uniti',
        'Olanda (Paesi Bassi)',
        'Danimarca',
      ]) {
        await tester.enterText(
            find.byType(TextField), zone.split(' (').first.toLowerCase());
        await tester.pumpAndSettle();
        expect(find.widgetWithText(CheckboxListTile, zone), findsOneWidget);
      }
      await _tap(tester, find.byType(CheckboxListTile));
      expect(chosen, ['Danimarca']);
    });
  });

  group('Numero di bottiglie', () {
    testWidgets('preset, stepper e limiti 1..10', (tester) async {
      await _app(tester);
      final plus = find.byKey(const ValueKey('bottles-plus'));
      final minus = find.byKey(const ValueKey('bottles-minus'));
      String value() => tester
          .widget<Text>(find.byKey(const ValueKey('bottles-value')))
          .data!;
      await _scrollHome(tester, plus);
      expect(value(), '–');
      for (final (label, n) in [('1 (tutto pasto)', '1'), ('3', '3'), ('2', '2')]) {
        await _tap(tester, find.widgetWithText(ChoicePill, label));
        expect(value(), n);
      }
      for (var i = 0; i < 3; i++) {
        await _tap(tester, plus);
      }
      expect(value(), '5');
      await _tap(tester, find.widgetWithText(FilterChip, '🏠 Usa la mia dispensa'));
      await _scrollHome(tester, find.byKey(const ValueKey('after-dinner')));
      await _scrollHome(tester, find.text('Consigliami cosa stappare'));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(plus, -150,
          scrollable: find.byType(Scrollable).first);
      for (var i = 0; i < 12; i++) {
        await _tap(tester, plus);
      }
      expect(value(), '10');
      expect(tester.widget<IconButton>(plus).onPressed, isNull);
      for (var i = 0; i < 12; i++) {
        await _tap(tester, minus);
      }
      expect(value(), '1');
      expect(tester.widget<IconButton>(minus).onPressed, isNull);
    });

    test('prompt e storico', () {
      PairingRequest r(int n) =>
          PairingRequest(occasion: 'Cena', menu: 'm', bottleCount: n);
      String prompt(int n) =>
          GeminiSommelierProvider.buildUserPrompt(r(n), const []);
      expect(prompt(5), contains('Numero di bottiglie: 5'));
      expect(prompt(5), contains('ESATTAMENTE 5'));
      expect(prompt(5), contains('2 proposte'));
      for (final n in [1, 2, 3]) {
        expect(prompt(n), isNot(contains('ESATTAMENTE')));
      }
      expect(PairingRequest.fromJson(r(10).toJson()).bottleCount, 10);
      expect(PairingRequest.fromJson(r(99).toJson()).bottleCount, 10);
      expect(PairingRequest.fromJson(r(0).toJson()).bottleCount, isNull);
    });
  });
}
