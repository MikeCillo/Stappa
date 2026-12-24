import '../l10n/app_strings.dart';
import '../services/image_service.dart';
import 'bottle.dart' show abvNumber, formatAbv;
import 'pairing_request.dart' show formatEur;

/// Divide un elenco scritto a testo libero (vecchie voci dello Storico). Le
/// virgole decimali ("9,50€") restano.
List<String> splitCandidates(String text) => text
    .split(RegExp(r'[\n;]|,(?!\d)|(?<!\d),'))
    .map((e) => e.trim().replaceAll(RegExp(r'\.$'), ''))
    .where((e) => e.isNotEmpty)
    .toList();

/// "9,50" o "9.50"; null se vuoto o non è un numero.
double? _number(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Bottiglia di carta o scaffale inserita a mano; solo il nome è obbligatorio.
class ShelfItem {
  final String name;
  final double? priceEur;
  final String? colorOrType;
  final double? abv;

  const ShelfItem({
    required this.name,
    this.priceEur,
    this.colorOrType,
    this.abv,
  });

  static const mealTypes = [
    'Bianco', 'Rosso', 'Rosato', 'Bollicine', 'Chiara', 'Ambrata', 'Scura',
  ];
  static const afterTypes = [
    'Amaro', 'Bollicine', 'Distillato', 'Liquore', 'Passito', 'Spritz',
    'Bianco', 'Rosato',
  ];

  bool get isBeer => const ['Chiara', 'Ambrata', 'Scura'].contains(colorOrType);

  /// "9,50 €" · "Bianco" · "12,5°", solo per i dati compilati.
  List<String> get badges => [
        if (priceEur != null) formatEur(priceEur!).replaceAll('€', ' €'),
        ?colorOrType,
        if (abv != null) '${abvNumber(abv!)}°',
      ];

  /// Riga per il sommelier, con i soli dati noti.
  String toPromptLine() => [
        name.replaceAll(RegExp(r'\s+'), ' ').trim(),
        if (priceEur != null) 'Prezzo: ${formatEur(priceEur!)}',
        if (colorOrType != null) 'Colore/Tipo: $colorOrType',
        if (abv != null) 'Gradazione: ${formatAbv(abv)}',
      ].join(' · ');

  Map<String, dynamic> toJson() => {
        'name': name,
        'priceEur': ?priceEur,
        'colorOrType': ?colorOrType,
        'abv': ?abv,
      };

  /// null se la voce salvata non è leggibile.
  static ShelfItem? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = '${j['name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    double? num_(Object? v) => v is num ? v.toDouble() : null;
    final type = j['colorOrType'];
    return ShelfItem(
      name: name,
      priceEur: num_(j['priceEur']),
      colorOrType: type is String && type.isNotEmpty ? type : null,
      abv: num_(j['abv']),
    );
  }
}

/// Lista momentanea "Scegli tra queste": vive solo in memoria, mai in dispensa.
class ShelfDraft {
  static const maxPhotos = 3;

  final List<PickedImage> photos = [];
  final List<ShelfItem> items = [];

  /// Campi del modulo non ancora aggiunti alla lista.
  String pendingName = '';
  String pendingPrice = '';
  String pendingAbv = '';
  String? pendingType;

  /// Indice della voce in modifica; null = se ne sta aggiungendo una.
  int? editing;

  /// La bottiglia descritta dal modulo; null finché manca il nome.
  ShelfItem? get pendingItem {
    final name = pendingName.trim();
    if (name.isEmpty) return null;
    final price = _number(pendingPrice);
    return ShelfItem(
      name: name,
      priceEur: price != null && price > 0 ? price : null,
      colorOrType: pendingType,
      abv: _number(pendingAbv),
    );
  }

  /// La lista come verrà inviata, compreso ciò che è ancora nel modulo.
  List<ShelfItem> get entries {
    final item = pendingItem;
    final list = [...items];
    if (item == null) return list;
    final i = editing;
    i == null ? list.add(item) : list[i] = item;
    return list;
  }

  bool get isEmpty => photos.isEmpty && entries.isEmpty;

  /// Porta nella lista ciò che è nel modulo. Una modifica rimasta senza nome
  /// viene abbandonata e la voce resta com'era.
  void commitPending() {
    if (pendingItem == null && editing == null) return;
    final list = entries;
    items
      ..clear()
      ..addAll(list);
    resetPending();
  }

  void edit(int i) {
    final item = items[i];
    String text(double? v) => v == null ? '' : abvNumber(v);
    editing = i;
    pendingName = item.name;
    pendingPrice = text(item.priceEur);
    pendingAbv = text(item.abv);
    pendingType = item.colorOrType;
  }

  void removeAt(int i) {
    items.removeAt(i);
    final e = editing;
    if (e == null) return;
    if (e == i) {
      resetPending();
    } else if (e > i) {
      editing = e - 1;
    }
  }

  void resetPending() {
    pendingName = pendingPrice = pendingAbv = '';
    pendingType = null;
    editing = null;
  }

  void clear() {
    photos.clear();
    items.clear();
    resetPending();
  }

  String get summary => summaryIn(const AppStrings(AppLanguage.it));

  String summaryIn(AppStrings tr) {
    final p = photos.length, n = entries.length;
    return [
      tr('Scaffale attivo'),
      if (p > 0) '$p ${tr('foto')}',
      if (n > 0)
        '$n ${tr(n == 1 ? 'bottiglia inserita' : 'bottiglie inserite')}',
    ].join(' · ');
  }

  /// I nomi delle prime bottiglie, per la card in Home.
  String get namesPreview {
    final list = entries;
    return [
      ...list.take(3).map((e) => e.name),
      if (list.length > 3) '+${list.length - 3}',
    ].join(', ');
  }
}
