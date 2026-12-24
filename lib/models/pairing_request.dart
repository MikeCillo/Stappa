import '../core/constants.dart';
import 'bottle.dart';
import 'filters.dart';
import 'shelf.dart';

export 'filters.dart';

enum DrinkChoice {
  wine('Vino'),
  beer('Birra'),
  mix('Mix');

  final String label;
  const DrinkChoice(this.label);
}

/// Scorciatoie di prezzo: impostano l'intervallo (null = nessun limite).
enum PriceRange {
  supermarket('Supermercato (<10€)', null, 10),
  enoteca('Enoteca (10–25€)', 10, 25),
  special('Speciale (>25€)', 25, null);

  final String label;
  final int? min;
  final int? max;
  const PriceRange(this.label, this.min, this.max);
}

/// "25€", oppure "18,50€" se ci sono i centesimi.
String formatEur(double v) =>
    '${v == v.roundToDouble() ? v.round() : v.toStringAsFixed(2).replaceAll('.', ',')}€';

class PairingRequest {
  final String occasion;
  final String menu;
  /// Regioni, province o zone libere scelte; contano solo se il filtro è attivo.
  final List<String> zones;
  final DrinkChoice drink;

  /// Numero di bottiglie richieste; null = una per portata/momento (libero).
  final int? bottleCount;
  final bool filterByTerritory;
  final bool useCellar;

  /// Prezzo per bottiglia in €; null = nessun limite.
  final int? priceMin;
  final int? priceMax;

  /// Prezzo massimo esatto in € (chip o "Altro €"): prevale sulla fascia.
  final double? maxPriceEur;
  final int people;
  final String vintage; // annata o preferenza (testo libero)
  final Set<WineStyle> wineStyles;
  final Set<WineColor> wineColors;
  final Set<BeerStyle> beerPrefs;

  /// Tag culinari rapidi selezionati (Terra, Pizza, Sushi...).
  final List<String> tags;

  /// Stili birra salvati nello storico da versioni precedenti (Lager, IPA...).
  final List<String> beerTypes;
  /// Foto di scaffale/carta allegate (i file non vengono salvati).
  final int photoCount;

  /// Candidate a testo libero, come le salvavano le versioni precedenti.
  final List<String> candidates;

  /// Candidate inserite a mano ("Scegli tra queste").
  final List<ShelfItem> shelfItems;

  /// Gradazione massima in % vol; null = libera.
  final double? maxWineAbv;
  final double? maxBeerAbv;

  /// Nomi proposti in precedenza: da evitare quando si rigenera.
  final List<String> avoid;

  /// Modulo "Fine Pasto": tutti i campi seguenti contano solo se [afterDinner].
  final bool afterDinner;
  final Set<Dessert> desserts;
  final String dessertNote;
  final Set<AfterDinnerType> afterTypes;
  final Set<AfterDinnerStyle> afterStyles;
  final double? maxAfterDinnerAbv;
  final bool filterAfterTerritory;
  final List<String> afterZones;

  /// Contano solo se tra [afterTypes] ci sono le bollicine.
  final Set<BubbleColor> bubbleColors;
  final Set<BubbleStyle> bubbleStyles;
  final double? maxAfterDinnerPriceEur;

  /// "Scegli tra queste" del Fine Pasto: numero di foto (i file non vengono
  /// salvati), righe a testo libero dello storico e bottiglie inserite.
  final int afterDinnerShelfPhotos;
  final List<String> afterDinnerShelfText;
  final List<ShelfItem> afterShelfItems;

  const PairingRequest({
    required this.occasion,
    required this.menu,
    this.zones = const [],
    this.drink = DrinkChoice.wine,
    this.bottleCount,
    this.filterByTerritory = false,
    this.useCellar = false,
    this.priceMin,
    this.priceMax,
    this.maxPriceEur,
    this.people = 2,
    this.vintage = '',
    this.wineStyles = const {},
    this.wineColors = const {},
    this.beerPrefs = const {},
    this.tags = const [],
    this.beerTypes = const [],
    this.photoCount = 0,
    this.candidates = const [],
    this.shelfItems = const [],
    this.maxWineAbv,
    this.maxBeerAbv,
    this.avoid = const [],
    this.afterDinner = false,
    this.desserts = const {},
    this.dessertNote = '',
    this.afterTypes = const {},
    this.afterStyles = const {},
    this.maxAfterDinnerAbv,
    this.filterAfterTerritory = false,
    this.afterZones = const [],
    this.bubbleColors = const {},
    this.bubbleStyles = const {},
    this.maxAfterDinnerPriceEur,
    this.afterDinnerShelfPhotos = 0,
    this.afterDinnerShelfText = const [],
    this.afterShelfItems = const [],
  });

  /// Fine Pasto scelto come occasione: nessun pasto e nessun interruttore.
  bool get directAfterDinner =>
      afterDinner && occasion == AppConstants.afterDinnerOccasion;

  /// Tutte le righe delle due liste, nel formato inviato al sommelier.
  List<String> get mealCandidates =>
      [...candidates, ...shelfItems.map((e) => e.toPromptLine())];
  List<String> get afterCandidates => [
        ...afterDinnerShelfText,
        ...afterShelfItems.map((e) => e.toPromptLine()),
      ];

  /// Nessun pasto da abbinare: si chiede solo il fine pasto.
  bool get afterDinnerOnly =>
      afterDinner && menu.isEmpty && tags.isEmpty && !shelfMode;

  List<String> get activeAfterZones =>
      afterDinner && filterAfterTerritory ? afterZones : const [];

  /// Cosa si mangia a fine pasto, in parole; vuoto se non indicato.
  String get dessertText => [
        ...(desserts.toList()..sort((a, b) => a.index.compareTo(b.index)))
            .map((d) => directAfterDinner ? d.directPromptText : d.promptText),
        if (!desserts.contains(Dessert.none) && dessertNote.isNotEmpty)
          dessertNote,
      ].join(', ');

  /// Menù da ricordare con un preferito: testo, altrimenti tag o dessert.
  String get sessionMenu => menu.isNotEmpty
      ? menu
      : tags.isNotEmpty
          ? tags.join(', ')
          : afterDinner && !desserts.contains(Dessert.none)
              ? dessertText
              : '';

  bool get singleBottle => bottleCount == 1;

  /// Zone che vincolano davvero la scelta: nessuna se il filtro è spento.
  List<String> get activeZones => filterByTerritory ? zones : const [];

  /// Limite di gradazione che vale per questa categoria; null = libera.
  double? maxAbvFor(BottleCategory type) =>
      type == BottleCategory.beer ? maxBeerAbv : maxWineAbv;

  /// Si sceglie solo tra le bottiglie fornite (foto e/o elenco).
  bool get shelfMode => photoCount > 0 || mealCandidates.isNotEmpty;
  bool get afterShelfMode =>
      afterDinner &&
      (afterDinnerShelfPhotos > 0 || afterCandidates.isNotEmpty);

  bool get wantsBubbles =>
      afterDinner && afterTypes.contains(AfterDinnerType.bubbles);

  bool get hasPrice =>
      maxPriceEur != null || priceMin != null || priceMax != null;

  String get priceLabel {
    if (maxPriceEur != null) return 'Max ${formatEur(maxPriceEur!)}';
    if (priceMin != null && priceMax != null) return '$priceMin–$priceMax €';
    if (priceMax != null) return '< $priceMax €';
    if (priceMin != null) return '> $priceMin €';
    return '';
  }

  PairingRequest copyWith({List<String>? avoid}) => PairingRequest(
        occasion: occasion,
        menu: menu,
        zones: zones,
        drink: drink,
        bottleCount: bottleCount,
        filterByTerritory: filterByTerritory,
        useCellar: useCellar,
        priceMin: priceMin,
        priceMax: priceMax,
        maxPriceEur: maxPriceEur,
        people: people,
        vintage: vintage,
        wineStyles: wineStyles,
        wineColors: wineColors,
        beerPrefs: beerPrefs,
        tags: tags,
        beerTypes: beerTypes,
        photoCount: photoCount,
        candidates: candidates,
        shelfItems: shelfItems,
        maxWineAbv: maxWineAbv,
        maxBeerAbv: maxBeerAbv,
        avoid: avoid ?? this.avoid,
        afterDinner: afterDinner,
        desserts: desserts,
        dessertNote: dessertNote,
        afterTypes: afterTypes,
        afterStyles: afterStyles,
        maxAfterDinnerAbv: maxAfterDinnerAbv,
        filterAfterTerritory: filterAfterTerritory,
        afterZones: afterZones,
        bubbleColors: bubbleColors,
        bubbleStyles: bubbleStyles,
        maxAfterDinnerPriceEur: maxAfterDinnerPriceEur,
        afterDinnerShelfPhotos: afterDinnerShelfPhotos,
        afterDinnerShelfText: afterDinnerShelfText,
        afterShelfItems: afterShelfItems,
      );

  Map<String, dynamic> toJson() => {
        'occasion': occasion,
        'menu': menu,
        'zones': zones,
        'drink': drink.name,
        'bottleCount': bottleCount,
        'stayInTerritory': filterByTerritory, // chiave storica
        'useCellar': useCellar,
        'priceMin': priceMin,
        'priceMax': priceMax,
        'maxPriceEur': maxPriceEur,
        'people': people,
        'vintage': vintage,
        'wineStyles': wineStyles.map((e) => e.name).toList(),
        'wineColors': wineColors.map((e) => e.name).toList(),
        'beerPrefs': beerPrefs.map((e) => e.name).toList(),
        'tags': tags,
        'beerTypes': beerTypes,
        'photoCount': photoCount,
        'candidates': candidates,
        if (shelfItems.isNotEmpty)
          'shelfItems': shelfItems.map((e) => e.toJson()).toList(),
        'maxWineAbv': maxWineAbv,
        'maxBeerAbv': maxBeerAbv,
        if (afterDinner) ...{
          'afterDinner': true,
          'desserts': desserts.map((e) => e.name).toList(),
          'dessertNote': dessertNote,
          'afterTypes': afterTypes.map((e) => e.name).toList(),
          'afterStyles': afterStyles.map((e) => e.name).toList(),
          'maxAfterDinnerAbv': maxAfterDinnerAbv,
          'filterAfterTerritory': filterAfterTerritory,
          'afterZones': afterZones,
          'bubbleColors': bubbleColors.map((e) => e.name).toList(),
          'bubbleStyles': bubbleStyles.map((e) => e.name).toList(),
          'maxAfterDinnerPriceEur': maxAfterDinnerPriceEur,
          'afterDinnerShelfPhotos': afterDinnerShelfPhotos,
          'afterDinnerShelfText': afterDinnerShelfText,
          if (afterShelfItems.isNotEmpty)
            'afterShelfItems': afterShelfItems.map((e) => e.toJson()).toList(),
        },
      };

  factory PairingRequest.fromJson(Map<String, dynamic> j) {
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((e) => e.name == name).firstOrNull ?? fallback;
    int? asInt(Object? v) => v is num ? v.toInt() : null;
    List<String> strings(Object? v) =>
        v is List ? v.map((e) => e.toString()).toList() : <String>[];
    // Elenco, oppure il testo libero di una vecchia voce.
    List<String> lines(Object? v) =>
        v is String ? splitCandidates(v) : strings(v);
    List<ShelfItem> shelf(Object? v) =>
        v is List ? v.map(ShelfItem.fromJson).nonNulls.toList() : const [];
    // Lista nel formato attuale, altrimenti il vecchio valore singolo.
    Set<T> options<T extends Enum>(List<T> values, Object? list, Object? single) {
      final names = list is List ? strings(list) : ['$single'];
      return values.where((e) => names.contains(e.name)).toSet();
    }

    // Compatibilità con gli storici salvati dalla prima versione.
    int? count = asInt(j['bottleCount']);
    if (count != null) {
      count = count < 1 ? null : count.clamp(1, AppConstants.maxBottles);
    }
    if (count == null && j['singleBottle'] == true) count = 1;
    int? pMin = asInt(j['priceMin']);
    int? pMax = asInt(j['priceMax']);
    final legacy = PriceRange.values.where((e) => e.name == j['price']).firstOrNull;
    if (legacy != null && pMin == null && pMax == null) {
      pMin = legacy.min;
      pMax = legacy.max;
    }
    final beerPrefs = options(BeerStyle.values, j['beerPrefs'], null);
    if (j['beerOrigin'] == 'craft') beerPrefs.add(BeerStyle.craft);
    final beerTypes = strings(j['beerTypes']);
    if (j['beerOrigin'] == 'industrial') beerTypes.add('Industriale');

    // Le versioni precedenti avevano un solo territorio in forma di testo.
    final stay = j['stayInTerritory'] == true;
    final oldTerritory = (j['territory'] ?? '').toString().trim();
    final zones = j['zones'] is List
        ? strings(j['zones'])
        : [if (stay && oldTerritory.isNotEmpty) oldTerritory];
    double? asDouble(Object? v) => v is num ? v.toDouble() : null;

    return PairingRequest(
      occasion: (j['occasion'] ?? 'Libero').toString(),
      menu: (j['menu'] ?? '').toString(),
      zones: zones,
      drink: pick(DrinkChoice.values, j['drink'], DrinkChoice.wine),
      bottleCount: count,
      filterByTerritory: stay,
      useCellar: j['useCellar'] == true,
      priceMin: pMin,
      priceMax: pMax,
      maxPriceEur: asDouble(j['maxPriceEur']),
      people: asInt(j['people']) ?? 2,
      vintage: (j['vintage'] ?? '').toString(),
      wineStyles: options(WineStyle.values, j['wineStyles'], j['wineStyle']),
      wineColors: options(WineColor.values, j['wineColors'], j['wineColor']),
      beerPrefs: beerPrefs,
      tags: strings(j['tags']),
      beerTypes: beerTypes,
      photoCount: asInt(j['photoCount']) ?? (j['hasMenuPhoto'] == true ? 1 : 0),
      candidates: [...strings(j['candidates']), ...lines(j['shelfText'])],
      shelfItems: shelf(j['shelfItems']),
      maxWineAbv: asDouble(j['maxWineAbv']),
      maxBeerAbv: asDouble(j['maxBeerAbv']),
      afterDinner: j['afterDinner'] == true,
      desserts: options(Dessert.values, j['desserts'], null),
      dessertNote: (j['dessertNote'] ?? '').toString(),
      afterTypes: options(AfterDinnerType.values, j['afterTypes'], null),
      afterStyles: options(AfterDinnerStyle.values, j['afterStyles'], null),
      maxAfterDinnerAbv: asDouble(j['maxAfterDinnerAbv']),
      filterAfterTerritory: j['filterAfterTerritory'] == true,
      afterZones: strings(j['afterZones']),
      bubbleColors: options(BubbleColor.values, j['bubbleColors'], null),
      bubbleStyles: options(BubbleStyle.values, j['bubbleStyles'], null),
      maxAfterDinnerPriceEur: asDouble(j['maxAfterDinnerPriceEur']),
      afterDinnerShelfPhotos: asInt(j['afterDinnerShelfPhotos']) ?? 0,
      afterDinnerShelfText: lines(j['afterDinnerShelfText']),
      afterShelfItems: shelf(j['afterShelfItems']),
    );
  }
}
