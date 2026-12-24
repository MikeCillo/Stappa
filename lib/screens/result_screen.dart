import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/narration.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';
import '../models/pairing_request.dart';
import '../models/pairing_result.dart';
import '../services/ai_provider.dart';
import '../services/image_service.dart';
import '../services/tts_service.dart';
import '../widgets/add_to_cellar_sheet.dart';
import '../widgets/favorite_button.dart';
import '../widgets/filter_chips.dart';
import '../widgets/listen_button.dart';
import '../widgets/loading_phrases.dart';
import '../widgets/sommelier_card.dart';

class ResultScreen extends StatefulWidget {
  final PairingRequest request;
  final List<PickedImage> photos;
  final List<PickedImage> afterDinnerPhotos;

  /// Se presente (apertura dallo storico) non richiama l'AI.
  final PairingResult? initialResult;
  final bool alreadySaved;

  const ResultScreen({
    super.key,
    required this.request,
    this.photos = const [],
    this.afterDinnerPhotos = const [],
    this.initialResult,
    this.alreadySaved = false,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  PairingResult? _result;
  String? _error;
  bool _loading = false;
  bool _saved = false;
  late PairingRequest _request;
  final List<String> _seen = [];

  @override
  void initState() {
    super.initState();
    _request = widget.request;
    _saved = widget.alreadySaved;
    _result = widget.initialResult;
  }

  bool _started = false;
  TtsService? _tts;

  /// Prefisso degli ID di lettura di questa schermata.
  late final String _ttsId = 'result:${identityHashCode(this)}';

  @override
  void dispose() {
    _tts?.stop();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tts = AppScope.of(context).tts;
    if (!_started && _result == null) {
      _started = true;
      _load();
    }
  }

  Future<void> _load({bool alternative = false}) async {
    final state = AppScope.of(context);
    state.tts.stop();
    if (alternative && _result != null) {
      _seen.addAll(_result!.allOptions.map((o) => o.name));
      _request = _request.copyWith(avoid: List.of(_seen));
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await state.ai.suggestPairings(
        _request,
        cellar: state.cellar,
        photos: widget.photos,
        afterDinnerPhotos: widget.afterDinnerPhotos,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _saved = false;
        _loading = false;
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Qualcosa è andato storto. Riprova.';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (_result == null || _saved) return;
    await AppScope.of(context).saveToHistory(_request, _result!);
    if (!mounted) return;
    setState(() => _saved = true);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr('Salvato nello storico'))));
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final tr = AppStrings.of(context);
    await Clipboard.setData(ClipboardData(
        text: shareText(_request, _result!, language: tr.language)));
    messenger.showSnackBar(SnackBar(
        content: Text(tr('Riepilogo copiato: incollalo su WhatsApp'))));
  }

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && _error == null && _result != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Il consiglio')),
        actions: [
          if (ready)
            ListenButton(
                id: '$_ttsId:all',
                style: ListenStyle.text,
                text: () => speechForResult(_result!,
                    language: AppStrings.of(context).language)),
        ],
      ),
      body: _loading
          ? const LoadingPhrases()
          : _error != null
              ? _ErrorView(message: context.tr(_error!), onRetry: _load)
              : _buildResult(),
    );
  }

  /// Un cocktail non si mette in dispensa: al più la sua bottiglia base.
  Widget? _cellarAction(PairingOption o, String course) {
    final recipe = o.recipe;
    if (recipe != null && recipe.baseSpirit.isEmpty) return null;
    // Il piatto da annotare: la portata se specifica, altrimenti il menù.
    final generic = FavoriteBottle.genericCourses.contains(course) ||
        course.toLowerCase() == 'fine pasto';
    return TextButton.icon(
      onPressed: () => showAddToCellarSheet(
          context,
          recipe != null
              ? baseBottle(recipe)
              : bottleFromOption(o,
                  dish: generic ? _request.sessionMenu : course)),
      style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8)),
      icon: const Icon(Icons.add, size: 18),
      label: Text(recipe != null ? context.tr('Base in Dispensa') : context.tr('In Dispensa'),
          style: sans(size: 13, weight: FontWeight.w700, color: context.colors.wine)),
    );
  }

  /// Limiti del pasto in una riga: "Max 25€ · Max 12° · Carta/Scaffale".
  static String _mealLimits(PairingRequest q, AppStrings tr) {
    final meal = !q.afterDinnerOnly;
    final wine = meal && q.drink != DrinkChoice.beer ? q.maxWineAbv : null;
    final beer = meal && q.drink != DrinkChoice.wine ? q.maxBeerAbv : null;
    final both = wine != null && beer != null;
    return [
      // La fascia vale anche per il solo fine pasto, il tetto esatto no.
      if (q.hasPrice && (meal || q.maxPriceEur == null)) q.priceLabel,
      if (wine != null) '${both ? tr('Vino max') : 'Max'} ${abvNumber(wine)}°',
      if (beer != null) '${both ? tr('Birra max') : 'Max'} ${abvNumber(beer)}°',
      if (q.shelfMode) tr('Carta/Scaffale'),
    ].join(' · ');
  }

  static String _afterLimits(PairingRequest q, AppStrings tr) => !q.afterDinner
      ? ''
      : [
          if (q.maxAfterDinnerPriceEur != null)
            'Max ${formatEur(q.maxAfterDinnerPriceEur!)}',
          if (q.maxAfterDinnerAbv != null)
            'Max ${abvNumber(q.maxAfterDinnerAbv!)}°',
          if (q.afterShelfMode) tr('Carta/Scaffale'),
        ].join(' · ');

  Widget _buildResult() {
    final r = _result!;
    final q = _request;
    // Le foto non si salvano: dallo storico non si può rifare quella scelta.
    final canRegenerate = (q.photoCount == 0 || widget.photos.isNotEmpty) &&
        (q.afterDinnerShelfPhotos == 0 || widget.afterDinnerPhotos.isNotEmpty);
    final mealLimits = _mealLimits(q, AppStrings.of(context));
    final afterLimits = _afterLimits(q, AppStrings.of(context));
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        if (mealLimits.isNotEmpty) _Limits(mealLimits),
        if (afterLimits.isNotEmpty) _Limits('${context.tr('Fine pasto')}: $afterLimits'),
        Wrap(spacing: 8, runSpacing: 6, children: [
          _Tag(context.tr(q.occasion)),
          if (!q.afterDinnerOnly) _Tag(context.tr(q.drink.label)),
          if (q.bottleCount != null && !q.afterDinnerOnly)
            _Tag('${q.bottleCount} ${context.tr(q.bottleCount == 1 ? 'bottiglia' : 'bottiglie')}'),
          _Tag('👥 ${q.people}'),
          for (final z in q.activeZones) _Tag('📍 ${context.tr(z)}'),
          if (q.useCellar && !q.shelfMode) _Tag(context.tr('🏠 Dispensa')),
          for (final t in q.tags) _Tag(context.tr(t)),
          if (!q.afterDinnerOnly && q.drink != DrinkChoice.beer) ...[
            for (final w in q.wineStyles) _Tag(context.tr(w.label)),
            for (final w in q.wineColors) _Tag(context.tr(w.label)),
          ],
          if (!q.afterDinnerOnly && q.drink != DrinkChoice.wine) ...[
            for (final b in q.beerPrefs) _Tag('🍺 ${context.tr(b.label)}'),
            for (final t in q.beerTypes) _Tag(context.tr(t)),
          ],
          if (q.vintage.isNotEmpty && !q.afterDinnerOnly)
            _Tag('${context.tr('Annata')}: ${q.vintage}'),
          if (q.afterDinner) ...[
            // Come occasione è già il primo tag.
            if (!q.directAfterDinner) _Tag(context.tr('🍸 Fine Pasto')),
            if (q.dessertText.isNotEmpty) _Tag(dessertLabel(q, AppStrings.of(context))),
            for (final t in q.afterTypes) _Tag(context.tr(t.label)),
            for (final t in q.afterStyles) _Tag(context.tr(t.label)),
            if (q.wantsBubbles) ...[
              for (final t in q.bubbleColors) _Tag(context.tr(t.label)),
              for (final t in q.bubbleStyles) _Tag(context.tr(t.label)),
            ],
            for (final z in q.activeAfterZones) _Tag('🍸📍 ${context.tr(z)}'),
          ],
        ]),
        if (q.shelfMode) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TypeBadge(
                label: context.tr('Scelta dal tuo scaffale / carta'),
                color: context.colors.wine,
                icon: Icons.shelves),
          ),
        ],
        if (q.menu.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(q.menu,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: sans(size: 13, color: context.colors.textSecondary)),
        ],
        if (r.summary.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(r.summary, style: serif(size: 18, weight: FontWeight.w500, height: 1.4)),
        ],
        const SizedBox(height: 18),
        for (final (c, course) in r.courses.indexed) ...[
          if (course.course.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(context.tr(course.course), style: serif(size: 21, weight: FontWeight.w700)),
          ],
          if (course.options.length > 1)
            Text(context.tr('{n} proposte, in ordine di preferenza',
                    {'n': course.options.length}),
                style: sans(size: 12.5, color: context.colors.textSecondary)),
          const SizedBox(height: 10),
          for (final (i, o) in course.options.indexed) ...[
            SommelierCard(
              key: ValueKey('option:$c:$i:${o.name}'),
              option: o,
              rank: i + 1,
              wholeMeal: q.singleBottle,
              maxAbv: q.afterDinner &&
                      (course.isAfterDinner || q.afterDinnerOnly)
                  ? q.maxAfterDinnerAbv
                  : q.maxAbvFor(o.beverageType),
              cellarAction: _cellarAction(o, course.course),
              actions: [
                FavoriteButton(
                    name: o.name,
                    type: o.beverageType,
                    create: () => FavoriteBottle.fromOption(o,
                        course: course.course, menu: q.sessionMenu)),
                ListenButton(
                    id: '$_ttsId:$c:$i',
                    text: () => speechForOption(o,
                        course: course.course,
                        rank: i + 1,
                        language: AppStrings.of(context).language)),
              ],
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: _copy,
          icon: const Icon(Icons.ios_share, size: 20),
          label: Text(context.tr('Copia / Condividi')),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _saved ? null : _save,
          icon: Icon(_saved ? Icons.check : Icons.bookmark_border, size: 20),
          label: Text(_saved ? context.tr('Salvato nello storico') : context.tr('Salva nello storico')),
        ),
        if (canRegenerate) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _load(alternative: true),
            icon: const Icon(Icons.autorenew, size: 20),
            label: Text(context.tr('Proponi un\'alternativa diversa')),
          ),
        ],
      ],
    );
  }
}

/// Nota in cima al risultato con i limiti che il sommelier deve rispettare.
class _Limits extends StatelessWidget {
  final String text;
  const _Limits(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(Icons.tune, size: 16, color: context.colors.wine),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: sans(size: 13, weight: FontWeight.w700))),
        ]),
      );
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);

  @override
  Widget build(BuildContext context) => TypeBadge(label: text, color: context.colors.textSecondary);
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.wine_bar_outlined, size: 44, color: context.colors.textSecondary),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                style: sans(size: 15, color: context.colors.textSecondary, height: 1.5)),
            const SizedBox(height: 24),
            SizedBox(
                width: 200,
                child: FilledButton(onPressed: onRetry, child: Text(context.tr('Riprova')))),
          ]),
        ),
      );
}
