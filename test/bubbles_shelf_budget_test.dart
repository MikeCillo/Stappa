import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/main.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/pairing_result.dart';
import 'package:stappa/screens/result_screen.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';
import 'package:stappa/services/image_service.dart';
import 'package:stappa/services/storage_service.dart';

String _prompt(PairingRequest r) =>
    GeminiSommelierProvider.buildUserPrompt(r, const []);

const _mealLabel = GeminiSommelierProvider.mealShelfLabel;
const _afterLabel = GeminiSommelierProvider.afterShelfLabel;

const _reply =
    '{"summary":"s","courses":[{"course":"Fine Pasto","options":'
    '[{"name":"Asti","beverageType":"sparkling"}]}]}';

/// Parti multipart del messaggio utente inviato a Gemini.
Future<List<dynamic>> _parts(
  PairingRequest r, {
  List<PickedImage> meal = const [],
  List<PickedImage> after = const [],
}) async {
  late Map<String, dynamic> body;
  await GeminiSommelierProvider(
    apiKey: 'k',
    modelId: 'm',
    client: MockClient((req) async {
      body = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': _reply},
                ],
              },
            },
          ],
        }),
        200,
      );
    }),
  ).suggestPairings(r, photos: meal, afterDinnerPhotos: after);
  return body['contents'][0]['parts'] as List<dynamic>;
}

PickedImage _image(int byte) =>
    PickedImage(Uint8List.fromList([byte]), 'image/jpeg');

/// Sequenza leggibile: le etichette e il byte di ogni immagine.
List<Object> _sequence(List<dynamic> parts) => [
  for (final p in parts.skip(1))
    p['text'] as String? ??
        base64Decode(p['inline_data']['data'] as String).single,
];

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  return AppState(await StorageService.create());
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(375, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => 1,
        );
  });

  group('Bollicine nel Fine Pasto', () {
    test('selezione multipla ed esclusioni opposte', () {
      expect(toggleFilter({BubbleColor.white}, BubbleColor.rose), {
        BubbleColor.white,
        BubbleColor.rose,
      });
      for (final dry in [BubbleStyle.pasDose, BubbleStyle.brut]) {
        for (final soft in [BubbleStyle.demiSec, BubbleStyle.sweet]) {
          expect(toggleFilter({dry}, soft), {soft});
          expect(toggleFilter({soft}, dry), {dry});
        }
      }
      expect(toggleFilter({BubbleStyle.classico}, BubbleStyle.charmat), {
        BubbleStyle.charmat,
      });
      expect(
        toggleFilter({BubbleStyle.brut, BubbleStyle.extraDry}, BubbleStyle.charmat),
        {BubbleStyle.brut, BubbleStyle.extraDry, BubbleStyle.charmat},
      );
      expect(toggleFilter({BubbleStyle.brut}, BubbleStyle.brut), isEmpty);
    });

    test('nel prompt solo con la tipologia Bollicine', () {
      const on = PairingRequest(
        occasion: 'Cena',
        menu: '',
        afterDinner: true,
        afterTypes: {AfterDinnerType.bubbles},
        bubbleColors: {BubbleColor.rose, BubbleColor.white},
        bubbleStyles: {
          BubbleStyle.charmat,
          BubbleStyle.extraDry,
          BubbleStyle.brut,
        },
      );
      final p = _prompt(on);
      expect(p, contains('bollicine / spumante / champagne'));
      expect(p, contains('Bollicine Fine Pasto, colore: bianco o rosato'));
      expect(p, contains('Bollicine Fine Pasto, dosaggio: Brut o Extra Dry'));
      expect(
        p,
        contains('Bollicine Fine Pasto, metodo: Metodo Charmat o Prosecco'),
      );
      const off = PairingRequest(
        occasion: 'Cena',
        menu: '',
        afterDinner: true,
        afterTypes: {AfterDinnerType.amaro},
        bubbleColors: {BubbleColor.rose},
      );
      expect(_prompt(off), isNot(contains('Bollicine Fine Pasto')));
    });

    testWidgets('sotto-filtri visibili solo quando attivi', (tester) async {
      _phone(tester);
      await tester.pumpWidget(StappaApp(state: await _state()));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('after-dinner'));
      await _scrollTo(tester, toggle);
      await _tap(tester, toggle);
      expect(find.text('Colore bollicine'), findsNothing);

      Future<void> chip(String label) async {
        final f = find.widgetWithText(FilterChip, label);
        await _scrollTo(tester, f);
        await _tap(tester, f);
      }

      bool selected(String label) => tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, label))
          .selected;

      await chip('Bollicine / Spumante / Champagne');
      await chip('Rosato');
      await chip('Brut');
      await chip('Demi-Sec');
      expect(selected('Demi-Sec'), isTrue);
      expect(selected('Brut'), isFalse);
      await chip('Bollicine / Spumante / Champagne');
      expect(find.text('Colore bollicine'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Carta / scaffale di Pasto e Fine Pasto', () {
    const both = PairingRequest(
      occasion: 'Cena',
      menu: 'spaghetti',
      useCellar: true,
      photoCount: 2,
      candidates: ['Fiano 14€'],
      afterDinner: true,
      afterDinnerShelfPhotos: 1,
      afterDinnerShelfText: ['Passito 6€'],
    );

    test('testo: due liste distinte ed esclusive', () {
      final p = _prompt(both);
      final meal = p.indexOf(_mealLabel);
      final after = p.indexOf(_afterLabel);
      expect(meal, isNonNegative);
      expect(after, greaterThan(meal));
      expect(p.substring(meal, after), contains('["Fiano 14€"]'));
      expect(p.substring(meal, after), isNot(contains('Passito')));
      expect(p.substring(after), contains('["Passito 6€"]'));
      expect(p.substring(after), contains('ESCLUSIVAMENTE'));
      expect(p, isNot(contains('altrimenti scegli liberamente')));
      expect(p, contains('Usa la mia dispensa: false'));
    });

    test('immagini: ogni gruppo segue la propria etichetta', () async {
      final parts = await _parts(
        both,
        meal: [_image(1), _image(2)],
        after: [_image(3)],
      );
      expect(_sequence(parts), [_mealLabel, 1, 2, _afterLabel, 3]);
    });

    test('solo Fine Pasto: nessuna lista del pasto', () async {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: '',
        useCellar: true,
        afterDinner: true,
        afterDinnerShelfPhotos: 1,
      );
      expect(r.afterDinnerOnly, isTrue);
      expect(r.shelfMode, isFalse);
      expect(_prompt(r), isNot(contains(_mealLabel)));
      expect(_sequence(await _parts(r, after: [_image(3)])), [_afterLabel, 3]);
    });

    test('solo Pasto: il fine pasto preferisce quella lista', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'spaghetti',
        candidates: ['Fiano'],
        afterDinner: true,
      );
      final p = _prompt(r);
      expect(p, isNot(contains(_afterLabel)));
      expect(p, contains('altrimenti scegli liberamente'));
    });
  });

  group('Prezzo massimo', () {
    test('con carta e gradazione: leggere i prezzi', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'spaghetti',
        photoCount: 1,
        maxPriceEur: 18,
        maxWineAbv: 12,
        afterDinner: true,
        afterDinnerShelfPhotos: 1,
        maxAfterDinnerPriceEur: 7.5,
      );
      final p = _prompt(r);
      expect(p, contains('Prezzo massimo per bottiglia (Pasto): 18€'));
      expect(p, contains('Gradazione massima vino e bollicine: 12% vol'));
      expect(p, contains('Prezzi (PASTO): leggi il prezzo'));
      expect(p, contains('come in carta): 7,50€'));
      expect(p, contains('Prezzi (FINE PASTO): leggi il prezzo'));
      expect(p, contains('cita il prezzo letto in "whyItWorks"'));
    });

    test('senza carta: tetto sul prezzo medio stimato', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'spaghetti',
        maxPriceEur: 25,
        afterDinner: true,
        maxAfterDinnerPriceEur: 10,
      );
      final p = _prompt(r);
      expect(p, contains('25€ come tetto realistico'));
      expect(p, contains('10€ come tetto realistico'));
      expect(p, isNot(contains('leggi il prezzo')));
      expect(p, isNot(contains('Fascia di prezzo per bottiglia: nessun')));
    });

    test('il tetto del pasto non vale per il solo Fine Pasto', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: '',
        maxPriceEur: 25,
        afterDinner: true,
      );
      expect(_prompt(r), isNot(contains('Prezzo massimo')));
    });

    testWidgets('chip e "Altro €" in Home, fascia alternativa', (tester) async {
      _phone(tester);
      await tester.pumpWidget(StappaApp(state: await _state()));
      await tester.pumpAndSettle();
      final budget = find.byKey(const ValueKey('meal-budget'));
      await _scrollTo(tester, budget);
      Finder pill(String label) => find.descendant(
        of: budget,
        matching: find.widgetWithText(ChoiceChip, label),
      );
      bool selected(String label) =>
          tester.widget<ChoiceChip>(pill(label)).selected;
      final custom = find.descendant(
        of: budget,
        matching: find.byType(TextField),
      );

      await tester.ensureVisible(custom);
      await tester.enterText(custom, '18');
      await tester.pumpAndSettle();
      expect(selected('Libero'), isFalse);
      expect(selected('Max 15€'), isFalse);
      await _tap(tester, pill('Max 25€'));
      expect(selected('Max 25€'), isTrue);
      expect(tester.widget<TextField>(custom).controller!.text, isEmpty);
      await tester.ensureVisible(custom);
      await tester.enterText(custom, '45');
      await tester.pumpAndSettle();
      expect(selected('Max 25€'), isFalse);

      // Scegliere una fascia annulla il prezzo massimo.
      await _scrollTo(tester, find.text('Preferenze avanzate'));
      await _tap(tester, find.text('Preferenze avanzate'));
      final preset = find.widgetWithText(ChoiceChip, 'Enoteca (10–25€)');
      await _scrollTo(tester, preset);
      await _tap(tester, preset);
      await tester.scrollUntilVisible(
        budget,
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(selected('Libero'), isTrue);
      expect(tester.widget<TextField>(custom).controller!.text, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('riepilogo dei limiti in cima al risultato', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        AppScope(
          state: await _state(),
          child: MaterialApp(
            home: ResultScreen(
              request: const PairingRequest(
                occasion: 'Cena',
                menu: 'spaghetti',
                maxPriceEur: 25,
                maxWineAbv: 12,
                candidates: ['Fiano'],
                afterDinner: true,
                maxAfterDinnerPriceEur: 8,
                afterDinnerShelfText: ['Passito'],
              ),
              initialResult: PairingResult.parse(_reply),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Max 25€ · Max 12° · Carta/Scaffale'), findsOneWidget);
      expect(find.text('Fine pasto: Max 8€ · Carta/Scaffale'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Storico', () {
    test('andata e ritorno dei nuovi campi', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'm',
        maxPriceEur: 18.5,
        afterDinner: true,
        afterTypes: {AfterDinnerType.bubbles},
        bubbleColors: {BubbleColor.rose},
        bubbleStyles: {BubbleStyle.sweet},
        maxAfterDinnerPriceEur: 10,
        afterDinnerShelfPhotos: 2,
        afterDinnerShelfText: ['Asti'],
      );
      final back = PairingRequest.fromJson(
        jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>,
      ).copyWith(avoid: ['x']);
      expect(back.maxPriceEur, 18.5);
      expect(back.afterTypes, {AfterDinnerType.bubbles});
      expect(back.bubbleColors, {BubbleColor.rose});
      expect(back.bubbleStyles, {BubbleStyle.sweet});
      expect(back.maxAfterDinnerPriceEur, 10);
      expect(back.afterDinnerShelfPhotos, 2);
      expect(back.afterDinnerShelfText, ['Asti']);
    });

    test('voci salvate senza i nuovi campi', () {
      final old = SavedPairing.decodeList(
        '[{"id":"1","date":"2026-01-02T10:00:00","request":{"menu":"m",'
        '"priceMax":25,"photoCount":1,"afterDinner":true,'
        '"afterTypes":["amaro"]},"result":{"summary":"s","courses":'
        '[{"course":"Cena","options":[{"name":"Fiano"}]}]}}]',
      ).single.request;
      expect(old.maxPriceEur, isNull);
      expect(old.maxAfterDinnerPriceEur, isNull);
      expect(old.bubbleColors, isEmpty);
      expect(old.bubbleStyles, isEmpty);
      expect(old.afterDinnerShelfPhotos, 0);
      expect(old.afterDinnerShelfText, isEmpty);
      expect(old.priceLabel, '< 25 €');
      expect(old.shelfMode, isTrue);
      expect(old.afterShelfMode, isFalse);
    });
  });
}
