import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/core/constants.dart';
import 'package:stappa/core/narration.dart';
import 'package:stappa/models/bottle.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/pairing_result.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';
import 'package:stappa/services/storage_service.dart';
import 'package:stappa/services/tts_service.dart';

String _prompt(PairingRequest r, [List<Bottle> cellar = const []]) =>
    GeminiSommelierProvider.buildUserPrompt(r, cellar);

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

const _detailsJson =
    '{"description":"Rosso pieno","grapesOrIngredients":"Aglianico",'
    '"servingTemp":"18 °C","glassType":"Ampio","glassReason":"Ossigena",'
    '"pairings":["Agnello","Ragù",""]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Filtri multipli', () {
    test('si combinano e si disattivano fino a "Libero"', () {
      var s = <WineStyle>{};
      for (final v in [WineStyle.dry, WineStyle.still, WineStyle.bold]) {
        s = toggleFilter(s, v);
      }
      expect(s, {WineStyle.dry, WineStyle.still, WineStyle.bold});
      for (final v in s.toList()) {
        s = toggleFilter(s, v);
      }
      expect(s, isEmpty);
    });

    test('esclusioni opposte del vino', () {
      final still = toggleFilter(
          {WineStyle.sparkling, WineStyle.champagne, WineStyle.dry},
          WineStyle.still);
      expect(still, {WineStyle.dry, WineStyle.still});
      expect(toggleFilter(still, WineStyle.champagne),
          {WineStyle.dry, WineStyle.champagne});
      expect(toggleFilter({WineStyle.dry}, WineStyle.sweet), {WineStyle.sweet});
      expect(toggleFilter({WineStyle.bold}, WineStyle.light), {WineStyle.light});
      expect(toggleFilter({WineStyle.sparkling}, WineStyle.champagne),
          {WineStyle.sparkling, WineStyle.champagne});
    });

    test('i colori del vino si combinano tutti', () {
      var s = <WineColor>{};
      for (final c in WineColor.values) {
        s = toggleFilter(s, c);
      }
      expect(s, WineColor.values.toSet());
    });

    test('esclusioni opposte della birra', () {
      expect(toggleFilter({BeerStyle.hoppy}, BeerStyle.lowBitter),
          {BeerStyle.lowBitter});
      expect(toggleFilter({BeerStyle.bold, BeerStyle.blonde}, BeerStyle.light),
          {BeerStyle.blonde, BeerStyle.light});
      expect(toggleFilter({BeerStyle.blonde}, BeerStyle.dark),
          {BeerStyle.blonde, BeerStyle.dark});
    });
  });

  group('Prompt', () {
    test('tag popolari e filtri multipli', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: '',
        drink: DrinkChoice.mix,
        tags: ['Aperitivo', 'Mare'],
        wineStyles: {
          WineStyle.bold,
          WineStyle.champagne,
          WineStyle.sparkling,
          WineStyle.dry
        },
        wineColors: {WineColor.rose, WineColor.white},
        beerPrefs: {
          BeerStyle.lowBitter,
          BeerStyle.amber,
          BeerStyle.blonde,
          BeerStyle.craft
        },
      );
      final p = _prompt(r);
      expect(p, contains('Tag culinari: Aperitivo, Mare'));
      expect(p, contains('basati sui tag'));
      expect(
          p,
          contains(
              'Stile del vino: frizzante o spumante o Champagne o Metodo Classico, secco, strutturato'));
      expect(p, contains('Colore del vino: bianco o rosato'));
      expect(p,
          contains('Stile e colore della birra: chiara o ambrata, artigianale, poco amara'));
      expect(p, isNot(contains('Tipo di birra')));
    });

    test('i filtri non pertinenti alla bevanda non compaiono', () {
      const r = PairingRequest(
          occasion: 'Cena',
          menu: 'm',
          drink: DrinkChoice.beer,
          wineStyles: {WineStyle.dry});
      expect(_prompt(r), isNot(contains('del vino')));
      expect(_prompt(r), contains('Stile e colore della birra: libero'));
    });

    test('la dispensa indica la categoria', () {
      const r = PairingRequest(
          occasion: 'Cena', menu: 'm', useCellar: true);
      final p = _prompt(r, const [
        Bottle(id: '1', name: 'Krug', category: BottleCategory.sparkling)
      ]);
      expect(p, contains('"category":"Spumante / Champagne"'));
    });
  });

  group('Storico retrocompatibile', () {
    test('filtri singoli della versione precedente', () {
      final r = PairingRequest.fromJson({
        'wineStyle': 'sparkling',
        'wineColor': 'any',
        'beerOrigin': 'industrial',
        'beerTypes': ['IPA'],
      });
      expect(r.wineStyles, {WineStyle.sparkling});
      expect(r.wineColors, isEmpty);
      expect(r.beerTypes, ['IPA', 'Industriale']);
      expect(r.tags, isEmpty);
      expect(PairingRequest.fromJson({'beerOrigin': 'craft'}).beerPrefs,
          {BeerStyle.craft});
    });

    test('roundtrip dei nuovi campi', () {
      const r = PairingRequest(
          occasion: 'o',
          menu: 'm',
          tags: ['Sushi'],
          wineColors: {WineColor.orange},
          beerPrefs: {BeerStyle.glutenFree});
      final back = PairingRequest.fromJson(
          jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect(back.tags, ['Sushi']);
      expect(back.wineColors, {WineColor.orange});
      expect(back.beerPrefs, {BeerStyle.glutenFree});
    });
  });

  group('Bottle', () {
    test('dati salvati dalla versione precedente', () {
      final list = Bottle.decodeList(
          '[{"id":"a","name":"Taurasi","type":"wine","denomination":"DOCG",'
          '"region":"Campania","quantity":3,"notes":"2018"},'
          '{"id":"b","name":"IPA","type":"beer"}]');
      expect(list.map((b) => b.category),
          [BottleCategory.wine, BottleCategory.beer]);
      expect(list.first.notes, '2018');
      expect(list.first.vintage, '');
      expect(list.first.quantity, 3);
      expect(list.first.details, isNull);
    });

    test('bollicine e scheda fanno roundtrip', () {
      final b = Bottle(
          id: '1',
          name: 'Franciacorta',
          category: BottleCategory.sparkling,
          vintage: '2019',
          details: BottleDetails.tryParse(jsonDecode(_detailsJson)));
      final back = Bottle.decodeList(Bottle.encodeList([b])).single;
      expect(back.category, BottleCategory.sparkling);
      expect(back.type, BeverageType.wine);
      expect(back.toJson()['type'], 'wine'); // leggibile dalle versioni vecchie
      expect(back.vintage, '2019');
      expect(back.details!.pairings, ['Agnello', 'Ragù']);
      expect(back.details!.glassReason, 'Ossigena');
    });

    test('una scheda corrotta non fa perdere la dispensa', () {
      final list = Bottle.decodeList(
          '[{"id":"a","name":"X","details":"boh"},'
          '{"id":"b","name":"Y","details":{"pairings":"pizza"}}]');
      expect(list.length, 2);
      expect(list.every((b) => b.details == null), isTrue);
    });
  });

  group('Gemini scheda', () {
    const bottle =
        Bottle(id: '1', name: 'Taurasi', category: BottleCategory.wine);

    test('describeBottle', () async {
      final d = await _gemini('```json\n$_detailsJson\n```')
          .describeBottle(bottle);
      expect(d.grapesOrIngredients, 'Aglianico');
      await expectLater(
          _gemini('{}').describeBottle(bottle), throwsA(isA<Exception>()));
    });

    test('la scansione compila dati e scheda in una sola chiamata', () async {
      var calls = 0;
      final draft = await _gemini(
              '{"name":"Krug","type":"sparkling","vintage":"2008","details":$_detailsJson}',
              onBody: (_) => calls++)
          .scanBottleLabel(Uint8List(1), 'image/jpeg');
      expect(calls, 1);
      expect(draft.category, BottleCategory.sparkling);
      expect(draft.vintage, '2008');
      expect(draft.details!.servingTemp, '18 °C');
    });
  });

  group('AppState', () {
    Future<AppState> state(GeminiSommelierProvider ai) async {
      SharedPreferences.setMockInitialValues({});
      final s = AppState(await StorageService.create(), aiFactory: (_) => ai);
      await s.upsertBottle(const Bottle(
          id: '1', name: 'Taurasi', category: BottleCategory.wine));
      return s;
    }

    test('la scheda generata viene salvata', () async {
      final s = await state(_gemini(_detailsJson));
      await s.generateDetails('1');
      expect(s.storage.loadCellar().single.details!.description, 'Rosso pieno');
    });

    test('non resuscita una bottiglia eliminata; Annulla la ripristina',
        () async {
      final s = await state(_gemini(_detailsJson));
      final b = s.cellar.single;
      final pending = s.generateDetails('1');
      await s.removeBottle('1');
      await pending;
      await s.setQuantity(b, 5);
      expect(s.cellar, isEmpty);
      await s.restoreBottle(b, 0);
      expect(s.cellar.single.name, 'Taurasi');
    });

    test('errore leggibile', () async {
      final s = await state(_gemini('niente'));
      await s.generateDetails('1');
      expect(s.describeError(s.cellar.single), contains('scheda'));
      expect(s.isDescribing(s.cellar.single), isFalse);
    });
  });

  group('Impostazioni', () {
    test('preset e migrazione dei modelli precedenti', () {
      expect(AppConstants.modelPresets.map((m) => m.id),
          ['gemini-helium', 'gemini-3.5-flash-lite', 'gemini-3.8-flash']);
      final s = AppSettings.fromJson(
          {'modelId': 'gemini-2.5-pro', 'customModelId': 'mio'});
      expect(s.modelId, 'gemini-helium');
      expect(s.effectiveModelId, 'mio');
      expect(AppSettings.fromJson({'modelId': 'gemini-3.8-flash'}).modelId,
          'gemini-3.8-flash');
    });
  });

  group('Testi', () {
    const result = PairingResult(summary: 'Ecco', courses: [
      PairingCourse(course: 'Antipasto', options: [
        PairingOption(
            beverageType: BottleCategory.wine,
            name: 'Fiano',
            identikit: 'Fresco',
            whyItWorks: 'Sapido',
            glassType: 'Tulipano',
            servingTemp: '8–10 °C'),
      ]),
    ]);

    test('lettura vocale', () {
      final t = speechForResult(result);
      expect(t, contains('8 a 10 gradi'));
      for (final part in ['Ecco', 'Fiano', 'Fresco', 'Sapido', 'Tulipano']) {
        expect(t, contains(part));
      }
    });

    test('riepilogo WhatsApp', () {
      final t = shareText(
          const PairingRequest(
              occasion: 'Cena', menu: '', tags: ['Mare']),
          result);
      expect(t, contains('*Fiano*'));
      expect(t, contains('8–10 °C'));
      expect(t, contains('Tulipano'));
      expect(t, contains('Sapido'));
      expect(t, contains('_Mare_'));
    });
  });

  group('TTS', () {
    const channel = MethodChannel('flutter_tts');
    final calls = <MethodCall>[];

    Future<void> complete() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .handlePlatformMessage(
            'flutter_tts',
            const StandardMethodCodec()
                .encodeMethodCall(const MethodCall('speak.onComplete')),
            (_) {});

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (c) async {
        calls.add(c);
        return 1;
      });
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    Iterable<MethodCall> named(String m) => calls.where((c) => c.method == m);

    test('italiano, stato di lettura e fine naturale', () async {
      final tts = TtsService();
      final done = tts.toggle('a', 'Ciao.');
      await pumpEventQueue();
      expect(tts.speakingId, 'a');
      expect(named('setLanguage').single.arguments, 'it-IT');
      await complete();
      expect(await done, isTrue);
      expect(tts.isSpeaking, isFalse);
    });

    test('toccare di nuovo ferma; un altro elemento sostituisce', () async {
      final tts = TtsService();
      final a = tts.toggle('a', 'Uno.');
      await pumpEventQueue();
      final b = tts.toggle('b', 'Due.');
      await pumpEventQueue();
      expect(tts.speakingId, 'b');
      await tts.toggle('b', 'Due.');
      await Future.wait([a, b]);
      expect(tts.isSpeaking, isFalse);
      expect(named('speak').length, 2);
    });

    test('i testi lunghi vengono letti a pezzi, stop interrompe la coda',
        () async {
      final tts = TtsService();
      final long = List.filled(100, 'Questa è una frase di prova.').join(' ');
      expect(splitForSpeech(long).every((p) => p.length <= 1000), isTrue);
      expect(splitForSpeech(long).join(' '), long);
      final done = tts.toggle('a', long);
      await pumpEventQueue();
      await complete();
      await pumpEventQueue();
      expect(named('speak').length, 2);
      await tts.stop();
      await done;
      expect(named('speak').length, 2);
    });

    test('iOS: sessione condivisa attivata', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final tts = TtsService();
      final done = tts.toggle('a', 'Ciao.');
      await pumpEventQueue();
      await complete();
      await done;
      expect(named('setSharedInstance').single.arguments, true);
    });

    test('iOS: playback, con ripiego solo se le opzioni sono rifiutate',
        () async {
      for (final (result, expectedCalls) in [(1, 1), (0, 2)]) {
        final attempts = <List<IosTextToSpeechAudioCategoryOptions>>[];
        await applyIosPlayback((o) async {
          attempts.add(o);
          return result;
        });
        expect(attempts.length, expectedCalls);
        expect(attempts.first,
            contains(IosTextToSpeechAudioCategoryOptions.defaultToSpeaker));
        expect(attempts.last,
            contains(IosTextToSpeechAudioCategoryOptions.mixWithOthers));
      }
    });
  });
}
