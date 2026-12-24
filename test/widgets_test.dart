import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stappa/app_state.dart';
import 'package:stappa/main.dart';
import 'package:stappa/models/bottle.dart';
import 'package:stappa/models/pairing_request.dart';
import 'package:stappa/models/pairing_result.dart';
import 'package:stappa/screens/result_screen.dart';
import 'package:stappa/services/storage_service.dart';
import 'package:stappa/widgets/filter_chips.dart';

/// Larghezza da iPhone piccolo: intercetta gli overflow.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(375, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  return AppState(await StorageService.create());
}

bool _selected(WidgetTester tester, String label) => tester
    .widget<FilterChip>(find.widgetWithText(FilterChip, label))
    .selected;

bool _free(WidgetTester tester, {int at = 0}) => tester
    .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Libero').at(at))
    .selected;

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'), (_) async => 1);
  });

  testWidgets('Home: tag rapidi e preferenze multiple', (tester) async {
    _phone(tester);
    await tester.pumpWidget(StappaApp(state: await _state()));
    await tester.pumpAndSettle();

    expect(find.textContaining('📷'), findsNothing);
    await _tap(tester, find.widgetWithText(FilterChip, 'Mare'));
    expect(_selected(tester, 'Mare'), isTrue);
    await _tap(tester, find.widgetWithText(FilterChip, 'Pizza'));
    expect(_selected(tester, 'Pizza'), isTrue);

    await tester.scrollUntilVisible(find.text('Preferenze avanzate'), 200,
        scrollable: find.byType(Scrollable).first);
    await _tap(tester, find.text('Preferenze avanzate'));
    Future<void> chip(String label) async {
      final f = find.widgetWithText(FilterChip, label);
      await tester.scrollUntilVisible(f, 120,
          scrollable: find.byType(Scrollable).first);
      await _tap(tester, f);
    }

    await chip('Secco');
    await chip('Fermo (non frizzante)');
    await chip('Dolce / Amabile');
    expect(_selected(tester, 'Secco'), isFalse);
    expect(_selected(tester, 'Dolce / Amabile'), isTrue);
    expect(_selected(tester, 'Fermo (non frizzante)'), isTrue);
    expect(_free(tester), isFalse);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Libero').first);
    expect(_selected(tester, 'Dolce / Amabile'), isFalse);
    expect(_free(tester), isTrue);
  });

  testWidgets('Dispensa: scheda, eliminazione e Annulla', (tester) async {
    _phone(tester);
    final state = await _state();
    await state.upsertBottle(const Bottle(
        id: '1',
        name: 'Franciacorta',
        category: BottleCategory.sparkling,
        quantity: 2,
        details: BottleDetails(
            description: 'Fine e sapido',
            grapesOrIngredients: 'Chardonnay',
            servingTemp: '6–8 °C',
            glassType: 'Tulipano',
            glassReason: 'Profumi',
            pairings: ['Crudi', 'Fritti', 'Risotto'])));
    await state.upsertBottle(const Bottle(
        id: '2', name: 'Vecchia IPA', category: BottleCategory.beer));
    await tester.pumpWidget(StappaApp(state: state));
    await tester.tap(find.text('Dispensa'));
    await tester.pumpAndSettle();

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Spumante / Champagne'));
    expect(find.text('Vecchia IPA'), findsNothing);
    await _tap(tester, find.text('Franciacorta'));
    expect(find.text('Chardonnay'), findsOneWidget);
    expect(find.text('Ascolta scheda'), findsOneWidget);
    await _tap(tester, find.text('Stappata (-1)'));
    expect(state.bottleById('1')!.quantity, 1);
    await _tap(tester, find.text('Elimina'));
    expect(state.bottleById('1'), isNull);
    await _tap(tester, find.text('Annulla'));
    expect(state.bottleById('1')!.details, isNotNull);

    // La barra dei filtri scorre: torna all'inizio.
    await tester.drag(
        find.widgetWithText(ChoiceChip, 'Spumante / Champagne'), const Offset(600, 0));
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Tutte'));
    await _tap(tester, find.text('Vecchia IPA'));
    expect(find.text('✨ Genera scheda sommelier'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Vecchia IPA'), const Offset(-360, 0));
    await tester.pumpAndSettle();
    expect(state.bottleById('2'), isNull);
    // La barra con "Annulla" sparisce da sola.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Dispensa: il form con la categoria Bollicine', (tester) async {
    _phone(tester);
    final state = await _state();
    await tester.pumpWidget(StappaApp(state: state));
    await tester.tap(find.text('Dispensa'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Aggiungi'));
    await _tap(tester, find.text('Inserimento manuale veloce'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Nome'), 'Krug');
    await _tap(tester,
        find.widgetWithText(ChoicePill, 'Spumante / Champagne').last);
    expect(find.text('Compila scheda AI al salvataggio'), findsOneWidget);
    await _tap(tester, find.text('Salva in dispensa'));
    expect(state.cellar.single.category, BottleCategory.sparkling);
  });

  testWidgets('Risultato: ascolto, copia e stop al dispose', (tester) async {
    _phone(tester);
    final state = await _state();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        copied = (c.arguments as Map)['text'] as String;
      }
      return null;
    });
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ResultScreen(
                          request: PairingRequest(
                              occasion: 'Cena', menu: 'pizza'),
                          initialResult:
                              PairingResult(summary: 's', courses: [
                            PairingCourse(course: 'c', options: [
                              PairingOption(
                                  beverageType: BottleCategory.wine,
                                  name:
                                      'Un nome di bottiglia piuttosto lungo DOCG'),
                            ]),
                          ]),
                        ))),
            child: const Text('apri'),
          ),
        ),
      ),
    ));
    await _tap(tester, find.text('apri'));
    await tester.tap(find.byTooltip('Ascolta'));
    await tester.pumpAndSettle();
    expect(state.tts.isSpeaking, isTrue);
    expect(find.byTooltip('Ferma'), findsOneWidget);
    await _tap(tester, find.text('Copia / Condividi'));
    expect(copied, contains('*Un nome di bottiglia'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(state.tts.isSpeaking, isFalse);
    expect(tester.takeException(), isNull);
  });
}
