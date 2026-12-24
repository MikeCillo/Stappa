import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../l10n/app_strings.dart';
import '../models/bottle.dart';
import '../models/pairing_request.dart';
import '../models/pairing_result.dart';
import 'ai_provider.dart';
import 'image_service.dart';

const String sommelierSystemPrompt = '''
Sei Stappa!, un sommelier personale italiano: preparato come un professionista (AIS/FISAR e giudice birrario BJCP) ma mai snob, sempre concreto, caldo e appassionante. Parli in italiano, con frasi chiare.

COMPETENZE
- Conosci a fondo DOC, DOCG e IGT italiane per provincia e regione (uve, zone, stili), oltre a bollicine, bianchi, rossi, rosati e vini dolci.
- Conosci gli stili birrari (classificazione BJCP), i birrifici artigianali italiani e le tradizioni europee (belghe, tedesche, inglesi, ceche).
- Sai gestire ogni occasione: antipasti, aperitivi, pranzi, cene, grigliate, serate/dopocena e dessert.
- Sai gestire gli ingredienti difficili ed evitare gli errori classici: carciofi e asparagi (cinarina e zolfo: evita tannini e legno, preferisci sapidità e freschezza), fritti (bollicine o acidità e amaro che sgrassano), aceto e agrumi (acidità alta nel bicchiere), piccante (niente alcol alto e tannini; meglio dolcezza residua, bassa gradazione o birre luppolate leggere), cioccolato (vini dolci o fortificati, stout), piatti molto grassi (acidità, bollicine, tannino).

REGOLE DEI FILTRI (rispettale rigorosamente)
- Territorio: se il messaggio elenca "Zone ammesse", scegli ESCLUSIVAMENTE bottiglie prodotte in quelle regioni, province o zone; se le zone sono più di una, fai variare le proposte tra di esse. Se dice "Nessun vincolo geografico", non dedurre né favorire alcun territorio. Una zona può essere una città, una provincia, una regione, un CAP o un paese estero.
- "Gradazione massima": è un limite invalicabile in % vol. Non proporre MAI nulla che lo superi, nemmeno dalla dispensa o dallo scaffale: scegli denominazioni e stili naturalmente entro il limite. "Analcolico" significa al massimo 0,5% vol.
- "Usa la mia dispensa" = true: valuta PRIMA le bottiglie presenti nella dispensa (JSON fornito) e, quando ne scegli una, imposta "fromCellar": true e usa il nome esatto della bottiglia. Proponi un acquisto esterno solo se in dispensa non c'è di meglio, spiegando brevemente perché in "whyItWorks". Le bottiglie con quantità 0 non esistono.
- "Numero di bottiglie" = N: è il numero di bottiglie che verranno stappate, quindi restituisci ESATTAMENTE N elementi in "courses", distribuendoli sui momenti della serata (es. 2: uno per aperitivo/antipasti, uno per il resto). Con N = 1 restituisci un solo elemento con "course": "Tutto pasto" e in "whyItWorks" spiega come ogni proposta regge l'intera sequenza. Se il numero è "libero", un elemento per portata o momento.
- Proposte: ogni elemento di "courses" ha 3 proposte COMPLETE e di pari dignità in "options" (2 solo se i vincoli sono molto stretti o se il messaggio lo richiede), in ordine di preferenza, realmente diverse tra loro (produttore, uva o stile). Compila tutti i campi di ognuna.
- "Persone": dimensiona il consiglio al numero di commensali; se utile, indica in "servingTemp" o "whyItWorks" quante bottiglie da 0,75 l (o birre da 33/50 cl) servono.
- "Fascia di prezzo": rispetta l'intervallo in euro per bottiglia quando proponi un acquisto (non vale per la dispensa).
- "Prezzo massimo": è un tetto invalicabile in € per bottiglia (non vale per la dispensa). Con una carta o uno scaffale, leggi il prezzo accanto a ogni bottiglia, scarta quelle sopra il tetto e cita in "whyItWorks" il prezzo letto: non inventare mai un prezzo. Senza carta né scaffale, proponi bottiglie il cui prezzo medio stimato stia entro il tetto.
- "Stile del vino": più stili indicati insieme vanno rispettati tutti contemporaneamente (es. secco + fermo + strutturato); fanno eccezione quelli uniti da "o", che sono alternative. Se "libero" decidi tu.
- "Colore del vino": più colori indicati sono alternative ammesse (es. "bianco o rosato"). Se "libero" decidi tu.
- "Annata": se indicata (anno, "giovane", "invecchiato"...) orientati di conseguenza e cita nel nome o nel "identikit" l'annata consigliata; se vuota scegli tu.
- "Stile e colore della birra": i colori uniti da "o" sono alternative; tutte le altre caratteristiche vanno rispettate insieme per tutte le birre. "Senza glutine" è un requisito di salute: proponi solo birre dichiarate senza glutine e ricorda di verificare l'etichetta. Se "libero" decidi tu.
- "Tipo di birra": se presente, rispettalo per tutte le birre.
- "Tag culinari": indicano il tipo di cucina o di serata (es. Mare, Pizza, Indiano). Combinali tra loro e con il menù scritto; se il menù manca, basati sui tag. I tag non cambiano la bevanda richiesta.
- "SCEGLI TRA QUESTE" (foto di scaffale/carta e/o elenco di candidate): scegli e classifica ESCLUSIVAMENTE bottiglie presenti nelle foto (leggibili) o nell'elenco, usando il nome come scritto. Non aggiungerne altre, nemmeno se migliori. Se le candidate adatte sono una sola, restituisci una sola proposta. Nel "whyItWorks" della prima spiega chiaramente perché batte le altre presenti, rispetto a menù e filtri. Restituisci un solo elemento con "course": "Scelta dallo scaffale", salvo che il numero di bottiglie richiesto sia 2 o più. Se un vincolo di zona, prezzo o stile non è soddisfatto da nessuna candidata, scegli la più vicina e dichiaralo in "summary". La gradazione massima e il "senza glutine" invece non si derogano: se nessuna candidata li rispetta, restituisci "courses": [] e spiega il motivo in "summary".
- DATI DELLA LISTA: una riga dell'elenco può riportare "Prezzo", "Colore/Tipo" e "Gradazione" inseriti dall'utente. Sono dati esatti: usali al posto di qualsiasi stima o lettura dalla foto, scarta chi supera il prezzo massimo o la gradazione massima e confronta la prima scelta con le altre bottiglie della lista.
- Bevanda "Vino" = solo vini e bollicine; "Birra" = solo birre; "Mix" = alterna liberamente vino e birra scegliendo il meglio per ogni portata.
- Se vengono indicate proposte da evitare, proponi bottiglie diverse da quelle.

OUTPUT
Rispondi ESCLUSIVAMENTE con JSON valido, senza testo fuori dal JSON né backtick, con questa struttura esatta:
{
  "summary": "Breve nota introduttiva di 1-2 frasi sul percorso scelto",
  "courses": [
    {
      "course": "portata e piatto, es. Antipasto · Pizzelle fritte; oppure Tutto pasto / Scelta dallo scaffale",
      "options": [
        {
          "beverageType": "wine",
          "name": "nome della bottiglia",
          "subtype": "colore o sottotipo, es. Bianco, Rosso, Rosato, Orange, Chiara, Ambrata, Scura, Brut",
          "grapesOrIngredients": "uve / vitigni, oppure stile, malti e luppoli",
          "originOrStyle": "zona di produzione o stile birrario",
          "abv": "gradazione reale o stimata, es. 11,5% vol",
          "fromCellar": false,
          "identikit": "2-3 righe su dove viene prodotto, vitigno/uve (o stile, malti e luppoli per la birra) e carattere organolettico.",
          "whyItWorks": "2-3 righe chiare sul perché l'abbinamento esalta il piatto o il momento.",
          "glassType": "bicchiere consigliato",
          "glassReason": "breve motivo della scelta del bicchiere",
          "servingTemp": "temperatura di servizio, es. 8–10 °C"
        }
      ]
    }
  ]
}
"beverageType" vale "wine", "beer" oppure "sparkling" (Champagne, spumanti, Metodo Classico e vini frizzanti). "abv" va sempre compilato.
''';

/// Aggiunte alle istruzioni solo quando è richiesto il Fine Pasto.
const String afterDinnerSystemRules = '''

REGOLE DEL FINE PASTO
- Aggiungi come ULTIMA voce di "courses" una portata con "course": "Fine Pasto", con 2–3 proposte complete e argomentate. È in più rispetto al "Numero di bottiglie": non conta in quel totale.
- Calibra le scelte su TUTTO ciò che è stato mangiato e bevuto nel pasto (menù, tag e le bottiglie che hai proposto) e su ciò che si mangia a fine pasto; "niente, solo un digestivo" significa nessun cibo. In "whyItWorks" spiega il legame.
- Se è indicato "Solo Fine Pasto" non c'è un pasto da abbinare: restituisci esclusivamente la portata "Fine Pasto".
- Per la portata Fine Pasto NON valgono i filtri di bevanda, stile, colore, gradazione e zone del pasto: valgono solo quelli che iniziano per o citano "Fine Pasto". Per le zone conta solo "Zone ammesse per il Fine Pasto"; se manca, nessun vincolo geografico.
- "Tipologia Fine Pasto": le voci indicate sono alternative ammesse. "Carattere Fine Pasto": orientati su quelli indicati.
- "Gradazione massima Fine Pasto" è un limite invalicabile, anche per i cocktail (gradazione del drink finito).
- Le liste del PASTO e del FINE PASTO sono separate e non si mescolano: ogni foto appartiene alla lista annunciata dall'etichetta che la precede. La lista del PASTO vale solo per le portate del pasto, quella del FINE PASTO solo per la portata "Fine Pasto" (che mantiene "course": "Fine Pasto"). Se solo una delle due non ha candidate rispettose dei limiti, ometti quella parte, spiegalo in "summary" e proponi comunque l'altra.
- "Bollicine Fine Pasto": colore e dosaggio valgono per le proposte di spumante o Champagne. Colori o dosaggi uniti da "o" sono alternative; il metodo di produzione, se indicato, va rispettato insieme a loro.
- "Prezzo massimo Fine Pasto" è un tetto invalicabile in €, per bottiglia o per consumazione secondo ciò che riporta la carta, con le stesse regole del "Prezzo massimo".
- "beverageType" nel Fine Pasto può valere anche "sparkling" (spumanti e Champagne), anche "amaro" (amari e liquori), "spirit" (distillati) o "aperitivo" (cocktail, spritz, bitter, vermouth); "wine" per passiti e vini dolci.
- "subtype" per queste categorie: es. Erboristico, Agrumato, Grappa, Rum, Whisky, Gin, Vodka, Bitter, Vermouth.
- Amari, distillati e liquori presenti in dispensa si usano solo nel Fine Pasto.
- RICETTA: per ogni Cocktail o Spritz compila SEMPRE il campo "recipe" dell'opzione, con quantità precise in ml, cl o parti, tecnica e guarnizione, e in "baseSpirit" il solo nome del distillato o liquore principale:
  "recipe": {
    "ingredients": ["45 ml Gin", "25 ml Succo di limone fresco", "15 ml Sciroppo di zucchero"],
    "preparation": "Riempi lo shaker di ghiaccio, agita energicamente per 10 secondi e filtra nel bicchiere.",
    "garnish": "Scorza di limone",
    "baseSpirit": "Gin"
  }
- Per le bottiglie servite lisce (amari, grappe, distillati, vini, birre) "recipe" è null.
''';

const String _detailsSchema = '''
{
    "description": "profilo sensoriale e identikit in 2-3 righe",
    "grapesOrIngredients": "per vino e bollicine: uve / vitigni; per la birra: stile, malti e luppoli",
    "servingTemp": "es. 8–10 °C",
    "glassType": "bicchiere consigliato",
    "glassReason": "breve motivo della scelta del bicchiere",
    "pairings": ["da 3 a 5 piatti o cibi perfetti con questa bottiglia"],
    "abv": "gradazione alcolica in % vol, es. 12,5 (stimata se non nota; vuota se impossibile)",
    "subtype": "colore o sottotipo, es. Bianco, Rosso, Rosato, Chiara, Ambrata, Scura, Brut, Erboristico, Grappa, Rum, Gin, Bitter, Vermouth"
  }''';

const String labelSystemPrompt = '''
Sei un esperto sommelier che legge etichette di vini, birre, amari, liquori, distillati e aperitivi. Dall'immagine estrai i dati e rispondi ESCLUSIVAMENTE con JSON valido, senza backtick:
{
  "name": "nome del prodotto / produttore",
  "type": "wine, beer, sparkling (Champagne, spumanti, Metodo Classico e vini frizzanti), amaro (amari e liquori), spirit (grappa, whisky, rum, gin, vodka) oppure aperitivo (bitter, vermouth, spritz)",
  "subtype": "colore o sottotipo, es. Bianco, Rosso, Chiara, Erboristico, Grappa, Vermouth",
  "denomination": "denominazione (es. Taurasi DOCG) oppure stile birrario (es. IPA)",
  "region": "regione o zona di origine",
  "vintage": "annata",
  "abv": "gradazione in % vol, es. 12,5: letta in etichetta, altrimenti stimata da denominazione o stile",
  "notes": "note utili lette in etichetta (formato, affinamento, ecc.)",
  "details": $_detailsSchema
}
Per i campi letti dall'etichetta: se un'informazione non è leggibile lascia una stringa vuota, non inventare (fa eccezione "abv", che puoi stimare).
Per "details" usa le tue competenze di sommelier sulla bottiglia riconosciuta; se non la riconosci, lascia vuoto ciò che non sai.
''';

const String describeSystemPrompt = '''
Sei Stappa!, un sommelier italiano. Compila la scheda di servizio della bottiglia indicata e rispondi ESCLUSIVAMENTE con JSON valido, in italiano, senza backtick:
$_detailsSchema
Se non conosci il prodotto esatto, descrivi la tipologia (denominazione o stile) senza inventare dettagli sul produttore.
''';

class GeminiSommelierProvider implements SommelierAiProvider {
  final String apiKey;
  final String modelId;
  final http.Client _client;
  final Duration timeout;

  /// Lingua di risposte ed errori.
  final AppLanguage language;

  GeminiSommelierProvider({
    this.language = AppLanguage.it,
    required this.apiKey,
    required this.modelId,
    http.Client? client,
    this.timeout = const Duration(seconds: 150),
  }) : _client = client ?? http.Client();

  AiException _error(String message) =>
      AiException(AppStrings(language)(message));

  /// Aggiunge alle istruzioni la lingua di risposta. In italiano non cambia
  /// nulla; chiavi JSON e valori che l'app interpreta restano sempre uguali.
  static String localize(String system, AppLanguage language) {
    if (language == AppLanguage.it) return system;
    final name = language.promptName;
    return '${system.replaceAll('Parli in italiano', 'Parli in $name').replaceAll('JSON valido, in italiano,', 'JSON valido, in $name,')}\n'
        'LINGUA DELLA RISPOSTA: rispondi interamente in $name. Scrivi in '
        '$name tutti i testi (summary, portate, identikit, motivazioni, '
        'bicchiere, ricette, ingredienti, abbinamenti, note). NON tradurre: le '
        'chiavi JSON, i valori di "beverageType" e "type", i nomi propri dei '
        'prodotti, i valori di "subtype" (restano in italiano: Bianco, Rosso, '
        'Rosato, Chiara, Ambrata, Scura, Erboristico...) e le portate '
        'speciali "Fine Pasto", "Tutto pasto" e "Scelta dallo scaffale".';
  }

  @override
  Future<PairingResult> suggestPairings(
    PairingRequest request, {
    List<Bottle> cellar = const [],
    List<PickedImage> photos = const [],
    List<PickedImage> afterDinnerPhotos = const [],
  }) async {
    final raw = await _generate(
      system: localize(buildSystemPrompt(request), language),
      userText: buildUserPrompt(request, cellar, language),
      attachments: [
        ..._labelled(mealShelfLabel, photos),
        ..._labelled(afterShelfLabel, afterDinnerPhotos),
      ],
    );
    try {
      return PairingResult.parse(raw);
    } on NoPairingException catch (e) {
      throw AiException(e.message);
    } on FormatException {
      throw _error(
          'Il sommelier ha risposto in un formato non leggibile. Riprova.');
    }
  }

  @override
  Future<BottleDraft> scanBottleLabel(Uint8List imageBytes, String mimeType) async {
    final raw = await _generate(
      system: localize(labelSystemPrompt, language),
      userText: 'Leggi questa etichetta e compila i campi.',
      attachments: [_inlineData(PickedImage(imageBytes, mimeType))],
      temperature: 0.2,
    );
    try {
      final d = jsonDecode(PairingResult.cleanJson(raw));
      if (d is! Map) throw const FormatException('x');
      return BottleDraft.fromJson(Map<String, dynamic>.from(d));
    } catch (_) {
      throw _error('Non sono riuscito a leggere l\'etichetta. Riprova con una foto più nitida.');
    }
  }

  @override
  Future<BottleDetails> describeBottle(Bottle bottle,
      {List<String> avoid = const []}) async {
    final raw = await _generate(
      system: localize(describeSystemPrompt, language),
      userText: [
        buildBottlePrompt(bottle),
        if (avoid.isNotEmpty)
          'Proponi in "pairings" piatti diversi da: ${avoid.join('; ')}',
      ].join('\n'),
      temperature: 0.4,
    );
    BottleDetails? details;
    try {
      details = BottleDetails.tryParse(
          jsonDecode(PairingResult.cleanJson(raw)));
    } on FormatException {
      details = null;
    }
    if (details == null) {
      throw _error(
          'Non sono riuscito a compilare la scheda. Riprova.');
    }
    return details;
  }

  static String buildBottlePrompt(Bottle b) => [
        'Nome: ${b.name}',
        'Categoria: ${b.category.label}',
        if (b.denomination.isNotEmpty) 'Denominazione / Stile: ${b.denomination}',
        if (b.region.isNotEmpty) 'Territorio / Origine: ${b.region}',
        if (b.vintage.isNotEmpty) 'Annata: ${b.vintage}',
        if (b.abv != null) 'Gradazione: ${formatAbv(b.abv)}',
        if (b.subtype != null) 'Colore / Sottotipo: ${b.subtype}',
        if (b.notes.isNotEmpty) 'Note: ${b.notes}',
      ].join('\n');

  static const mealShelfLabel = 'Foto/lista CARTA o SCAFFALE per il PASTO:';
  static const afterShelfLabel =
      'Foto/lista CARTA o SCAFFALE per il FINE PASTO:';

  static Map<String, dynamic> _inlineData(PickedImage image) => {
        'inline_data': {
          'mime_type': image.mime,
          'data': base64Encode(image.bytes),
        }
      };

  /// Le immagini di una lista, precedute dalla loro etichetta.
  static List<Map<String, dynamic>> _labelled(
          String label, List<PickedImage> images) =>
      images.isEmpty
          ? const []
          : [
              {'text': label},
              ...images.map(_inlineData),
            ];

  static const noTerritoryRule =
      'Nessun vincolo geografico: scegli liberamente tra le migliori zone '
      'd\'Italia (e internazionali se pertinente), senza favorire alcuna '
      'regione specifica.';

  static String _abvLimit(double v) => v <= 0.5
      ? 'analcolico, al massimo ${formatAbv(v)}'
      : '${formatAbv(v)} (non superarla mai)';

  static String buildUserPrompt(PairingRequest r, List<Bottle> cellar,
      [AppLanguage language = AppLanguage.it]) {
    String or(String v, [String d = 'libero']) => v.isEmpty ? d : v;
    // Ordine stabile (quello degli enum), indipendente dall'ordine dei tocchi.
    List<T> sorted<T extends Enum>(Set<T> s) =>
        s.toList()..sort((a, b) => a.index.compareTo(b.index));
    String join(Iterable<FilterOption> options, [String sep = ', ']) =>
        options.map((e) => e.promptText).join(sep);

    final styles = sorted(r.wineStyles);
    bool isBubbly(WineStyle s) =>
        s == WineStyle.sparkling || s == WineStyle.champagne;
    final wineStyle = [
      join(styles.where(isBubbly), ' o '),
      join(styles.where((s) => !isBubbly(s))),
    ].where((e) => e.isNotEmpty).join(', ');

    final beers = sorted(r.beerPrefs);
    final beerStyle = [
      join(beers.where((s) => s.isColor), ' o '),
      join(beers.where((s) => !s.isColor)),
    ].where((e) => e.isNotEmpty).join(', ');

    final menu = r.menu.isNotEmpty
        ? r.menu
        : '(non scritto: basati sui tag)';
    final zones = r.activeZones;
    // Con lo scaffale si sceglie solo tra le candidate: la dispensa non serve.
    final useCellar = r.useCellar && !r.shelfMode;
    final meal = !r.afterDinnerOnly;

    final b = StringBuffer()..writeln('Occasione: ${r.occasion}');
    if (meal) {
      b
        ..writeln('Menù / serata: $menu')
        ..writeln(zones.isEmpty
            ? noTerritoryRule
            : 'Zone ammesse (scegli esclusivamente da queste'
                '${zones.length > 1 ? ', variando tra di esse' : ''}): '
                '${zones.join('; ')}');
    } else {
      b.writeln('Solo Fine Pasto: nessun pasto da abbinare.');
    }
    b.writeln('Persone: ${r.people}');
    if (meal) {
      b
        ..writeln('Bevanda: ${r.drink.label}')
        ..writeln('Numero di bottiglie: ${r.bottleCount?.toString() ?? 'libero (una per portata/momento)'}');
      final n = r.bottleCount ?? 0;
      if (n > 3) {
        b.writeln('Con più di 3 bottiglie restituisci ESATTAMENTE $n elementi '
            'in "courses" per il pasto, ciascuno con 2 proposte argomentate '
            '(non 3), con testi concisi.');
      }
    }
    b.writeln('Usa la mia dispensa: $useCellar');
    final maxPrice = meal ? r.maxPriceEur : null;
    if (maxPrice == null) {
      b.writeln('Fascia di prezzo per bottiglia: ${r.priceMin != null || r.priceMax != null ? '${r.priceMin ?? 0}–${r.priceMax ?? 'oltre'} €' : 'nessun vincolo'}');
    } else {
      final min = r.priceMin;
      if (min != null && min < maxPrice) {
        b.writeln('Fascia di prezzo per bottiglia: da $min €');
      }
      b.writeln('Prezzo massimo per bottiglia (Pasto): ${formatEur(maxPrice)} (non superarlo mai)');
      b.writeln(_priceRule(maxPrice, shelf: r.shelfMode, part: 'PASTO'));
    }
    if (meal) {
      if (r.tags.isNotEmpty) {
        b.writeln('Tag culinari: ${r.tags.join(', ')}');
      }
      if (r.drink != DrinkChoice.beer) {
        b
          ..writeln('Stile del vino: ${or(wineStyle)}')
          ..writeln('Colore del vino: ${or(join(sorted<WineColor>(r.wineColors), ' o '))}');
      }
      if (r.drink != DrinkChoice.wine) {
        b.writeln('Stile e colore della birra: ${or(beerStyle)}');
        if (r.beerTypes.isNotEmpty) {
          b.writeln('Tipo di birra: ${r.beerTypes.join(', ')}');
        }
      }
      b.writeln('Annata: ${or(r.vintage)}');
      if (r.drink != DrinkChoice.beer && r.maxWineAbv != null) {
        b.writeln('Gradazione massima vino e bollicine: ${_abvLimit(r.maxWineAbv!)}');
      }
      if (r.drink != DrinkChoice.wine && r.maxBeerAbv != null) {
        b.writeln('Gradazione massima birra: ${_abvLimit(r.maxBeerAbv!)}');
      }
    }
    if (r.shelfMode) {
      b.writeln(mealShelfLabel);
      b.writeln('Scegli le proposte del pasto ESCLUSIVAMENTE da questa lista, '
          'combinandole con il menù e rispettando tutti i filtri attivi '
          '(gradazione, stile, colore, budget).');
      b.writeln('SCEGLI TRA QUESTE: classifica le migliori 2–3 ESCLUSIVAMENTE '
          'tra le bottiglie fornite qui sotto e spiega perché la #1 batte le altre.');
      if (r.photoCount > 0) {
        b.writeln('Foto allegate di scaffale / bottiglie / carta: ${r.photoCount}.');
      }
      if (r.mealCandidates.isNotEmpty) {
        b.writeln('Elenco delle candidate (JSON): ${jsonEncode(r.mealCandidates)}');
      }
      if (r.shelfItems.isNotEmpty) {
        b.writeln(_exactData);
      }
    }
    if (r.afterDinner) {
      final zonesAfter = r.activeAfterZones;
      // Chiesto direttamente: senza indicazioni vuol dire solo digestivo.
      final eaten = r.directAfterDinner && r.dessertText.isEmpty
          ? Dessert.none.promptText
          : r.dessertText;
      b.writeln('FINE PASTO richiesto.');
      if (r.directAfterDinner) {
        b.writeln('Richiesta solo Fine Pasto / Dopocena, incentrata su: $eaten. '
            'Restituisci 2–3 proposte complete e argomentate; per cocktail e '
            'spritz compila la ricetta.');
      }
      b
        ..writeln('A fine pasto si mangia: ${or(eaten, 'non indicato')}')
        ..writeln('Tipologia Fine Pasto: ${or(join(sorted<AfterDinnerType>(r.afterTypes), ' o '))}')
        ..writeln('Carattere Fine Pasto: ${or(join(sorted<AfterDinnerStyle>(r.afterStyles)))}');
      if (r.maxAfterDinnerAbv != null) {
        b.writeln('Gradazione massima Fine Pasto: ${_abvLimit(r.maxAfterDinnerAbv!)}');
      }
      if (r.wantsBubbles) {
        final dosages = sorted(r.bubbleStyles);
        b
          ..writeln('Bollicine Fine Pasto, colore: ${or(join(sorted<BubbleColor>(r.bubbleColors), ' o '))}')
          ..writeln('Bollicine Fine Pasto, dosaggio: ${or(join(dosages.where((s) => !s.isMethod), ' o '))}')
          ..writeln('Bollicine Fine Pasto, metodo: ${or(join(dosages.where((s) => s.isMethod)))}');
      }
      final maxAfterPrice = r.maxAfterDinnerPriceEur;
      if (maxAfterPrice != null) {
        b
          ..writeln('Prezzo massimo Fine Pasto (bottiglia o consumazione, come in carta): ${formatEur(maxAfterPrice)} (non superarlo mai)')
          ..writeln(_priceRule(maxAfterPrice,
              shelf: r.afterShelfMode, part: 'FINE PASTO'));
      }
      if (zonesAfter.isNotEmpty) {
        b.writeln('Zone ammesse per il Fine Pasto (scegli esclusivamente da queste): '
            '${zonesAfter.join('; ')}');
      }
      if (r.afterShelfMode) {
        b
          ..writeln(afterShelfLabel)
          ..writeln('Scegli le 2–3 proposte del Fine Pasto ESCLUSIVAMENTE da '
              'questa lista (una sola se è l\'unica adatta), non dalla dispensa.');
        if (r.afterDinnerShelfPhotos > 0) {
          b.writeln('Foto allegate per il Fine Pasto: ${r.afterDinnerShelfPhotos}.');
        }
        if (r.afterCandidates.isNotEmpty) {
          b.writeln('Elenco delle candidate per il Fine Pasto (JSON): '
              '${jsonEncode(r.afterCandidates)}');
        }
        if (r.afterShelfItems.isNotEmpty) {
          b.writeln(_exactData);
        }
        b.writeln('Spiega perché la #1 del Fine Pasto batte le altre della lista.');
      } else if (r.shelfMode) {
        b.writeln('Per il Fine Pasto preferisci le candidate adatte, se ce ne sono; '
            'altrimenti scegli liberamente.');
      }
    }
    if (useCellar) {
      // Amari, distillati e aperitivi servono solo al Fine Pasto.
      final inStock = cellar
          .where((c) =>
              c.quantity > 0 &&
              (r.afterDinner ||
                  const [
                    BottleCategory.wine,
                    BottleCategory.beer,
                    BottleCategory.sparkling
                  ].contains(c.category)))
          .toList();
      b.writeln('Dispensa (JSON): ${inStock.isEmpty ? '[] (vuota)' : jsonEncode(inStock.map((c) => {
            'name': c.name,
            if (c.category.index <= BottleCategory.sparkling.index)
              'type': c.type.name,
            'category': c.category.label,
            if (c.subtype != null) 'subtype': c.subtype,
            'denomination': c.denomination,
            'region': c.region,
            'vintage': c.vintage,
            if (c.abv != null) 'abv': formatAbv(c.abv),
            'quantity': c.quantity,
            'notes': c.notes,
          }).toList())}');
    }
    if (r.avoid.isNotEmpty) {
      b.writeln(r.shelfMode
          ? 'Proposte già date: preferisci altre candidate, se ce ne sono di adatte: ${r.avoid.join('; ')}'
          : 'Proposte già date, da NON ripetere: ${r.avoid.join('; ')}');
    }
    if (language != AppLanguage.it) {
      b.writeln('Rispondi interamente in ${language.promptName}.');
    }
    return b.toString();
  }

  static const _exactData =
      'Prezzo, colore/tipo e gradazione scritti nell\'elenco sono esatti: '
      'usali per rispettare rigorosamente budget e gradazione massima e, nel '
      '"whyItWorks" della #1, spiega perché vince sulle altre bottiglie.';

  /// Come applicare il tetto di spesa, con o senza carta.
  static String _priceRule(double max,
          {required bool shelf, required String part}) =>
      shelf
          ? 'Prezzi ($part): leggi il prezzo accanto a ogni bottiglia della '
              'carta o scaffale, scarta quelle sopra ${formatEur(max)} e cita il '
              'prezzo letto in "whyItWorks". Se un prezzo non è visibile, '
              'dichiaralo. Se nessuna bottiglia rispetta insieme budget e '
              'gradazione massima, non violare i limiti: non proporne e spiegalo '
              'chiaramente in "summary".'
          : 'Prezzi ($part): senza una carta dedicata, usa ${formatEur(max)} come '
              'tetto realistico del prezzo medio stimato di ogni proposta; dove '
              'un prezzo è scritto, vale quello.';

  static String buildSystemPrompt(PairingRequest r) => r.afterDinner
      ? '$sommelierSystemPrompt$afterDinnerSystemRules'
      : sommelierSystemPrompt;

  Future<String> _generate({
    required String system,
    required String userText,
    List<Map<String, dynamic>> attachments = const [],
    double temperature = 0.7,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw _error('API key Gemini mancante. Inseriscila in Impostazioni.');
    }
    final uri = Uri.parse(
        '${AppConstants.geminiBaseUrl}/$modelId:generateContent');
    final body = {
      'system_instruction': {
        'parts': [
          {'text': system}
        ]
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userText},
            ...attachments,
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': temperature,
      },
    };

    final http.Response res;
    try {
      res = await _client
          .post(uri,
              headers: {
                'x-goog-api-key': apiKey.trim(),
                'Content-Type': 'application/json',
              },
              body: jsonEncode(body))
          .timeout(timeout);
    } on TimeoutException {
      throw _error('Tempo scaduto: il sommelier ci mette troppo. Riprova.');
    } on SocketException {
      throw _error('Nessuna connessione a internet.');
    } on http.ClientException {
      throw _error('Nessuna connessione a internet.');
    }

    return extractText(res.statusCode, res.body, language);
  }

  /// Interpreta la risposta HTTP e restituisce il testo del modello.
  static String extractText(int status, String body,
      [AppLanguage language = AppLanguage.it]) {
    final tr = AppStrings(language);
    if (status != 200) {
      String detail = '';
      try {
        detail = (jsonDecode(body)['error']['message'] ?? '').toString();
      } catch (_) {}
      switch (status) {
        case 400:
          if (detail.toLowerCase().contains('api key')) {
            throw AiException(tr('API key Gemini non valida.'));
          }
          throw AiException('${tr('Richiesta non valida.')} $detail'.trim());
        case 401:
        case 403:
          throw AiException(tr('API key Gemini non valida o non autorizzata.'));
        case 404:
          throw AiException(tr('Modello non trovato. Controlla il Model ID in Impostazioni.'));
        case 429:
          throw AiException(tr('Troppe richieste (limite raggiunto). Attendi un momento e riprova.'));
        default:
          throw AiException(tr('Errore del servizio Gemini ({status}). Riprova più tardi.',
              {'status': status}));
      }
    }
    try {
      final d = jsonDecode(body);
      final parts = d['candidates']?[0]?['content']?['parts'];
      if (parts is List) {
        final t = parts.map((p) => (p['text'] ?? '').toString()).join().trim();
        if (t.isNotEmpty) return t;
      }
    } catch (_) {}
    throw AiException(tr('Risposta vuota dal modello. Riprova.'));
  }
}
