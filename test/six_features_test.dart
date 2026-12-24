import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/core/constants.dart';
import 'package:stappa/core/narration.dart';
import 'package:stappa/core/territories.dart';
import 'package:stappa/main.dart';
import 'package:stappa/models/bottle.dart';
import 'package:stappa/models/favorite_bottle.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/pairing_result.dart';
import 'package:stappa/models/shelf.dart';
import 'package:stappa/screens/result_screen.dart';
import 'package:stappa/services/ai_provider.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';
import 'package:stappa/services/image_service.dart';
import 'package:stappa/services/storage_service.dart';

String _prompt(PairingRequest r, [List<Bottle> cellar = const []]) =>
    GeminiSommelierProvider.buildUserPrompt(r, cellar);

PairingRequest _request({
  List<String> zones = const [],
  bool filter = false,
  DrinkChoice drink = DrinkChoice.mix,
  double? wine,
  double? beer,
  List<String> candidates = const [],
  int photos = 0,
  bool useCellar = false,
}) =>
    PairingRequest(
      occasion: 'Cena',
      menu: 'pizza',
      zones: zones,
      filterByTerritory: filter,
      drink: drink,
      maxWineAbv: wine,
      maxBeerAbv: beer,
      candidates: candidates,
      photoCount: photos,
      useCellar: useCellar,
    );

/// Risposta Gemini finta che contiene [text].
GeminiSommelierProvider _gemini(String text, {void Function(Map)? onBody}) =>
    GeminiSommelierProvider(
      apiKey: 'k',
      modelId: 'm',
      client: MockClient((req) async {
        onBody?.call(jsonDecode(req.body) as Map);
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': text}
                    ]
                  }
                }
              ]
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );

Map<String, dynamic> _option(String name, [String type = 'wine']) => {
      'beverageType': type,
      'name': name,
      'originOrStyle': 'Sardegna',
      'abv': '11.5',
      'identikit': 'Fresco e sapido, da uve coltivate vicino al mare.',
      'whyItWorks': 'La sapidità accompagna il piatto senza coprirlo.',
      'glassType': 'Calice a tulipano',
      'glassReason': 'Raccoglie i profumi.',
      'servingTemp': '8–10 °C',
    };

final _newJson = jsonEncode({
  'summary': 'Tre strade.',
  'courses': [
    {
      'course': 'Antipasto',
      'options': [
        _option('Vermentino di Sardegna DOC'),
        _option('Saison', 'beer'),
        _option('Franciacorta Brut', 'sparkling'),
        _option('Di troppo'),
      ],
    },
  ],
});

Future<AppState> _state([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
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

/// PNG 1×1.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'), (_) async => 1);
  });

  group('Territorio', () {
    test('filtro spento: nessun territorio arriva a Gemini', () async {
      Map? body;
      await _gemini(_newJson, onBody: (b) => body = b).suggestPairings(
          _request(zones: [AppConstants.defaultTerritory]));
      final sent = jsonEncode(body);
      for (final word in ['Avellino', 'Campania', 'Aversa', 'Bologn']) {
        expect(sent, isNot(contains(word)), reason: word);
      }
      expect(sent, contains('Nessun vincolo geografico'));
    });

    test('filtro acceso senza zone equivale a nessun vincolo', () {
      expect(_prompt(_request(filter: true)),
          contains(GeminiSommelierProvider.noTerritoryRule));
    });

    test('più zone selezionate compaiono tutte', () {
      final p = _prompt(_request(
          filter: true, zones: ['Campania', 'Sardegna', 'Toscana']));
      expect(p, contains('Campania; Sardegna; Toscana'));
      expect(p, contains('esclusivamente'));
      expect(p, contains('variando'));
      expect(p, isNot(contains('Nessun vincolo geografico')));
    });

    test('20 regioni, province senza doppioni', () {
      final provinces = italianRegions.values.expand((e) => e).toList();
      expect(italianRegions, hasLength(20));
      expect(provinces.toSet(), hasLength(provinces.length));
    });

    test('storico precedente: il territorio conta solo se era attivo', () {
      final on = PairingRequest.fromJson(
          {'territory': 'Avellino, Campania', 'stayInTerritory': true});
      expect(on.activeZones, ['Avellino, Campania']);
      final off = PairingRequest.fromJson(
          {'territory': 'Avellino, Campania', 'stayInTerritory': false});
      expect(off.zones, isEmpty);
      expect(off.filterByTerritory, isFalse);
    });
  });

  group('Gradazione massima', () {
    test('entra nel prompt per vino e birra', () {
      final p = _prompt(_request(wine: 11.5, beer: 4.5));
      expect(p, contains('Gradazione massima vino e bollicine: 11,5% vol'));
      expect(p, contains('Gradazione massima birra: 4,5% vol'));
    });

    test('analcolico, filtri non pertinenti e libera', () {
      expect(_prompt(_request(wine: 0.5)), contains('analcolico'));
      final beerOnly =
          _prompt(_request(drink: DrinkChoice.beer, wine: 12, beer: 5));
      expect(beerOnly, isNot(contains('massima vino')));
      expect(beerOnly, contains('massima birra: 5% vol'));
      expect(_prompt(_request()), isNot(contains('Gradazione massima')));
    });

    test('la dispensa porta la gradazione', () {
      final p = _prompt(_request(useCellar: true), const [
        Bottle(id: '1', name: 'Fiano', category: BottleCategory.wine, abv: 13)
      ]);
      expect(p, contains('"abv":"13% vol"'));
    });

    test('roundtrip nello storico', () {
      final back = PairingRequest.fromJson(jsonDecode(jsonEncode(
          _request(wine: 12, beer: 0.5, candidates: ['A'], photos: 2)
              .toJson())) as Map<String, dynamic>);
      expect(back.maxWineAbv, 12);
      expect(back.maxBeerAbv, 0.5);
      expect(back.candidates, ['A']);
      expect(back.photoCount, 2);
      expect(PairingRequest.fromJson({'hasMenuPhoto': true}).photoCount, 1);
    });
  });

  group('Scegli tra queste', () {
    test('vincolo stretto su foto ed elenco; la dispensa è esclusa', () {
      final p = _prompt(
          _request(
              candidates: ['Vermentino Argiolas 9€', 'Pecorino 8€'],
              photos: 2,
              useCellar: true),
          const [
            Bottle(id: '1', name: 'Di casa', category: BottleCategory.wine)
          ]);
      expect(p, contains('ESCLUSIVAMENTE'));
      expect(p, contains('la #1 batte le altre'));
      expect(p, contains('Vermentino Argiolas 9€'));
      expect(p, contains('Foto allegate di scaffale / bottiglie / carta: 2.'));
      expect(p, contains('Usa la mia dispensa: false'));
      expect(p, isNot(contains('Di casa')));
    });

    test('tutte le foto partono come inline_data', () async {
      Map? body;
      await _gemini(_newJson, onBody: (b) => body = b).suggestPairings(
          _request(photos: 3),
          photos: [for (var i = 0; i < 3; i++) PickedImage(_png, 'image/png')]);
      final parts = body!['contents'][0]['parts'] as List;
      expect(parts.where((p) => p['inline_data'] != null), hasLength(3));
    });

    test('nessuna candidata adatta: mostra la spiegazione', () {
      expect(
          _gemini('{"summary":"Nessuna è analcolica.","courses":[]}')
              .suggestPairings(_request(photos: 1, wine: 0.5)),
          throwsA(predicate((e) =>
              e is AiException && e.message == 'Nessuna è analcolica.')));
    });

    test('elenco: virgole decimali salve e testo non ancora aggiunto', () {
      expect(splitCandidates('Vermentino 9,50€, Falanghina 11€; Pecorino 8\nX.'),
          ['Vermentino 9,50€', 'Falanghina 11€', 'Pecorino 8', 'X']);
      final draft = ShelfDraft()
        ..items.add(const ShelfItem(name: 'A'))
        ..pendingName = 'B';
      draft.photos.add(PickedImage(_png, 'image/png'));
      expect(draft.entries.map((e) => e.name), ['A', 'B']);
      expect(draft.summary, 'Scaffale attivo · 1 foto · 2 bottiglie inserite');
      draft.clear();
      expect(draft.isEmpty, isTrue);
    });
  });

  group('PairingResult', () {
    test('nuovo formato courses → options, al massimo 3', () {
      final r = PairingResult.parse(_newJson);
      final options = r.courses.single.options;
      expect(options.map((o) => o.beverageType), [
        BottleCategory.wine,
        BottleCategory.beer,
        BottleCategory.sparkling
      ]);
      expect(options.first.abv, '11,5% vol');
    });

    test('vecchio formato pairings convertito e risalvato nel nuovo', () {
      const old =
          '[{"id":"1","date":"2026-01-02T10:00:00","request":{"menu":"m"},'
          '"result":{"summary":"s","pairings":[{"course":"Antipasto",'
          '"beverageType":"beer","name":"Saison","alternative":"Blanche"}]}}]';
      final saved = SavedPairing.decodeList(old);
      final course = saved.single.result.courses.single;
      expect(course.course, 'Antipasto');
      expect(course.options.single.beverageType, BottleCategory.beer);
      expect(course.options.single.alternative, 'Blanche');
      final again = SavedPairing.encodeList(saved);
      expect(again, contains('"courses"'));
      expect(SavedPairing.decodeList(again).single.result.allOptions.single.name,
          'Saison');
    });

    test('condivisione e voce coprono tutte le opzioni', () {
      final r = PairingResult.parse(_newJson);
      final share = shareText(_request(), r);
      final speech = speechForResult(r);
      for (final o in r.allOptions) {
        expect(share, contains('*${o.name}*'));
        expect(speech, contains(o.name));
      }
      expect(share, contains('11,5% vol'));
      expect(speech, contains('Prima scelta'));
      expect(speech, contains('Opzione numero 3'));
    });
  });

  group('Gradazione in dispensa', () {
    test('dati vecchi senza abv e nuovi con abv', () {
      final old = Bottle.decodeList('[{"id":"a","name":"X","type":"wine"}]');
      expect(old.single.abv, isNull);
      const b = Bottle(
          id: '1', name: 'Y', category: BottleCategory.wine, abv: 12.5);
      expect(Bottle.decodeList(Bottle.encodeList([b])).single.abv, 12.5);
      expect(Bottle.decodeList('[{"name":"Z","abv":"13,5% vol"}]').single.abv,
          13.5);
      expect(formatAbv(12.5), '12,5% vol');
      expect(parseAbv('boh'), isNull);
      expect(parseAbv(2019), isNull);
    });

    test('scansione e scheda popolano la gradazione', () async {
      final draft = await _gemini('{"name":"K","abv":"12,5"}')
          .scanBottleLabel(_png, 'image/png');
      expect(draft.toBottle('1').abv, 12.5);

      SharedPreferences.setMockInitialValues({});
      final s = AppState(await StorageService.create(),
          aiFactory: (_) => _gemini('{"description":"d","abv":"14"}'));
      await s.upsertBottle(const Bottle(
          id: '1', name: 'Taurasi', category: BottleCategory.wine));
      await s.upsertBottle(const Bottle(
          id: '2', name: 'Fiano', category: BottleCategory.wine, abv: 13));
      await s.generateDetails('1');
      await s.generateDetails('2');
      expect(s.bottleById('1')!.abv, 14);
      expect(s.bottleById('2')!.abv, 13, reason: 'vale il dato inserito a mano');
    });
  });

  group('Avviso oltre il limite', () {
    test('parsing: virgole, punti e intervalli (vale il massimo)', () {
      for (final (text, value) in <(String, double?)>[
        ('12,5', 12.5),
        ('12.5% vol', 12.5),
        ('11,5-12,5% vol', 12.5),
        ('11.5 – 12.5%', 12.5),
        ('12,5% - 11,5% vol', 12.5),
        ('da 4 a 5,2°', 5.2),
        ('tra 11 e 13% vol', 13),
        ('6% vol, lattina 33 cl', 6),
        ('13% vol (2019)', 13),
        ('≤0,5% vol', 0.5),
        ('non dichiarata', null),
        ('', null),
      ]) {
        expect(parseAbv(text), value, reason: text);
      }
    });

    testWidgets('badge solo sulle proposte che superano il proprio limite',
        (tester) async {
      _phone(tester);
      // Tutto visibile insieme, per contare i badge su tutte le card.
      tester.view.physicalSize = const Size(375, 4000);
      Map<String, dynamic> option(String name, String type, String abv) =>
          {..._option(name, type), 'abv': abv};
      final result = PairingResult.parse(jsonEncode({
        'courses': [
          {
            'course': 'Cena',
            'options': [
              option('Vino al limite', 'wine', '12% vol'),
              option('Bolle sopra', 'sparkling', '11,5-12,5% vol'),
              option('Birra sopra', 'beer', '6.5'),
            ],
          },
        ],
      }));
      Future<void> show(PairingRequest request) async {
        await tester.pumpWidget(AppScope(
          state: await _state(),
          child: MaterialApp(
              home: ResultScreen(
                  key: UniqueKey(),
                  request: request,
                  initialResult: result)),
        ));
        await tester.pumpAndSettle();
      }

      await show(_request(wine: 12, beer: 5));
      expect(find.text('Oltre il limite di 12% vol'), findsOneWidget);
      expect(find.text('Oltre il limite di 5% vol'), findsOneWidget);
      await show(_request());
      expect(find.textContaining('Oltre il limite'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Preferiti', () {
    FavoriteBottle fav(String id, String name) => FavoriteBottle(
        id: id,
        name: name,
        beverageType: BottleCategory.wine,
        abv: '12% vol',
        savedAt: DateTime(2026, 1, 1));

    test('salvataggio, dedup, nota, rimozione e ripristino', () async {
      final s = await _state();
      await s.addFavorite(fav('1', 'Fiano  di Avellino'));
      await s.addFavorite(fav('2', ' fiano di avellino '));
      expect(s.favorites, hasLength(1));
      await s.setFavoriteNote('1', 'ottimo');
      expect(s.storage.loadFavorites().single.personalNote, 'ottimo');
      final saved = s.favorites.single;
      await s.removeFavorite('1');
      expect(s.storage.loadFavorites(), isEmpty);
      await s.addFavorite(saved);
      expect(s.storage.loadFavorites().single.personalNote, 'ottimo');
    });

    test('decode tollera dati corrotti e doppioni', () {
      expect(FavoriteBottle.decodeList('{{'), isEmpty);
      final list = FavoriteBottle.decodeList(
          '[5,{"name":""},{"name":"A"},{"name":"a"},'
          '{"name":"B","suggestedPairings":"x"}]');
      expect(list.map((f) => f.name), ['A', 'B']);
    });

    test('in dispensa: copia, poi aumenta la quantità', () async {
      final s = await _state();
      for (final id in ['a', 'b']) {
        final bottle = fav('1', 'Fiano').toBottle(id);
        await s.addToCellar(bottle, mergeInto: s.matchInCellar(bottle)?.id);
      }
      expect(s.cellar.single.quantity, 2);
      expect(s.cellar.single.abv, 12);
    });
  });

  group('Interfaccia', () {
    testWidgets('quattro tab, territorio e gradazione fino al prompt',
        (tester) async {
      _phone(tester);
      await tester.pumpWidget(StappaApp(state: await _state()));
      await tester.pumpAndSettle();
      for (final t in ['Abbina', 'Dispensa', 'Preferiti', 'Storico']) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.text('Tutte le regioni · Nessun limite geografico'),
          findsOneWidget);
      expect(find.byType(InputChip), findsNothing);

      await _tap(tester, find.byType(Switch).first);
      expect(find.widgetWithText(InputChip, AppConstants.defaultTerritory),
          findsOneWidget);
      await _tap(tester, find.text('Aggiungi regioni / province'));
      final search = find.widgetWithText(
          TextField, 'Cerca regione, provincia o scrivi una zona');
      await tester.enterText(search, 'sarde');
      await tester.pumpAndSettle();
      // La regione precede le province che la citano nel sottotitolo.
      await _tap(tester, find.widgetWithText(CheckboxListTile, 'Sardegna').first);
      await tester.enterText(search, 'Cilento');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Aggiungi «Cilento»'));
      await _tap(tester, find.text('Fatto (3)'));
      expect(find.byType(InputChip), findsNWidgets(3));
      await _tap(tester, find.byTooltip('Rimuovi Cilento'));
      expect(find.byType(InputChip), findsNWidgets(2));
      await _tap(tester, find.byType(Switch).first);
      expect(find.byType(InputChip), findsNothing);

      await tester.scrollUntilVisible(find.text('Preferenze avanzate'), 200,
          scrollable: find.byType(Scrollable).first);
      await _tap(tester, find.text('Preferenze avanzate'));
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('wine-abv')), 150,
          scrollable: find.byType(Scrollable).first);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Max 11,5°'));
      expect(
          tester
              .widget<ChoiceChip>(
                  find.widgetWithText(ChoiceChip, 'Max 11,5°'))
              .selected,
          isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('scaffale: elenco, badge in Home, Modifica e Svuota',
        (tester) async {
      _phone(tester);
      await tester.pumpWidget(StappaApp(state: await _state()));
      await tester.pumpAndSettle();
      final open = find.text('Scegli tra queste (Carta ristorante / Scaffale)');
      await tester.scrollUntilVisible(open, 200,
          scrollable: find.byType(Scrollable).first);
      await _tap(tester, open);
      for (final name in ['Vermentino', 'Pecorino']) {
        await tester.enterText(find.byKey(const ValueKey('shelf-name')), name);
        await tester.pump();
        await _tap(tester, find.text('+ Aggiungi alla lista'));
      }
      expect(find.byTooltip('Elimina'), findsNWidgets(2));
      await _tap(tester, find.text('Fatto'));
      expect(find.text('Scaffale attivo · 2 bottiglie inserite'), findsOneWidget);
      expect(find.text('Vermentino, Pecorino'), findsOneWidget);
      await _tap(tester, find.text('Modifica'));
      expect(find.byTooltip('Elimina'), findsNWidgets(2));
      await _tap(tester, find.text('Fatto'));
      await _tap(tester, find.text('Svuota'));
      expect(find.textContaining('Scaffale attivo'), findsNothing);
      // La card resta: si torna su fino al titolo.
      await tester.scrollUntilVisible(open, -100,
          scrollable: find.byType(Scrollable).first);
      expect(open, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('risultato: tre schede, cuore, badge scaffale',
        (tester) async {
      _phone(tester);
      final state = await _state();
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          home: ResultScreen(
            request: _request(candidates: ['x'], zones: ['Sardegna']),
            initialResult: PairingResult.parse(_newJson),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Scelta dal tuo scaffale / carta'), findsOneWidget);
      expect(find.text('Scelta #1'), findsOneWidget);
      await _tap(tester, find.byTooltip('Preferito').first);
      expect(state.favorites.single.name, 'Vermentino di Sardegna DOC');
      expect(state.favorites.single.suggestedPairings, ['Antipasto']);
      await _tap(tester, find.byTooltip('Togli dai preferiti'));
      expect(state.favorites, isEmpty);
      await _tap(tester, find.text('Annulla'));
      expect(state.favorites, hasLength(1));
      final list = find.byType(Scrollable).first;
      for (final label in ['Opzione #2', 'Opzione #3']) {
        await tester.scrollUntilVisible(find.text(label), 200,
            scrollable: list);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('preferiti: filtri, ricerca, scheda, dispensa e Annulla',
        (tester) async {
      _phone(tester);
      final state = await _state();
      await state.addFavorite(FavoriteBottle.fromOption(
          PairingOption.fromJson(_option('Vermentino di Sardegna DOC'))));
      await state.addFavorite(FavoriteBottle.fromOption(
          PairingOption.fromJson(_option('Saison', 'beer'))));
      await tester.pumpWidget(StappaApp(state: state));
      await tester.tap(find.text('Preferiti'));
      await tester.pumpAndSettle();

      await _tap(tester, find.widgetWithText(ChoiceChip, 'Birre'));
      expect(find.text('Vermentino di Sardegna DOC'), findsNothing);
      // La barra dei filtri scorre: torna all'inizio.
      await tester.drag(
          find.widgetWithText(ChoiceChip, 'Birre'), const Offset(600, 0));
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Tutti'));
      final search = find.widgetWithText(TextField, 'Cerca per nome o zona');
      await tester.enterText(search, 'vermen');
      await tester.pumpAndSettle();
      expect(find.text('Saison'), findsNothing);

      await _tap(tester, find.text('Vermentino di Sardegna DOC'));
      await tester.enterText(
          find.widgetWithText(TextField, 'Nota personale'), 'Da ricomprare');
      await _tap(tester, find.text('In Dispensa'));
      await _tap(tester, find.text('Aggiungi in Dispensa'));
      expect(state.cellar.single.abv, 11.5);
      await _tap(tester, find.text('Rimuovi dai preferiti'));
      expect(state.favorites, hasLength(1));
      await _tap(tester, find.text('Annulla'));
      expect(state.favorites, hasLength(2));
      expect(state.favorites.map((f) => f.personalNote),
          contains('Da ricomprare'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dispensa: gradazione dal form alla scheda e al cuore',
        (tester) async {
      _phone(tester);
      final state = await _state();
      await tester.pumpWidget(StappaApp(state: state));
      await tester.tap(find.text('Dispensa'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Aggiungi'));
      await _tap(tester, find.text('Inserimento manuale veloce'));
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Nome'), 'Fiano');
      final abv = find.widgetWithText(TextFormField, 'Gradazione (% vol)');
      await tester.enterText(abv, 'tanta');
      await _tap(tester, find.text('Salva in dispensa'));
      expect(state.cellar, isEmpty);
      await tester.enterText(abv, '12.5');
      await _tap(tester, find.text('Salva in dispensa'));
      expect(state.cellar.single.abv, 12.5);
      expect(find.text('12,5% vol'), findsOneWidget);
      await _tap(tester, find.text('Fiano'));
      await _tap(tester, find.byTooltip('Preferito'));
      expect(state.favorites.single.abv, '12,5% vol');
      expect(tester.takeException(), isNull);
    });
  });
}
