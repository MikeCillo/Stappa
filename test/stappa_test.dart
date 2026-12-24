import 'package:flutter_test/flutter_test.dart';
import 'package:stappa/models/bottle.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/pairing_result.dart';
import 'package:stappa/services/ai_provider.dart';
import 'package:stappa/services/gemini_sommelier_provider.dart';

const _json = '''
{
  "summary": "Un percorso fresco e sapido.",
  "pairings": [
    {
      "course": "Antipasto · Pizzelle fritte",
      "beverageType": "wine",
      "name": "Pignoletto Frizzante DOC",
      "originOrStyle": "Colli Bolognesi, Emilia-Romagna",
      "fromCellar": false,
      "identikit": "i", "whyItWorks": "w", "glassType": "Calice a tulipano",
      "glassReason": "r", "servingTemp": "8–10 °C", "alternative": "Franciacorta"
    },
    { "course": "Birra", "beverageType": "beer", "name": "Saison", "fromCellar": true }
  ]
}''';

void main() {
  group('PairingResult.parse', () {
    test('JSON pulito', () {
      final r = PairingResult.parse(_json);
      expect(r.allOptions.length, 2);
      expect(r.allOptions.first.name, 'Pignoletto Frizzante DOC');
      expect(r.allOptions.elementAt(1).beverageType, BottleCategory.beer);
      expect(r.allOptions.elementAt(1).fromCellar, isTrue);
      expect(r.allOptions.elementAt(1).glassType, '');
    });

    test('recinzioni markdown e testo attorno', () {
      final r = PairingResult.parse('Ecco:\n```json\n$_json\n```');
      expect(r.summary, 'Un percorso fresco e sapido.');
      expect(r.allOptions.length, 2);
    });

    test('scarta elementi senza nome e fallisce se vuoto', () {
      final r = PairingResult.parse('{"pairings":[{"name":""},{"name":"X"},5]}');
      expect(r.allOptions.single.name, 'X');
      expect(() => PairingResult.parse('{"pairings":[]}'), throwsFormatException);
      expect(() => PairingResult.parse('non json'), throwsFormatException);
    });

    test('roundtrip toJson', () {
      final r = PairingResult.parse(_json);
      final saved = SavedPairing.decodeList(SavedPairing.encodeList([
        SavedPairing(
            id: '1',
            date: DateTime(2026, 1, 2),
            request: const PairingRequest(
                occasion: 'Cena', menu: 'm', bottleCount: 2, priceMax: 25, people: 4),
            result: r)
      ]));
      expect(saved.single.request.bottleCount, 2);
      expect(saved.single.request.priceMax, 25);
      expect(saved.single.request.people, 4);
      expect(saved.single.result.allOptions.length, 2);
    });
  });

  group('PairingRequest', () {
    test('compatibilità con storici della prima versione', () {
      final r = PairingRequest.fromJson({
        'occasion': 'Cena',
        'menu': 'm',
        'territory': 't',
        'singleBottle': true,
        'price': 'enoteca',
      });
      expect(r.bottleCount, 1);
      expect(r.singleBottle, isTrue);
      expect(r.priceMin, 10);
      expect(r.priceMax, 25);
      expect(r.people, 2);
    });
  });

  group('Dispensa', () {
    test('serializzazione e decode', () {
      final list = [
        const Bottle(
            id: 'a',
            name: 'Taurasi',
            category: BottleCategory.wine,
            denomination: 'DOCG',
            region: 'Campania',
            quantity: 2,
            notes: '2018'),
        const Bottle(id: 'b', name: 'IPA', category: BottleCategory.beer),
      ];
      final back = Bottle.decodeList(Bottle.encodeList(list));
      expect(back.length, 2);
      expect(back[0].quantity, 2);
      expect(back[0].notes, '2018');
      expect(back[1].type, BeverageType.beer);
    });

    test('dati corrotti non crashano', () {
      expect(Bottle.decodeList('{{'), isEmpty);
      expect(Bottle.decodeList(null), isEmpty);
    });
  });

  group('Prompt', () {
    test('include i nuovi filtri', () {
      const r = PairingRequest(
        occasion: 'Cena',
        menu: 'pizza',
        zones: ['Avellino, Campania (CAP 83100)'],
        filterByTerritory: true,
        drink: DrinkChoice.mix,
        bottleCount: 3,
        priceMin: 10,
        priceMax: 25,
        people: 6,
        vintage: '2019',
        wineStyles: {WineStyle.sparkling},
        beerPrefs: {BeerStyle.craft},
        beerTypes: ['IPA', 'Lager'],
      );
      final p = GeminiSommelierProvider.buildUserPrompt(r, const []);
      expect(p, contains('Numero di bottiglie: 3'));
      expect(p, contains('Persone: 6'));
      expect(p, contains('10–25 €'));
      expect(p, contains('frizzante o spumante'));
      expect(p, contains('IPA, Lager'));
      expect(p, contains('Annata: 2019'));
      expect(p, contains('CAP 83100'));
    });
  });

  group('Gemini', () {
    test('mappatura errori HTTP', () {
      expect(() => GeminiSommelierProvider.extractText(429, '{}'),
          throwsA(isA<AiException>()));
      expect(
          () => GeminiSommelierProvider.extractText(
              400, '{"error":{"message":"API key not valid"}}'),
          throwsA(predicate((e) => e is AiException && e.message.contains('non valida'))));
      expect(() => GeminiSommelierProvider.extractText(200, '{"candidates":[]}'),
          throwsA(predicate((e) => e is AiException && e.message.contains('vuota'))));
    });

    test('estrae il testo', () {
      const body = '{"candidates":[{"content":{"parts":[{"text":"ciao"}]}}]}';
      expect(GeminiSommelierProvider.extractText(200, body), 'ciao');
    });
  });
}
