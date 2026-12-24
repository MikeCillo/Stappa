import 'package:material_ui/material_ui.dart';

import 'models/bottle.dart';
import 'models/favorite_bottle.dart';
import 'models/pairing_request.dart';
import 'models/pairing_result.dart';
import 'services/ai_provider.dart';
import 'services/gemini_sommelier_provider.dart';
import 'services/storage_service.dart';
import 'services/tts_service.dart';

class AppState extends ChangeNotifier {
  final StorageService storage;
  late AppSettings settings;
  late List<Bottle> cellar;
  late List<SavedPairing> history;
  late List<FavoriteBottle> favorites;

  final TtsService tts;
  final SommelierAiProvider Function(AppSettings)? _aiFactory;

  /// Schede in compilazione ed errori, per chiave bottiglia + dati.
  final Set<String> _describing = {};
  final Map<String, String> _describeErrors = {};

  /// Menù da riportare nella schermata Abbina (es. da un preferito).
  final ValueNotifier<MenuRequest?> menuRequest = ValueNotifier(null);

  AppState(this.storage,
      {TtsService? tts, this._aiFactory})
      : tts = tts ?? TtsService() {
    settings = storage.loadSettings();
    cellar = storage.loadCellar();
    history = storage.loadHistory();
    favorites = storage.loadFavorites();
    this.tts.language = settings.language;
  }

  int get cellarCount => cellar.fold(0, (s, b) => s + b.quantity);

  SommelierAiProvider get ai =>
      _aiFactory?.call(settings) ??
      GeminiSommelierProvider(
        apiKey: settings.effectiveApiKey,
        modelId: settings.effectiveModelId,
        language: settings.language,
      );

  Bottle? bottleById(String id) => cellar.where((b) => b.id == id).firstOrNull;

  Future<void> updateSettings(AppSettings s) async {
    if (s.language != settings.language) await tts.stop();
    settings = s;
    tts.language = s.language;
    notifyListeners();
    await storage.saveSettings(s);
  }

  Future<void> upsertBottle(Bottle b) async {
    final i = cellar.indexWhere((e) => e.id == b.id);
    if (i == -1) {
      cellar = [b, ...cellar];
    } else {
      cellar = [...cellar]..[i] = b;
    }
    notifyListeners();
    await storage.saveCellar(cellar);
  }

  Future<void> removeBottle(String id) async {
    cellar = cellar.where((e) => e.id != id).toList();
    notifyListeners();
    await storage.saveCellar(cellar);
  }

  Future<void> setQuantity(Bottle b, int q) {
    // Parte dalla versione salvata: la scheda può essere arrivata nel frattempo.
    final current = bottleById(b.id);
    if (current == null || q < 0) return Future.value();
    return upsertBottle(current.copyWith(quantity: q));
  }

  /// Annulla un'eliminazione rimettendo la bottiglia al suo posto.
  Future<void> restoreBottle(Bottle b, int index) async {
    if (bottleById(b.id) != null) return;
    cellar = [...cellar]..insert(index.clamp(0, cellar.length), b);
    notifyListeners();
    await storage.saveCellar(cellar);
  }

  String _detailsKey(Bottle b) => '${b.id}|${b.identityKey}';
  bool isDescribing(Bottle b) => _describing.contains(_detailsKey(b));
  String? describeError(Bottle b) => _describeErrors[_detailsKey(b)];

  /// Genera la scheda sommelier e la salva insieme alla bottiglia.
  /// Gli errori restano leggibili con [describeError].
  Future<void> generateDetails(String id) async {
    final bottle = bottleById(id);
    if (bottle == null) return;
    final key = _detailsKey(bottle);
    if (!_describing.add(key)) return;
    _describeErrors.remove(key);
    notifyListeners();
    try {
      final details = await ai.describeBottle(bottle);
      final current = bottleById(id);
      // Scartata se nel frattempo è stata eliminata o modificata.
      if (current != null && current.identityKey == bottle.identityKey) {
        // La gradazione inserita a mano ha la precedenza sulla stima.
        await upsertBottle(current.copyWith(
            details: details,
            abv: current.abv ?? details.abv,
            subtype: current.subtype ?? details.subtype));
      }
    } on AiException catch (e) {
      _describeErrors[key] = e.message;
    } catch (_) {
      _describeErrors[key] = 'Qualcosa è andato storto. Riprova.';
    } finally {
      _describing.remove(key);
      notifyListeners();
    }
  }

  FavoriteBottle? favoriteFor(String name, BottleCategory type) {
    final key = FavoriteBottle.keyOf(name, type);
    return favorites.where((f) => f.key == key).firstOrNull;
  }

  /// Non crea doppioni: se c'è già, resta quello salvato (con la sua nota).
  Future<void> addFavorite(FavoriteBottle f, {int index = 0}) {
    if (favoriteFor(f.name, f.beverageType) != null) return Future.value();
    favorites = [...favorites]..insert(index.clamp(0, favorites.length), f);
    return _saveFavorites();
  }

  Future<void> removeFavorite(String id) {
    favorites = favorites.where((f) => f.id != id).toList();
    return _saveFavorites();
  }

  Future<void> setFavoriteNote(String id, String note) {
    favorites = [
      for (final f in favorites) f.id == id ? f.withNote(note) : f,
    ];
    return _saveFavorites();
  }

  Future<void> _saveFavorites() {
    notifyListeners();
    return storage.saveFavorites(favorites);
  }

  Future<void> setFavoriteDishes(String id, List<String> dishes) {
    favorites = [
      for (final f in favorites) f.id == id ? f.withDishes(dishes) : f,
    ];
    return _saveFavorites();
  }

  /// Bottiglia con lo stesso nome e un'origine compatibile.
  Bottle? matchInCellar(Bottle b) {
    String norm(String s) =>
        s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    Set<String> origin(Bottle x) => '${x.denomination},${x.region}'
        .split(',')
        .map(norm)
        .where((e) => e.isNotEmpty)
        .toSet();
    final wanted = origin(b);
    return cellar.where((c) {
      if (norm(c.name) != norm(b.name)) return false;
      final other = origin(c);
      // Senza origine da una delle parti basta il nome: decide l'utente.
      return wanted.isEmpty ||
          other.isEmpty ||
          wanted.any((w) => other.any((o) => o.contains(w) || w.contains(o)));
    }).firstOrNull;
  }

  /// Con [mergeInto] somma la quantità e completa i dati mancanti,
  /// altrimenti crea una nuova voce.
  Future<void> addToCellar(Bottle b, {String? mergeInto}) {
    final current = mergeInto == null ? null : bottleById(mergeInto);
    if (current == null) return upsertBottle(b);
    final old = current.details, fresh = b.details;
    String pick(String a, String c) => a.isNotEmpty ? a : c;
    final details = old == null || fresh == null
        ? old ?? fresh
        : BottleDetails(
            description: pick(old.description, fresh.description),
            grapesOrIngredients:
                pick(old.grapesOrIngredients, fresh.grapesOrIngredients),
            servingTemp: pick(old.servingTemp, fresh.servingTemp),
            glassType: pick(old.glassType, fresh.glassType),
            glassReason: pick(old.glassReason, fresh.glassReason),
            pairings: {...old.pairings, ...fresh.pairings}.toList(),
            abv: old.abv ?? fresh.abv,
            subtype: old.subtype ?? fresh.subtype,
          );
    final notes = current.notes.contains(b.notes)
        ? current.notes
        : [current.notes, b.notes].where((e) => e.isNotEmpty).join(' · ');
    return upsertBottle(current.copyWith(
      quantity: current.quantity + b.quantity,
      notes: notes,
      details: details,
      abv: current.abv ?? b.abv,
      subtype: current.subtype ?? b.subtype,
    ));
  }

  Future<void> saveToHistory(PairingRequest r, PairingResult res) async {
    history = [
      SavedPairing(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          date: DateTime.now(),
          request: r,
          result: res),
      ...history,
    ];
    notifyListeners();
    await storage.saveHistory(history);
  }

  Future<void> removeFromHistory(String id) async {
    history = history.where((e) => e.id != id).toList();
    notifyListeners();
    await storage.saveHistory(history);
  }

  Future<void> restoreHistory(List<SavedPairing> l) async {
    history = l;
    notifyListeners();
    await storage.saveHistory(history);
  }
}

/// Un oggetto nuovo a ogni richiesta, così notifica anche lo stesso testo.
class MenuRequest {
  final String menu;
  MenuRequest(this.menu);
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
