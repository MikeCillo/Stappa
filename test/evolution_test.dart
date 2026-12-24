import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/core/narration.dart';
import 'package:stappa/main.dart';
import 'package:stappa/models/bottle.dart';
import 'package:stappa/models/cellar_query.dart';
import 'package:stappa/models/favorite_bottle.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/pairing_result.dart';
import 'package:stappa/screens/result_screen.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';
import 'package:stappa/services/storage_service.dart';
import 'package:stappa/widgets/add_to_cellar_sheet.dart';
import 'package:stappa/widgets/zone_picker_sheet.dart';

Future<AppState> _state({String? dishes}) async {
  SharedPreferences.setMockInitialValues({});
  return AppState(
    await StorageService.create(),
    aiFactory: dishes == null
        ? null
        : (_) => GeminiSommelierProvider(
            apiKey: 'k',
            modelId: 'm',
            client: MockClient(
              (_) async => http.Response(
                jsonEncode({
                  'candidates': [
                    {
                      'content': {
                        'parts': [
                          {'text': dishes},
                        ],
                      },
                    },
                  ],
                }),
                200,
              ),
            ),
          ),
  );
}

void _phone(WidgetTester tester, [Size size = const Size(375, 740)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

const _negroni = CocktailRecipe(
  ingredients: ['30 ml Gin', '30 ml Campari', '30 ml Vermouth rosso'],
  preparation: 'Mescola nel bicchiere con ghiaccio.',
  garnish: 'Scorza d\'arancia',
  baseSpirit: 'Gin',
);

const _fiano = PairingOption(
  beverageType: BottleCategory.wine,
  name: 'Fiano di Avellino DOCG',
  originOrStyle: 'Irpinia, Campania',
  abv: '13% vol',
  identikit: 'Sapido e floreale.',
  whyItWorks: 'La freschezza pulisce il fritto.',
  glassType: 'Tulipano',
  glassReason: 'Raccoglie i profumi.',
  servingTemp: '10 °C',
  subtype: 'Bianco',
  grapesOrIngredients: 'Fiano',
);

Widget _result(AppState state, PairingRequest request, PairingResult result) =>
    AppScope(
      state: state,
      child: MaterialApp(
        home: ResultScreen(request: request, initialResult: result),
      ),
    );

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

  group('Chiusura dei fogli', () {
    Future<AppState> openDetail(WidgetTester tester) async {
      final state = await _state();
      await state.upsertBottle(
        Bottle(
          id: '1',
          name: 'Taurasi',
          category: BottleCategory.wine,
          details: BottleDetails(
            description: 'Lungo. ' * 200,
            pairings: const ['Arrosto'],
          ),
        ),
      );
      await tester.pumpWidget(StappaApp(state: state));
      await tester.tap(find.text('Dispensa'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Taurasi'));
      expect(find.text('Scheda bottiglia'), findsOneWidget);
      return state;
    }

    testWidgets('la X chiude la scheda in Dispensa, anche dopo lo scroll', (
      tester,
    ) async {
      _phone(tester);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      await openDetail(tester);
      final close = find.byTooltip('Chiudi');
      final size = tester.getSize(close);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      // Sotto la Dynamic Island.
      expect(tester.getTopLeft(close).dy, greaterThan(59));
      await tester.drag(find.text('Identikit'), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.text('Scheda bottiglia'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lo swipe sull\'intestazione chiude la scheda', (tester) async {
      _phone(tester);
      await openDetail(tester);
      await tester.fling(
        find.text('Scheda bottiglia'),
        const Offset(0, 500),
        1500,
      );
      await tester.pumpAndSettle();
      expect(find.text('Scheda bottiglia'), findsNothing);
    });

    testWidgets('territori: X sempre presente anche con la tastiera', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showZonePicker(context, const [], (_) {}),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      );
      await _tap(tester, find.text('apri'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _tap(tester, find.byTooltip('Chiudi'));
      expect(find.text('Scegli i territori'), findsNothing);
    });
  });

  group('Proposte in Dispensa', () {
    test('la scheda copiata è completa e il piatto annotato', () {
      final b = bottleFromOption(_fiano, dish: 'Pizzelle fritte');
      expect(b.subtype, 'Bianco');
      expect(b.abv, 13);
      expect(b.region, 'Irpinia, Campania');
      expect(b.details!.grapesOrIngredients, 'Fiano');
      expect(b.details!.servingTemp, '10 °C');
      expect(b.details!.glassReason, 'Raccoglie i profumi.');
      expect(b.details!.pairings, ['Pizzelle fritte']);
    });

    testWidgets('quantità scelta, poi somma a quella esistente', (
      tester,
    ) async {
      _phone(tester);
      final state = await _state();
      await tester.pumpWidget(
        _result(
          state,
          const PairingRequest(occasion: 'Cena', menu: 'fritto'),
          const PairingResult(
            summary: '',
            courses: [
              PairingCourse(course: 'Antipasto', options: [_fiano]),
            ],
          ),
        ),
      );
      await _tap(tester, find.text('In Dispensa'));
      expect(find.byTooltip('Chiudi'), findsOneWidget);
      expect(find.text('Somma la quantità'), findsNothing);
      await _tap(tester, find.byTooltip('Più'));
      await _tap(tester, find.byTooltip('Più'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Nota (opzionale)'),
        '14 €',
      );
      await _tap(tester, find.text('Aggiungi in Dispensa'));
      expect(state.cellar.single.quantity, 3);
      expect(state.cellar.single.notes, '14 €');
      expect(state.cellar.single.details!.pairings, ['Antipasto']);

      await _tap(tester, find.text('In Dispensa'));
      expect(find.text('Ne hai già 3 in dispensa'), findsOneWidget);
      await _tap(tester, find.text('Aggiungi in Dispensa'));
      expect(state.cellar.single.quantity, 4);

      await _tap(tester, find.text('In Dispensa'));
      await _tap(tester, find.text('Nuova voce'));
      await _tap(tester, find.text('Aggiungi in Dispensa'));
      expect(state.cellar.map((b) => b.quantity), unorderedEquals([4, 1]));
      expect(state.storage.loadCellar(), hasLength(2));
    });

    test('stesso nome ma altra origine non è la stessa bottiglia', () async {
      final state = await _state();
      await state.upsertBottle(
        const Bottle(
          id: '1',
          name: 'Riesling',
          category: BottleCategory.wine,
          region: 'Alsazia',
        ),
      );
      Bottle other(String region) => Bottle(
        id: '2',
        name: 'riesling ',
        category: BottleCategory.wine,
        region: region,
      );
      expect(state.matchInCellar(other('Mosella')), isNull);
      expect(state.matchInCellar(other('Alsazia, Francia'))?.id, '1');
      expect(state.matchInCellar(other(''))?.id, '1');
    });
  });

  group('Preferiti con piatto e ricetta', () {
    test('salvataggio e rilettura', () {
      final f = FavoriteBottle.fromOption(
        _fiano,
        course: 'Antipasto · Pizzelle fritte',
        menu: 'Pizzelle, ragù',
      );
      final back = FavoriteBottle.decodeList(
        FavoriteBottle.encodeList([
          f.withDishes(['Impepata']).withNote('n'),
        ]),
      ).single;
      expect(back.pairedMenu, 'Pizzelle, ragù');
      expect(back.pairedCourse, 'Antipasto · Pizzelle fritte');
      expect(back.pairingReason, _fiano.whyItWorks);
      expect(back.savedDishes, ['Impepata']);
      expect(back.subtype, 'Bianco');
      expect(back.personalNote, 'n');
      expect(
        FavoriteBottle.fromOption(_fiano, course: 'Tutto pasto').pairedCourse,
        isNull,
      );
    });

    test('dati salvati dalla versione precedente', () {
      final f = FavoriteBottle.decodeList(
        '[{"id":"1","name":"A","beverageType":"sparkling",'
        '"suggestedPairings":["Crudi"],"savedAt":"2026-01-01"}]',
      ).single;
      expect(f.beverageType, BottleCategory.sparkling);
      expect(f.pairedMenu, isNull);
      expect(f.savedDishes, isEmpty);
      expect(f.recipe, isNull);
      final b = Bottle.decodeList('[{"id":"a","name":"X","type":"beer"}]')
          .single;
      expect(b.category, BottleCategory.beer);
      expect(b.subtype, isNull);
      expect(PairingRequest.fromJson({'menu': 'm'}).afterDinner, isFalse);
    });

    testWidgets('il cuore salva il menù; Riproponi lo riporta in Abbina', (
      tester,
    ) async {
      _phone(tester);
      final state = await _state();
      await state.addFavorite(
        FavoriteBottle.fromOption(
          _fiano,
          course: 'Antipasto',
          menu: 'Pizzelle fritte e ragù',
        ),
      );
      await tester.pumpWidget(StappaApp(state: state));
      await tester.tap(find.text('Preferiti'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text(_fiano.name));
      expect(find.text('Abbinato a'), findsOneWidget);
      expect(find.text(_fiano.whyItWorks), findsOneWidget);

      await _tap(tester, find.text('Aggiungi piatto / menù'));
      await tester.enterText(
        find.widgetWithText(TextField, 'es. Pizzelle fritte'),
        'Impepata',
      );
      await _tap(tester, find.text('Salva'));
      expect(state.favorites.single.savedDishes, ['Impepata']);

      await _tap(tester, find.text('🔄 Riproponi abbinamento'));
      await _tap(tester, find.text('Pizzelle fritte e ragù').last);
      expect(find.text('Dimmi cosa mangi o che serata è'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Pizzelle fritte e ragù'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('senza piatto va diretto ai nuovi abbinamenti', (tester) async {
      _phone(tester);
      final state = await _state(
        dishes: '{"description":"d","pairings":["Sushi","Crudi"]}',
      );
      await state.addFavorite(
        FavoriteBottle(
          id: '1',
          name: 'Vecchio',
          beverageType: BottleCategory.wine,
          suggestedPairings: const ['Crudi'],
          savedAt: DateTime(2026),
        ),
      );
      await tester.pumpWidget(StappaApp(state: state));
      await tester.tap(find.text('Preferiti'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Vecchio'));
      await _tap(tester, find.text('🔄 Riproponi abbinamento'));
      expect(find.text('Sushi'), findsOneWidget);
      await _tap(tester, find.text('Ricorda'));
      expect(state.favorites.single.savedDishes, ['Sushi']);
    });
  });

  group('Fine Pasto: prompt', () {
    String prompt(PairingRequest r, [List<Bottle> cellar = const []]) =>
        GeminiSommelierProvider.buildUserPrompt(r, cellar);
    const cellar = [
      Bottle(id: '1', name: 'Fiano', category: BottleCategory.wine),
      Bottle(id: '2', name: 'Amaro di casa', category: BottleCategory.amaro),
    ];

    test('spento: non parte nulla', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'pizza',
        useCellar: true,
        // Valori rimasti nei filtri: non devono uscire.
        desserts: {Dessert.chocolate},
        maxAfterDinnerAbv: 20,
        filterAfterTerritory: true,
        afterZones: ['Sicilia'],
      );
      final all =
          '${GeminiSommelierProvider.buildSystemPrompt(r)}${prompt(r, cellar)}';
      for (final word in [
        'Fine Pasto',
        'fine pasto',
        'cioccolato\n',
        'Sicilia',
        'Amaro di casa',
        '"recipe"',
      ]) {
        expect(all, isNot(contains(word)), reason: word);
      }
    });

    test('acceso: dolce, tipologie, stile, gradazione e zone', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'pizza',
        useCellar: true,
        afterDinner: true,
        desserts: {Dessert.chocolate},
        dessertNote: 'tortino',
        afterTypes: {AfterDinnerType.cocktail, AfterDinnerType.amaro},
        afterStyles: {AfterDinnerStyle.herbal},
        maxAfterDinnerAbv: 28,
        filterAfterTerritory: true,
        afterZones: ['Sicilia'],
      );
      final p = prompt(r, cellar);
      expect(p, contains('Menù / serata: pizza'));
      expect(p, contains('A fine pasto si mangia: cioccolato, tortino'));
      expect(p, contains('amaro / digestivo o cocktail'));
      expect(p, contains('erboristico / amaricante'));
      expect(p, contains('Gradazione massima Fine Pasto: 28% vol'));
      expect(p, contains('Zone ammesse per il Fine Pasto'));
      expect(p, contains('Sicilia'));
      expect(p, contains('Amaro di casa'));
      expect(
        GeminiSommelierProvider.buildSystemPrompt(r),
        contains('"recipe"'),
      );
    });

    test('zone spente e solo fine pasto, con "Nulla"', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: '',
        afterDinner: true,
        desserts: {Dessert.none},
        dessertNote: 'ignorata',
        afterZones: ['Sicilia'],
      );
      expect(r.afterDinnerOnly, isTrue);
      final p = prompt(r);
      expect(p, contains('Solo Fine Pasto'));
      expect(p, contains('niente, solo un digestivo'));
      expect(p, isNot(contains('ignorata')));
      expect(p, isNot(contains('Sicilia')));
      expect(p, isNot(contains('Menù / serata')));
      expect(p, isNot(contains('Stile del vino')));
    });

    test('esclusioni e storico', () {
      expect(toggleFilter({AfterDinnerStyle.soft}, AfterDinnerStyle.dry), {
        AfterDinnerStyle.dry,
      });
      expect(toggleFilter({Dessert.cream, Dessert.fruit}, Dessert.none), {
        Dessert.none,
      });
      expect(toggleFilter({Dessert.none}, Dessert.cheese), {Dessert.cheese});
      const r = PairingRequest(
        occasion: 'Cena',
        menu: '',
        afterDinner: true,
        afterTypes: {AfterDinnerType.spritz},
        maxAfterDinnerAbv: 15,
      );
      final back = PairingRequest.fromJson(
        jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>,
      );
      expect(back.afterTypes, {AfterDinnerType.spritz});
      expect(back.maxAfterDinnerAbv, 15);
      expect(back.copyWith(avoid: ['x']).afterDinner, isTrue);
    });
  });

  group('Ricetta e badge', () {
    final raw = jsonEncode({
      'courses': [
        {
          'course': 'Fine Pasto',
          'options': [
            {
              'beverageType': 'aperitivo',
              'name': 'Negroni',
              'abv': '24',
              'recipe': _negroni.toJson(),
            },
            {'beverageType': 'amaro', 'name': 'Amaro liscio', 'recipe': null},
          ],
        },
      ],
    });

    test('parsing, voce e condivisione', () {
      final r = PairingResult.parse(raw);
      final recipe = r.allOptions.first.recipe!;
      expect(recipe.ingredients.first, '30 ml Gin');
      expect(recipe.preparation, contains('Mescola'));
      expect(recipe.garnish, 'Scorza d\'arancia');
      expect(r.allOptions.last.recipe, isNull);
      expect(r.allOptions.last.beverageType, BottleCategory.amaro);
      expect(
        PairingResult.parse(jsonEncode(r.toJson())).allOptions.first.recipe,
        isNotNull,
      );
      const request = PairingRequest(
        occasion: 'Cena',
        menu: '',
        afterDinner: true,
      );
      for (final text in [shareText(request, r), speechForResult(r)]) {
        expect(text, contains('30 ml Campari'));
        expect(text, contains('Scorza'));
      }
      final base = baseBottle(recipe);
      expect(
        (base.name, base.category, base.subtype),
        ('Gin', BottleCategory.spirit, 'Gin'),
      );
      expect(
        CocktailRecipe.tryParse({
          'ingredients': [
            {'amount': '60 ml', 'name': 'Aperol'},
          ],
        })!.ingredients,
        ['60 ml Aperol'],
      );
      expect(CocktailRecipe.tryParse('x'), isNull);
    });

    testWidgets('card: ricetta, avviso sul limite e base in dispensa', (
      tester,
    ) async {
      _phone(tester, const Size(375, 3000));
      final state = await _state();
      await tester.pumpWidget(
        _result(
          state,
          const PairingRequest(
            occasion: 'Cena',
            menu: 'pizza',
            maxWineAbv: 12,
            afterDinner: true,
            maxAfterDinnerAbv: 20,
          ),
          PairingResult.parse(raw),
        ),
      );
      expect(find.text('🍹 Ricetta & Preparazione'), findsOneWidget);
      expect(find.text('•  30 ml Gin'), findsOneWidget);
      expect(find.text('Oltre il limite di 20% vol'), findsOneWidget);
      expect(find.textContaining('Oltre il limite di 12'), findsNothing);
      await _tap(tester, find.byTooltip('Preferito').first);
      expect(state.favorites.single.recipe!.baseSpirit, 'Gin');
      await _tap(tester, find.text('Base in Dispensa'));
      await _tap(tester, find.text('Aggiungi in Dispensa'));
      expect(state.cellar.single.name, 'Gin');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home: solo fine pasto, senza menù', (tester) async {
      _phone(tester);
      await tester.pumpWidget(StappaApp(state: await _state()));
      final toggle = find.byKey(const ValueKey('after-dinner'));
      await tester.scrollUntilVisible(
        toggle,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, toggle);
      final list = find.byType(Scrollable).first;
      for (final label in [
        'Cosa mangi a fine pasto (opzionale)',
        'Invecchiato / Barricato',
        'Filtra territorio fine pasto',
        'Consigliami cosa stappare',
      ]) {
        await tester.scrollUntilVisible(
          find.text(label),
          150,
          scrollable: list,
        );
      }
      await _tap(tester, find.text('Consigliami cosa stappare'));
      // Senza API key si arriva al risultato con l'errore del servizio.
      expect(find.text('Il consiglio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dispensa: filtri e ordinamento', () {
    Bottle b(
      String name,
      BottleCategory c, {
      double? abv,
      int q = 1,
      String region = '',
      String? sub,
    }) => Bottle(
      id: name,
      name: name,
      category: c,
      abv: abv,
      quantity: q,
      region: region,
      subtype: sub,
    );
    final cellar = [
      b(
        'Taurasi',
        BottleCategory.wine,
        abv: 14,
        q: 2,
        region: 'Campania',
        sub: 'Rosso',
      ),
      b('Grappa', BottleCategory.spirit, abv: 42, sub: 'Grappa'),
      b(
        'Fiano',
        BottleCategory.wine,
        abv: 13,
        q: 5,
        region: 'Campania',
        sub: 'Bianco',
      ),
      b('Alta Langa', BottleCategory.sparkling, q: 3, region: 'Piemonte'),
    ];
    List<String> names(List<Bottle> l) => [for (final x in l) x.name];
    List<String> by(CellarSort s, [bool? asc]) =>
        names(sortCellar(cellar, s, asc ?? s.ascendingByDefault));

    test('ordinamenti, con i dati mancanti in fondo', () {
      expect(by(CellarSort.recent), names(cellar));
      expect(by(CellarSort.abv), ['Grappa', 'Taurasi', 'Fiano', 'Alta Langa']);
      expect(by(CellarSort.abv, true), [
        'Fiano',
        'Taurasi',
        'Grappa',
        'Alta Langa',
      ]);
      expect(by(CellarSort.quantity), [
        'Fiano',
        'Alta Langa',
        'Taurasi',
        'Grappa',
      ]);
      expect(by(CellarSort.region), [
        'Fiano',
        'Taurasi',
        'Alta Langa',
        'Grappa',
      ]);
      expect(by(CellarSort.type), ['Fiano', 'Taurasi', 'Alta Langa', 'Grappa']);
      expect(by(CellarSort.name), ['Alta Langa', 'Fiano', 'Grappa', 'Taurasi']);
    });

    test('ricerca e categoria combinate', () {
      expect(
        names(
          searchCellar(
            cellar,
            query: 'campania',
            category: BottleCategory.wine,
          ),
        ),
        ['Taurasi', 'Fiano'],
      );
      expect(names(searchCellar(cellar, query: 'bianco')), ['Fiano']);
      expect(subtypesOf(cellar), ['Bianco', 'Grappa', 'Rosso']);
    });

    testWidgets('categoria, colore e ordine sullo schermo', (tester) async {
      _phone(tester);
      final state = await _state();
      for (final x in cellar.reversed) {
        await state.upsertBottle(x);
      }
      await tester.pumpWidget(StappaApp(state: state));
      await tester.tap(find.text('Dispensa'));
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Vino'));
      expect(find.widgetWithText(ChoiceChip, 'Grappa'), findsNothing);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Bianco'));
      expect(find.text('Fiano'), findsOneWidget);
      expect(find.text('Taurasi'), findsNothing);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Tutti'));
      await _tap(tester, find.byKey(const ValueKey('cellar-sort')));
      await _tap(tester, find.text('Nome').last);
      expect(
        tester.getTopLeft(find.text('Fiano')).dy,
        lessThan(tester.getTopLeft(find.text('Taurasi')).dy),
      );
      await _tap(tester, find.byTooltip('Ordine crescente'));
      expect(
        tester.getTopLeft(find.text('Taurasi')).dy,
        lessThan(tester.getTopLeft(find.text('Fiano')).dy),
      );
      expect(tester.takeException(), isNull);
    });

    test('nuove categorie e sottotipi sopravvivono al salvataggio', () {
      for (final c in BottleCategory.values) {
        expect(BottleCategory.parse(c.name), c);
        expect(BottleCategory.parse(c.label), c, reason: c.label);
      }
      final back = Bottle.decodeList(Bottle.encodeList(cellar));
      expect(back[1].category, BottleCategory.spirit);
      expect(back[1].subtype, 'Grappa');
      final draft = BottleDraft.fromJson({
        'name': 'X',
        'type': 'amaro',
        'subtype': 'erboristico',
      });
      expect(
        (draft.category, draft.subtype),
        (BottleCategory.amaro, 'Erboristico'),
      );
    });

    test('la scheda AI compila il sottotipo mancante', () async {
      final state = await _state(
        dishes: '{"description":"d","subtype":"rosso"}',
      );
      await state.upsertBottle(b('Aglianico', BottleCategory.wine));
      await state.generateDetails('Aglianico');
      expect(state.cellar.single.subtype, 'Rosso');
    });
  });
}
