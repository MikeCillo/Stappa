import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../l10n/app_strings.dart';
import '../models/bottle.dart';
import '../models/pairing_request.dart';
import '../models/shelf.dart';
import '../services/location_service.dart';
import '../services/voice_service.dart';
import '../widgets/after_dinner_section.dart';
import '../widgets/app_sheet.dart';
import '../widgets/budget_picker.dart';
import '../widgets/filter_chips.dart';
import '../widgets/keyboard.dart';
import '../widgets/mic_button.dart';
import '../widgets/shelf_card.dart';
import '../widgets/shelf_sheet.dart';
import '../widgets/territory_section.dart';
import 'result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _menu = TextEditingController();
  final _menuFocus = FocusNode();
  final _voice = VoiceService();

  String _occasion = AppConstants.occasions.first;
  DrinkChoice _drink = DrinkChoice.wine;
  int? _bottleCount; // null = libero

  /// Occasione → icona, nome breve e sottotitolo. Le chiavi sono i valori
  /// salvati nello storico.
  static const _occasionInfo = <String, (String, String, String)>{
    'Cena': ('🍽️', 'Cena', 'Abbinamento completo per la cena'),
    'Pranzo': ('☀️', 'Pranzo', 'Scelte fresche e bilanciate per il pranzo'),
    'Aperitivo / Antipasti': (
      '🥂',
      'Aperitivo / Antipasti',
      'Bollicine, bianchi, birre leggere o spritz'
    ),
    'Serata / Dopocena': (
      '🌙',
      'Serata',
      'Bottiglia protagonista per stare in compagnia'
    ),
    AppConstants.afterDinnerOccasion: (
      '🥃',
      'Fine Pasto',
      'Amari, distillati, bollicine, dolci e cocktail'
    ),
  };

  static const _tagIcons = <String, IconData>{
    'Terra': Icons.park_outlined,
    'Mare': Icons.waves,
    'Misto': Icons.restaurant,
    'Pizza': Icons.local_pizza_outlined,
    'Hamburger': Icons.lunch_dining_outlined,
    'Grigliata': Icons.outdoor_grill_outlined,
    'Aperitivo': Icons.local_bar_outlined,
    'Sushi': Icons.set_meal_outlined,
    'Indiano': Icons.ramen_dining_outlined,
    'Vegetariano': Icons.eco_outlined,
    'Formaggi & Salumi': Icons.tapas_outlined,
    'Dolci': Icons.cake_outlined,
  };
  bool _filterTerritory = false;
  List<String> _zones = [];
  double? _maxWineAbv;
  double? _maxBeerAbv;
  final _shelf = ShelfDraft();
  bool _useCellar = false;
  RangeValues _price = const RangeValues(0, _priceCap);
  double? _maxPriceEur; // alternativo alla fascia [_price]
  int _people = 2;
  final _vintage = TextEditingController();
  Set<WineStyle> _wineStyles = {};
  Set<WineColor> _wineColors = {};
  Set<BeerStyle> _beerPrefs = {};
  final Set<String> _tags = {};
  bool _locating = false;
  bool _submitting = false;

  static const double _priceCap = 100; // 100 = "100+" (nessun massimo)
  bool _listening = false;
  int _voiceSession = 0;

  final _afterDinner = AfterDinnerDraft();
  bool _locatingAfter = false;
  final _scroll = ScrollController();
  ValueNotifier<MenuRequest?>? _menuRequest;

  /// Riporta nel campo il menù chiesto da un'altra schermata.
  void _applyMenuRequest() {
    final request = _menuRequest?.value;
    if (request == null) return;
    if (_listening) {
      _voice.cancel();
      _listening = false;
    }
    setState(() {
      // Il menù va mostrato: si torna a un'occasione con il pasto.
      if (_dessertMode) _occasion = AppConstants.occasions.first;
      _menu.text = request.menu;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final requests = AppScope.of(context).menuRequest;
    if (requests == _menuRequest) return;
    _menuRequest?.removeListener(_applyMenuRequest);
    _menuRequest = requests..addListener(_applyMenuRequest);
  }

  @override
  void dispose() {
    _menuRequest?.removeListener(_applyMenuRequest);
    _scroll.dispose();
    _afterDinner.dispose();
    _voice.cancel();
    _menu.dispose();
    _menuFocus.dispose();
    _vintage.dispose();
    super.dispose();
  }

  bool get _dessertMode => _occasion == AppConstants.afterDinnerOccasion;

  Future<void> _selectOccasion(String o) async {
    if (o == _occasion) return;
    // La dettatura scrive nel campo dell'occasione in cui è partita.
    if (_listening) await _toggleMic();
    if (mounted) setState(() => _occasion = o);
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(context.tr(m))));

  Future<void> _pickOccasion() async {
    dismissKeyboard();
    final choice = await showAppSheet<String>(
      context,
      title: 'Che occasione è?',
      builder: (ctx) => SingleChildScrollView(
        key: const ValueKey('occasions'),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final o in AppConstants.occasions)
            ListTile(
              key: ValueKey('occasion-$o'),
              selected: o == _occasion,
              selectedTileColor: ctx.colors.wineContainer,
              selectedColor: ctx.colors.text,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              leading: Text(_occasionInfo[o]!.$1,
                  style: const TextStyle(fontSize: 24)),
              title: Text(ctx.tr(_occasionInfo[o]!.$2),
                  style: sans(size: 15, weight: FontWeight.w700)),
              subtitle: Text(ctx.tr(_occasionInfo[o]!.$3),
                  style: sans(size: 12.5, color: ctx.colors.textSecondary)),
              trailing: o == _occasion
                  ? Icon(Icons.check, color: ctx.colors.wine)
                  : null,
              onTap: () => Navigator.pop(ctx, o),
            ),
        ]),
      ),
    );
    if (choice != null && mounted) await _selectOccasion(choice);
  }

  Widget _occasionCard() {
    final (emoji, name, subtitle) = _occasionInfo[_occasion]!;
    return Material(
      color: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: context.colors.border)),
      child: InkWell(
        key: const ValueKey('occasion-selector'),
        onTap: _pickOccasion,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: context.colors.wineContainer,
                  borderRadius: BorderRadius.circular(13)),
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr(name),
                        style: serif(size: 17, weight: FontWeight.w700)),
                    Text(context.tr(subtitle),
                        style: sans(size: 12, color: context.colors.textSecondary)),
                  ]),
            ),
            Icon(Icons.keyboard_arrow_down_rounded,
                color: context.colors.wine),
          ]),
        ),
      ),
    );
  }

  /// Preset rapidi e stepper per qualsiasi numero da 1 a 10.
  List<Widget> _bottles() {
    final n = _bottleCount;
    const max = AppConstants.maxBottles;
    void set(int? v) => setState(() => _bottleCount = v);
    Widget step(Key key, String tooltip, IconData icon, int? value) =>
        IconButton(
          key: key,
          tooltip: context.tr(tooltip),
          visualDensity: VisualDensity.compact,
          color: context.colors.wine,
          onPressed: value == null ? null : () => set(value),
          icon: Icon(icon),
        );
    return [
      _label(context.tr('🍾 Quante bottiglie / portate')),
      Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoicePill(
                label: context.tr('Libero'),
                selected: n == null,
                onTap: () => set(null)),
            for (final preset in const [1, 2, 3])
              ChoicePill(
                  label: preset == 1
                      ? context.tr('1 (tutto pasto)')
                      : '$preset',
                  selected: n == preset,
                  onTap: () => set(preset)),
            Container(
              decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                      color: n != null && n > 3
                          ? context.colors.wine
                          : context.colors.border)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                step(const ValueKey('bottles-minus'), 'Meno', Icons.remove,
                    n == null || n <= 1 ? null : n - 1),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 24),
                  child: Text('${n ?? '–'}',
                      key: const ValueKey('bottles-value'),
                      textAlign: TextAlign.center,
                      style: sans(size: 16, weight: FontWeight.w800)),
                ),
                step(const ValueKey('bottles-plus'), 'Più', Icons.add,
                    n == null ? 1 : (n < max ? n + 1 : null)),
              ]),
            ),
          ]),
    ];
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      _voiceSession++;
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    AppScope.of(context).tts.stop();
    final locale = AppStrings.of(context).language.sttLocale;
    final ok = await _voice.init(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!ok) {
      _snack('Microfono non disponibile: concedi il permesso o scrivi il menù a mano.');
      return;
    }
    final dessert = _dessertMode;
    final target = dessert ? _afterDinner.note : _menu;
    final before = target.text.trim();
    final session = ++_voiceSession;
    final started = await _voice.start(
        localeId: locale, (text, _) {
      // I risultati arrivati dopo lo stop vengono scartati.
      if (!mounted || session != _voiceSession) return;
      final joined = before.isEmpty ? text : '$before $text';
      target.value = TextEditingValue(
          text: joined, selection: TextSelection.collapsed(offset: joined.length));
      if (dessert) setState(_afterDinner.dropNoneIfTyped);
    });
    if (mounted) setState(() => _listening = started);
  }

  Future<void> _openShelf(ShelfDraft draft, {bool after = false}) async {
    if (_listening) await _toggleMic();
    dismissKeyboard();
    if (!mounted) return;
    await (after
        ? showShelfSheet(context, draft,
            title: 'Scegli per il Fine Pasto',
            hint: 'Es. Passito di Pantelleria',
            types: ShelfItem.afterTypes,
            warnings: _afterWarnings)
        : showShelfSheet(context, draft, warnings: _mealWarnings));
    if (mounted) setState(draft.commitPending);
  }

  static List<String> _warnings(
          ShelfItem item, double? budget, List<double?> limits) =>
      [
        if (budget != null && (item.priceEur ?? 0) > budget) 'oltre budget',
        // Se non si sa quale limite vale, deve superarli tutti.
        if (item.abv != null &&
            limits.isNotEmpty &&
            limits.every((l) => l != null && item.abv! > l))
          'oltre limite °',
      ];

  List<String> _mealWarnings(ShelfItem item) {
    final wine = _drink != DrinkChoice.beer ? _maxWineAbv : null;
    final beer = _drink != DrinkChoice.wine ? _maxBeerAbv : null;
    return _warnings(
        item,
        _maxPriceEur ?? (_price.end < _priceCap ? _price.end : null),
        item.isBeer
            ? [beer]
            : item.colorOrType != null
                ? [wine]
                : [
                    if (_drink != DrinkChoice.beer) wine,
                    if (_drink != DrinkChoice.wine) beer,
                  ]);
  }

  List<String> _afterWarnings(ShelfItem item) =>
      _warnings(item, _afterDinner.maxPriceEur, [_afterDinner.maxAbv]);

  void _toggleTerritory(bool on) {
    final preset = AppScope.of(context).settings.territory.trim();
    setState(() {
      _filterTerritory = on;
      if (on && _zones.isEmpty && preset.isNotEmpty) _zones = [preset];
    });
  }

  /// Aggiunge la posizione attuale senza togliere le altre zone.
  Future<void> _useGps() async {
    setState(() => _locating = true);
    try {
      final t = await LocationService.fromGps();
      if (mounted && !_zones.contains(t)) setState(() => _zones = [..._zones, t]);
    } on LocationException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _useGpsAfter() async {
    setState(() => _locatingAfter = true);
    try {
      final t = await LocationService.fromGps();
      if (mounted && !_afterDinner.zones.contains(t)) {
        setState(() => _afterDinner.zones = [..._afterDinner.zones, t]);
      }
    } on LocationException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _locatingAfter = false);
    }
  }

  /// Un CAP scritto a mano diventa "Città, Regione".
  Future<List<String>> _resolveZones(List<String> zones) async => [
        for (final z in zones)
          LocationService.isCap(z) ? await LocationService.fromCap(z) : z,
      ];

  /// Fascia e prezzo massimo si escludono: vale l'ultimo scelto.
  void _setRange(RangeValues v) => setState(() {
        _price = v;
        _maxPriceEur = null;
      });

  void _setMaxPrice(double? v) => setState(() {
        _maxPriceEur = v;
        if (v != null) _price = const RangeValues(0, _priceCap);
      });

  void _setPrice(PriceRange? p) => _setRange(p == null
      ? const RangeValues(0, _priceCap)
      : RangeValues((p.min ?? 0).toDouble(), (p.max ?? _priceCap).toDouble()));

  PriceRange? get _activePreset {
    for (final p in PriceRange.values) {
      if (_price.start == (p.min ?? 0) && _price.end == (p.max ?? _priceCap)) return p;
    }
    return null;
  }

  Future<void> _submit() async {
    // Con "Fine Pasto" in cima tutto ciò che riguarda il pasto resta fuori.
    final meal = !_dessertMode;
    final menu = meal ? _menu.text.trim() : '';
    final after = _afterDinner;
    final afterOn = !meal || after.enabled;
    if (!afterOn && menu.isEmpty && _shelf.isEmpty && _tags.isEmpty) {
      _snack('Scrivi o detta il menù, scegli un tag o aggiungi le bottiglie tra cui scegliere.');
      return;
    }
    if (_listening) _toggleMic();
    dismissKeyboard();
    setState(() => _submitting = true);
    if (meal && _filterTerritory) {
      final zones = await _resolveZones(_zones);
      if (mounted) _zones = zones;
    }
    if (afterOn && after.filterTerritory) {
      final zones = await _resolveZones(after.zones);
      if (mounted) after.zones = zones;
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    final showWine = meal && _drink != DrinkChoice.beer;
    final showBeer = meal && _drink != DrinkChoice.wine;
    final bubbles = afterOn && after.types.contains(AfterDinnerType.bubbles);
    final req = PairingRequest(
      occasion: _occasion,
      menu: menu,
      zones: meal && _filterTerritory ? List.of(_zones) : const [],
      drink: _drink,
      bottleCount: meal ? _bottleCount : null,
      filterByTerritory: meal && _filterTerritory,
      useCellar: _useCellar,
      priceMin: meal && _price.start > 0 ? _price.start.round() : null,
      priceMax: meal && _price.end < _priceCap ? _price.end.round() : null,
      maxPriceEur: meal ? _maxPriceEur : null,
      people: _people,
      vintage: meal ? _vintage.text.trim() : '',
      wineStyles: showWine ? _wineStyles : const {},
      wineColors: showWine ? _wineColors : const {},
      beerPrefs: showBeer ? _beerPrefs : const {},
      tags: meal
          ? AppConstants.quickTags.where(_tags.contains).toList()
          : const [],
      photoCount: meal ? _shelf.photos.length : 0,
      shelfItems: meal ? _shelf.entries : const [],
      maxWineAbv: showWine ? _maxWineAbv : null,
      maxBeerAbv: showBeer ? _maxBeerAbv : null,
      afterDinner: afterOn,
      desserts: afterOn ? {...after.desserts} : const {},
      dessertNote: afterOn ? after.note.text.trim() : '',
      afterTypes: afterOn ? {...after.types} : const {},
      afterStyles: afterOn ? {...after.styles} : const {},
      maxAfterDinnerAbv: afterOn ? after.maxAbv : null,
      filterAfterTerritory: afterOn && after.filterTerritory,
      afterZones:
          afterOn && after.filterTerritory ? List.of(after.zones) : const [],
      bubbleColors: bubbles ? {...after.bubbleColors} : const {},
      bubbleStyles: bubbles ? {...after.bubbleStyles} : const {},
      maxAfterDinnerPriceEur: afterOn ? after.maxPriceEur : null,
      afterDinnerShelfPhotos: afterOn ? after.shelf.photos.length : 0,
      afterShelfItems: afterOn ? after.shelf.entries : const [],
    );
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => ResultScreen(
                request: req,
                photos: meal ? List.of(_shelf.photos) : const [],
                afterDinnerPhotos:
                    afterOn ? List.of(after.shelf.photos) : const [],
              )),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t, style: sans(size: 13, weight: FontWeight.w700, color: context.colors.textSecondary)),
      );

  /// Gruppo multi-selezione con "Libero" attivo quando non c'è nulla.
  Widget _options<T extends FilterOption>(List<T> values, Set<T> selected,
          ValueChanged<Set<T>> onChanged,
          {Color? color}) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        ChoicePill(
            label: context.tr('Libero'),
            selected: selected.isEmpty,
            color: color,
            onTap: () => setState(() => onChanged(<T>{}))),
        for (final v in values)
          ToggleFilterChip(
              label: context.tr(v.label),
              selected: selected.contains(v),
              color: color,
              onChanged: (_) =>
                  setState(() => onChanged(toggleFilter(selected, v)))),
      ]);

  Widget _group(String title, List<Widget> children) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr(title), style: serif(size: 15)),
          const SizedBox(height: 10),
          ...children,
        ]),
      );

  static const _wineLimits = <double?>[null, 0.5, 10.5, 11, 11.5, 12, 12.5, 13, 14];
  static const _beerLimits = <double?>[null, 0.5, 4, 4.5, 5, 6, 7, 8];

  /// Gradazione massima, a scelta singola su una riga che scorre.
  Widget _abvRow(Key key, List<double?> values, double? selected,
          ValueChanged<double?> onChanged,
          {required String free, required String zero, required Color color}) =>
      SizedBox(
        height: 48,
        child: SingleChildScrollView(
          key: key,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final v in values) ...[
              ChoicePill(
                  label: v == null
                      ? free
                      : v <= 0.5
                          ? zero
                          : 'Max ${abvNumber(v)}°',
                  selected: selected == v,
                  color: color,
                  onTap: () => setState(() => onChanged(v))),
              const SizedBox(width: 8),
            ],
          ]),
        ),
      );

  List<Widget> _advanced() {
    final showWine = _drink != DrinkChoice.beer;
    final showBeer = _drink != DrinkChoice.wine;
    final end = _price.end >= _priceCap ? '100+' : '${_price.end.round()}';
    final priceText = _price.start == 0 && _price.end >= _priceCap
        ? context.tr('nessun limite')
        : '${_price.start.round()} – $end €';
    return [
      _group('Persone e annata', [
        Row(children: [
          Text(context.tr('👥 Persone'), style: sans(size: 13, weight: FontWeight.w700, color: context.colors.textSecondary)),
          const Spacer(),
          IconButton(
              onPressed: _people > 1 ? () => setState(() => _people--) : null,
              icon: const Icon(Icons.remove_circle_outline)),
          Text('$_people', style: sans(size: 16, weight: FontWeight.w700)),
          IconButton(
              onPressed: _people < 30 ? () => setState(() => _people++) : null,
              icon: const Icon(Icons.add_circle_outline)),
        ]),
        const SizedBox(height: 6),
        TextField(
          onTapOutside: dismissOnTapOutside,
          controller: _vintage,
          style: sans(size: 14),
          decoration: InputDecoration(
            isDense: true,
            labelText: context.tr('Annata (opzionale)'),
            hintText: context.tr('es. 2019, giovane, invecchiato'),
          ),
        ),
      ]),
      _group('💶 Prezzo per bottiglia', [
        Text(priceText, style: sans(size: 13, color: context.colors.textSecondary)),
        RangeSlider(
          values: _price,
          min: 0,
          max: _priceCap,
          divisions: 20,
          activeColor: context.colors.wine,
          labels: RangeLabels('${_price.start.round()} €', '${_price.end.round()} €'),
          onChanged: _setRange,
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in PriceRange.values)
            ChoicePill(
                label: context.tr(p.label),
                selected: _activePreset == p,
                onTap: () => _setPrice(_activePreset == p ? null : p)),
        ]),
      ]),
      if (showWine)
        _group('🍷 Preferenze vino', [
          _label(context.tr('Stile del vino')),
          _options(WineStyle.values, _wineStyles, (v) => _wineStyles = v),
          const SizedBox(height: 10),
          _label(context.tr('Colore')),
          _options(WineColor.values, _wineColors, (v) => _wineColors = v),
          const SizedBox(height: 10),
          _label(context.tr('Gradazione massima vino')),
          _abvRow(const ValueKey('wine-abv'), _wineLimits, _maxWineAbv,
              (v) => _maxWineAbv = v,
              free: context.tr('Libera'),
              zero: context.tr('Analcolico (≤0,5°)'), color: context.colors.wine),
        ]),
      if (showBeer)
        _group('🍺 Preferenze birra', [
          _label(context.tr('Stile e colore')),
          _options(BeerStyle.values, _beerPrefs, (v) => _beerPrefs = v,
              color: context.colors.beer),
          const SizedBox(height: 10),
          _label(context.tr('Gradazione massima birra')),
          _abvRow(const ValueKey('beer-abv'), _beerLimits, _maxBeerAbv,
              (v) => _maxBeerAbv = v,
              free: context.tr('Libera'),
              zero: context.tr('Analcolica (≤0,5°)'), color: context.colors.beer),
        ]),
    ];
  }

  Widget _cellarToggle(int count) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        ToggleFilterChip(
            label: context.tr('🏠 Usa la mia dispensa'),
            selected: _useCellar,
            badge: count,
            color: context.colors.green,
            onChanged: (v) => setState(() => _useCellar = v)),
      ]);

  /// Campo principale: il menù, oppure il dolce quando si chiede il Fine Pasto.
  Widget _mainField() {
    final dessert = _dessertMode;
    return ListenableBuilder(
      listenable: _menuFocus,
      builder: (context, child) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color:
                    _menuFocus.hasFocus ? context.colors.wine : context.colors.border,
                width: 1.4)),
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
        child: child,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              key: const ValueKey('main-field'),
              onTapOutside: dismissOnTapOutside,
              controller: dessert ? _afterDinner.note : _menu,
              focusNode: _menuFocus,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: dessert
                  ? (_) => setState(_afterDinner.dropNoneIfTyped)
                  : null,
              style: sans(size: 15, height: 1.45),
              decoration: InputDecoration(
                hintText: context.tr(dessert
                    ? AppConstants.afterDinnerHint
                    : AppConstants.menuHint),
                hintMaxLines: 3,
                hintStyle: sans(size: 14, color: context.colors.textSecondary),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          MicButton(listening: _listening, onPressed: _toggleMic),
        ]),
        KeyboardDoneButton(focusNode: _menuFocus),
      ]),
    );
  }

  /// Chip rapidi del Fine Pasto, subito sotto il campo.
  Widget _dessertChips() => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final d in const [
          Dessert.none,
          Dessert.dryPastry,
          Dessert.chocolate,
          Dessert.cream,
          Dessert.leavened,
          Dessert.fruit,
          Dessert.cheese,
        ])
          ToggleFilterChip(
              label: context.tr(d.directLabel),
              selected: _afterDinner.desserts.contains(d),
              onChanged: (_) =>
                  setState(() => _afterDinner.toggleDessert(d))),
      ]);

  Widget _afterSection({required bool standalone}) => AfterDinnerSection(
        standalone: standalone,
        draft: _afterDinner,
        onChanged: () => setState(() {}),
        locating: _locatingAfter,
        onGps: _useGpsAfter,
        onOpenShelf: () => _openShelf(_afterDinner.shelf, after: true),
        mealZones: !standalone && _filterTerritory ? _zones : const [],
        defaultZone: AppScope.of(context).settings.territory.trim(),
      );

  @override
  Widget build(BuildContext context) {
    final cellarCount = AppScope.of(context).cellarCount;
    final dessert = _dessertMode;
    return ListView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        Text(context.tr('Dimmi cosa mangi o che serata è'),
            style: sans(size: 15, color: context.colors.textSecondary)),
        const SizedBox(height: 18),
        _occasionCard(),
        const SizedBox(height: 12),
        _mainField(),
        if (dessert) ...[
          const SizedBox(height: 10),
          _dessertChips(),
          const SizedBox(height: 16),
          _afterSection(standalone: true),
          const SizedBox(height: 14),
          _cellarToggle(cellarCount),
        ] else ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              key: const ValueKey('quick-tags'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              scrollDirection: Axis.horizontal,
              itemCount: AppConstants.quickTags.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final t = AppConstants.quickTags[i];
                return ToggleFilterChip(
                    label: context.tr(t),
                    icon: _tagIcons[t],
                    selected: _tags.contains(t),
                    onChanged: (v) =>
                        setState(() => v ? _tags.add(t) : _tags.remove(t)));
              },
            ),
          ),
          const SizedBox(height: 16),
          TerritorySection(
            enabled: _filterTerritory,
            locating: _locating,
            zones: _zones,
            onToggle: _toggleTerritory,
            onChanged: (z) => setState(() => _zones = z),
            onGps: _useGps,
          ),
          const SizedBox(height: 20),
          _group('Filtri', [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in DrinkChoice.values)
              ChoicePill(
                  label: context.tr(d.label),
                  selected: _drink == d,
                  color: d == DrinkChoice.beer ? context.colors.beer : context.colors.wine,
                  onTap: () => setState(() => _drink = d)),
          ]),
          ]),
          const SizedBox(height: 2),
          ShelfCard(
            title: 'Scegli tra queste (Carta ristorante / Scaffale)',
            subtitle: 'Fotografa 1–3 pagine della carta o ripiani del '
                'supermercato (o scrivi la lista): scelgo le migliori per il tuo '
                'menù e i tuoi filtri',
            activeNote: _useCellar
                ? 'Scelgo solo tra queste: la dispensa non viene considerata.'
                : 'Scelgo solo tra queste.',
            draft: _shelf,
            onOpen: () => _openShelf(_shelf),
            onClear: () => setState(_shelf.clear),
          ),
          const SizedBox(height: 14),
          _label(context.tr('💶 Prezzo massimo (€)')),
          BudgetPicker(
            key: const ValueKey('meal-budget'),
            value: _maxPriceEur,
            onChanged: _setMaxPrice,
          ),
          const SizedBox(height: 12),
          _cellarToggle(cellarCount),
          const SizedBox(height: 14),
          ..._bottles(),
          const SizedBox(height: 4),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 4),
              title: Text(context.tr('Preferenze avanzate'),
                  style: sans(size: 14, weight: FontWeight.w700, color: context.colors.wine)),
              subtitle: Text(
                  context.tr(
                      'Persone, annata, prezzo, stile, colore e gradazione'),
                  style: sans(size: 12, color: context.colors.textSecondary)),
              children: [
                ..._advanced(),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _afterSection(standalone: false),
        ],
        const SizedBox(height: 18),
        FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: context.colors.onWine))
                : Text(context.tr('Consigliami cosa stappare'))),
      ],
    );
  }
}
