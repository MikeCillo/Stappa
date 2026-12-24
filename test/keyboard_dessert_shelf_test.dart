import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/main.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/shelf.dart';
import 'package:stappa/screens/result_screen.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';
import 'package:stappa/services/storage_service.dart';
import 'package:stappa/widgets/zone_picker_sheet.dart';

String _prompt(PairingRequest r) =>
    GeminiSommelierProvider.buildUserPrompt(r, const []);

PairingRequest _roundTrip(PairingRequest r) => PairingRequest.fromJson(
      jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>,
    ).copyWith(avoid: const []);

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  return AppState(await StorageService.create());
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(375, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _app(WidgetTester tester) async {
  _phone(tester);
  await tester.pumpWidget(StappaApp(state: await _state()));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// La Home è una lista pigra: scorre finché il widget non esiste.
Future<void> _scrollTo(WidgetTester tester, Finder f,
    [double delta = 150]) async {
  await tester.scrollUntilVisible(f, delta,
      scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

final _main = find.byKey(const ValueKey('main-field'));
final _done = find.widgetWithText(TextButton, 'Fatto');
Finder _chip(String label) => find.widgetWithText(FilterChip, label);
bool _selected(WidgetTester tester, String label) =>
    tester.widget<FilterChip>(_chip(label)).selected;

bool _typing(WidgetTester tester, Finder field) => tester
    .state<EditableTextState>(
        find.descendant(of: field, matching: find.byType(EditableText)))
    .widget
    .focusNode
    .hasFocus;

/// Apre la lista delle occasioni e ne sceglie una.
Future<void> _occasion(WidgetTester tester, String value) async {
  await _scrollTo(tester, find.byKey(const ValueKey('occasion-selector')),
      -200);
  await _tap(tester, find.byKey(const ValueKey('occasion-selector')));
  await _tap(tester, find.byKey(ValueKey('occasion-$value')));
}

/// Seleziona "Fine Pasto" tra le occasioni in cima.
Future<void> _dessertOccasion(WidgetTester tester) =>
    _occasion(tester, 'Fine Pasto');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'), (_) async => 1);
  });

  group('Tastiera', () {
    testWidgets('"Fatto" compare col focus e chiude la tastiera',
        (tester) async {
      await _app(tester);
      expect(_done, findsNothing);
      await _tap(tester, _main);
      expect(_typing(tester, _main), isTrue);
      await _tap(tester, _done);
      expect(_typing(tester, _main), isFalse);
      expect(_done, findsNothing);
    });

    testWidgets('tocco fuori e trascinamento chiudono la tastiera',
        (tester) async {
      await _app(tester);
      await _tap(tester, _main);
      // Il margine vuoto accanto al campo.
      await tester.tapAt(Offset(6, tester.getCenter(_main).dy));
      await tester.pumpAndSettle();
      expect(_typing(tester, _main), isFalse);
      final home = tester.widget<ListView>(find.byType(ListView).first);
      expect(home.keyboardDismissBehavior,
          ScrollViewKeyboardDismissBehavior.onDrag);
    });

    testWidgets('anche il campo del fine pasto ha "Fatto"', (tester) async {
      await _app(tester);
      final toggle = find.byKey(const ValueKey('after-dinner'));
      await _scrollTo(tester, toggle);
      await _tap(tester, toggle);
      final note =
          find.widgetWithText(TextField, 'es. tiramisù, torta di mele');
      await _scrollTo(tester, note);
      await _tap(tester, note);
      expect(_typing(tester, note), isTrue);
      await _tap(tester, _done);
      expect(_typing(tester, note), isFalse);
    });
  });

  group('Territori esteri', () {
    testWidgets('schede e ricerca unica su paesi vino e birra',
        (tester) async {
      _phone(tester);
      var zones = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showZonePicker(context, const [], (z) => zones = z),
              child: const Text('apri'),
            ),
          ),
        ),
      ));
      await _tap(tester, find.text('apri'));
      expect(find.text('Francia'), findsNothing);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Estero'));
      expect(find.text('Estero & Mondo · Vino'), findsOneWidget);
      expect(find.text('Francia'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Regioni Italia'));

      const wanted = [
        'Cile', 'California', 'Stati Uniti', 'Portogallo', 'Germania',
        'Austria', 'Danimarca', 'Olanda (Paesi Bassi)', 'Campania',
      ];
      final search = find.byType(TextField);
      for (final zone in wanted) {
        await tester.enterText(
            search, zone == 'Olanda (Paesi Bassi)' ? 'Olanda' : zone);
        await tester.pumpAndSettle();
        final tile = find.widgetWithText(CheckboxListTile, zone);
        // Campania: la regione, seguita dalle sue province.
        expect(tile, zone == 'Campania' ? findsWidgets : findsOneWidget);
        expect(find.text('Aggiungi «$zone»'), findsNothing);
        await _tap(tester, tile.first);
      }
      expect(zones, wanted);
      expect(tester.takeException(), isNull);
    });
  });

  group('Fine Pasto diretto', () {
    testWidgets('mostaccioli senza alcun pasto', (tester) async {
      await _app(tester);
      // Testo del pasto: non deve seguire nella richiesta di solo dolce.
      await tester.enterText(_main, 'spaghetti');
      await _dessertOccasion(tester);
      expect(find.byKey(const ValueKey('quick-tags')), findsNothing);
      expect(find.byKey(const ValueKey('after-dinner')), findsNothing);
      expect(tester.widget<TextField>(_main).decoration!.hintText,
          startsWith('Es. Mostaccioli, panettone'));
      expect(_chip('Solo digestivo'), findsOneWidget);
      expect(_chip('Mostaccioli / Pasticceria secca'), findsOneWidget);
      await tester.enterText(_main, 'mostaccioli');
      await tester.pumpAndSettle();

      final submit = find.text('Consigliami cosa stappare');
      await _scrollTo(tester, submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final r = tester.widget<ResultScreen>(find.byType(ResultScreen)).request;
      expect(r.occasion, 'Fine Pasto');
      expect(r.menu, isEmpty);
      expect(r.afterDinnerOnly, isTrue);
      expect(r.dessertText, 'mostaccioli');
      final p = _prompt(r);
      expect(p, contains('solo Fine Pasto / Dopocena, incentrata su: mostaccioli'));
      expect(p, isNot(contains('spaghetti')));
      expect(p, isNot(contains('Bevanda:')));
    });

    test('campo vuoto: solo digestivo', () {
      const r = PairingRequest(
          occasion: 'Fine Pasto', menu: '', afterDinner: true);
      expect(_prompt(r),
          contains('A fine pasto si mangia: niente, solo un digestivo'));
    });

    testWidgets('le occasioni del pasto restano come prima', (tester) async {
      await _app(tester);
      await _dessertOccasion(tester);
      await _occasion(tester, 'Cena');
      expect(find.byKey(const ValueKey('quick-tags')), findsOneWidget);
      await _scrollTo(tester, find.byKey(const ValueKey('after-dinner')));
    });
  });

  group('Chip Fine Pasto', () {
    const spritz = 'Spritz / Aperitivo';
    const bubbles = 'Bollicine / Spumante / Champagne';

    for (final order in [
      [spritz, bubbles],
      [bubbles, spritz],
    ]) {
      testWidgets('${order.first} poi ${order.last}: entrambi deselezionabili',
          (tester) async {
        await _app(tester);
        final toggle = find.byKey(const ValueKey('after-dinner'));
        await _scrollTo(tester, toggle);
        await _tap(tester, toggle);
        Future<void> chip(String label) async {
          await _scrollTo(tester, _chip(label));
          await _tap(tester, _chip(label));
        }

        await chip(order.first);
        await chip(order.last);
        expect(_selected(tester, spritz), isTrue);
        expect(_selected(tester, bubbles), isTrue);
        final panel = find.byKey(const ValueKey('bubbles-panel'));
        expect(panel, findsOneWidget);
        expect(find.text('Colore bollicine'), findsOneWidget);
        // Il pannello sta sotto tutti i chip della tipologia.
        for (final label in [spritz, bubbles]) {
          expect(tester.getBottomLeft(_chip(label)).dy,
              lessThanOrEqualTo(tester.getTopLeft(panel).dy));
        }
        await chip(order.first);
        expect(_selected(tester, order.first), isFalse);
        expect(_selected(tester, order.last), isTrue);
        await chip(order.last);
        expect(_selected(tester, order.last), isFalse);
        expect(panel, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('la selezione non cambia il peso del testo', (tester) async {
      // Un peso diverso allarga il chip e fa andare a capo il Wrap altrove.
      await _app(tester);
      await _dessertOccasion(tester);
      FontWeight? weight(String label) => tester
          .widget<Text>(
              find.descendant(of: _chip(label), matching: find.byType(Text)))
          .style!
          .fontWeight;
      await _scrollTo(tester, _chip(spritz));
      final before = weight(spritz);
      final size = tester.getSize(_chip(spritz));
      await _tap(tester, _chip(spritz));
      expect(weight(spritz), before);
      expect(tester.getSize(_chip(spritz)), size);
    });
  });

  group('ShelfItem', () {
    test('riga per il sommelier con i soli dati compilati', () {
      expect(
        const ShelfItem(
                name: 'Vermentino Argiolas',
                priceEur: 9.5,
                colorOrType: 'Bianco',
                abv: 12.5)
            .toPromptLine(),
        'Vermentino Argiolas · Prezzo: 9,50€ · Colore/Tipo: Bianco · '
        'Gradazione: 12,5% vol',
      );
      expect(const ShelfItem(name: 'Fiano').toPromptLine(), 'Fiano');
    });

    test('creazione, modifica e rimozione nella bozza', () {
      final d = ShelfDraft()
        ..pendingName = 'Fiano'
        ..pendingPrice = '9,50'
        ..pendingAbv = '12.5'
        ..pendingType = 'Bianco';
      d.commitPending();
      expect(d.items.single.priceEur, 9.5);
      expect(d.items.single.abv, 12.5);
      expect(d.items.single.badges, ['9,50 €', 'Bianco', '12,5°']);
      expect(d.pendingName, isEmpty);
      d
        ..pendingName = 'Greco'
        ..commitPending()
        ..edit(0)
        ..pendingPrice = '11';
      d.commitPending();
      expect(d.items.map((e) => e.name), ['Fiano', 'Greco']);
      expect(d.items.first.priceEur, 11);
      // Una modifica lasciata senza nome non cancella la voce.
      d
        ..edit(1)
        ..pendingName = ''
        ..commitPending();
      expect(d.items.last.name, 'Greco');
      d
        ..edit(1)
        ..removeAt(0);
      expect(d.editing, 0);
      d.removeAt(0);
      expect(d.isEmpty, isTrue);
      expect(d.editing, isNull);
    });

    test('pasto e fine pasto nel prompt e nello Storico', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'spaghetti',
        maxPriceEur: 10,
        shelfItems: [ShelfItem(name: 'Fiano', priceEur: 9)],
        afterDinner: true,
        afterShelfItems: [ShelfItem(name: 'Passito', abv: 14)],
      );
      for (final request in [r, _roundTrip(r)]) {
        expect(request.shelfMode, isTrue);
        expect(request.afterShelfMode, isTrue);
        final p = _prompt(request);
        expect(p, contains('["Fiano · Prezzo: 9€"]'));
        expect(p, contains('["Passito · Gradazione: 14% vol"]'));
        expect(p, contains('rispettare rigorosamente budget'));
      }
    });

    test('vecchie voci a testo libero', () {
      final old = PairingRequest.fromJson({
        'menu': 'm',
        'shelfText': 'Vermentino 9,50€, Pecorino',
        'afterDinner': true,
        'afterDinnerShelfText': 'Passito 6€; Amaro',
      });
      expect(old.candidates, ['Vermentino 9,50€', 'Pecorino']);
      expect(old.afterDinnerShelfText, ['Passito 6€', 'Amaro']);
      expect(old.shelfMode, isTrue);
      expect(old.shelfItems, isEmpty);
      final lists = PairingRequest.fromJson({
        'candidates': ['A'],
        'afterDinner': true,
        'afterDinnerShelfText': ['B'],
      });
      expect(lists.mealCandidates, ['A']);
      expect(lists.afterCandidates, ['B']);
    });

    for (final after in [false, true]) {
      testWidgets(
          'modulo ${after ? 'Fine Pasto' : 'Pasto'}: aggiungi, avvisi, '
          'modifica, elimina', (tester) async {
        await _app(tester);
        if (after) await _dessertOccasion(tester);
        // Limite di spesa impostato in Home.
        final budget = find.byKey(
            ValueKey(after ? 'after-budget' : 'meal-budget'));
        await _scrollTo(tester, budget);
        await _tap(tester,
            find.descendant(of: budget, matching: find.text('Max 10€')));
        final open = find.text(after
            ? 'Scegli tra queste per il Fine Pasto (Carta / Scaffale)'
            : 'Scegli tra queste (Carta ristorante / Scaffale)');
        await _scrollTo(tester, open, after ? 150 : -150);
        await _tap(tester, open);

        final name = find.byKey(const ValueKey('shelf-name'));
        final add = find.widgetWithText(OutlinedButton, '+ Aggiungi alla lista');
        expect(tester.widget<OutlinedButton>(add).onPressed, isNull);
        final type = after ? 'Passito' : 'Rosso';
        expect(find.widgetWithText(ChoiceChip, after ? 'Scura' : 'Amaro'),
            findsNothing);
        await _tap(tester, name);
        await tester.enterText(name, 'Etichetta');
        await tester.enterText(
            find.widgetWithText(TextField, 'Prezzo (€)'), '12,50');
        await tester.enterText(
            find.widgetWithText(TextField, 'Gradazione (% vol)'), '14.5');
        await tester.pump();
        await _tap(tester, find.widgetWithText(ChoiceChip, type));
        await _tap(tester, add);
        // Si resta sul nome, con il modulo vuoto.
        expect(_typing(tester, name), isTrue);
        expect(tester.widget<TextField>(name).controller!.text, isEmpty);
        for (final badge in ['12,50 €', '14,5°', 'oltre budget']) {
          expect(find.text(badge), findsOneWidget);
        }

        await _tap(tester, find.byTooltip('Modifica'));
        expect(tester.widget<TextField>(name).controller!.text, 'Etichetta');
        await tester.enterText(
            find.widgetWithText(TextField, 'Prezzo (€)'), '8');
        await _tap(tester, find.text('Salva modifica'));
        expect(find.text('8 €'), findsOneWidget);
        expect(find.text('oltre budget'), findsNothing);

        await _tap(tester, find.byTooltip('Elimina'));
        expect(find.byTooltip('Elimina'), findsNothing);
        await _tap(tester, find.byTooltip('Chiudi'));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
