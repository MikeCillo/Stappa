# 🍷 Stappa! — AI Personal Sommelier

<p align="center">
  <strong>Menu-first AI sommelier mobile app built with Flutter & Google Gemini</strong><br/>
  <em>Editorial Wine Bar Minimal · Offline Cellar · Smart Shelf Scanner · After-Dinner & Cocktail Recipes</em>
</p>

<p align="center">
  <a href="#-english">🇬🇧 English</a> · <a href="#-italiano">🇮🇹 Italiano</a>
</p>

---

<a id="-english"></a>
## 🇬🇧 English

**Stappa!** is a cross-platform mobile application built with **Flutter (Material 3)** and powered by the **Google Gemini API**. Designed with an *Editorial Wine Bar Minimal* aesthetic, it acts as a pocket sommelier that starts from what you are eating, what you already have at home, or what is in front of you on a restaurant wine list or supermarket shelf.

### ✨ Key Features

#### 🍽️ Menu-First Pairing Engine
- **Every Occasion:** Dedicated list selector for *Dinner, Lunch, Aperitivo / Starters, Night Out,* and direct standalone *After-Dinner* mode.
- **Voice & Text Input:** Describe your menu freely by typing, using native **speech-to-text dictation**, or combining quick culinary tags (*Meat, Seafood, Mixed, Pizza, Burger, BBQ, Aperitivo, Sushi, Indian, Vegetarian, Cheese & Charcuterie, Desserts*).
- **2–3 Complete Argued Proposals per Course:** Choose quick presets (`1`, `2`, `3`) or any custom bottle/course count (`1–10`) via stepper. Every recommendation includes:
  - Full identikit (region, grape varieties or beer style, malts & hops);
  - Detailed pairing rationale tied to your dishes;
  - Serving temperature and recommended glassware with explanation;
  - Alcohol by volume (`% vol`) with automatic **over-limit badge alerts** when a proposal exceeds your chosen ABV cap.
- **Granular Multi-Select Filters:**
  - **International Territory Filter (Toggleable + GPS):** 20 Italian regions, 110 Italian provinces, global wine/beer/spirits regions (France, Spain, Portugal, Germany, Austria, Belgium, Ireland, Scotland, UK, Turkey, Denmark, Netherlands, USA/California, Chile, Argentina, Japan, and more), custom free zones, and GPS detection. When switched OFF, zero geographic bias is sent to the AI.
  - **Wine, Beer & Mix Styles:** Multi-select style and color filters with automatic mutual exclusion for opposite traits.
  - **Exact Budget Cap (€) & Max ABV:** Set a precise maximum budget (e.g., `Max 15€`, `Max 25€`, or custom €) and ABV limit (including non-alcoholic `≤0.5%`).

#### 🛒 "Choose From These" (Restaurant Wine List & Supermarket Shelf)
- Available separately for both the **Main Meal** and **After-Dinner**.
- Upload **up to 3 photos** (camera or gallery) of a restaurant list or retail shelf, **or** add bottles manually using structured inputs (*Name + Voice, Price €, Color/Type, ABV %*) with instant over-budget/over-ABV warnings.
- Gemini compares only the available bottles against your dishes, budget, and ABV constraints, explaining why the #1 pick beats the rest.

#### 🍸 After-Dinner & Cocktail Recipes *(Standalone or Meal Add-On)*
- Use it directly from the home screen (e.g., pairing with desserts or asking for a digestif only) or enable it at the end of a meal so choices harmonize with everything you ate and drank earlier.
- Covers **Amari & Digestifs, Spirits (Grappa, Whisky, Rum, Gin, Vodka), Liqueurs, Dessert Wines / Passito, Spritz / Aperitifs, Sparkling / Champagne** (with color & dosage filters like *Pas Dosé, Brut, Demi-Sec, Dolce*), and **Cocktails** complete with exact ingredient quantities (`ml`/`cl`), step-by-step preparation, and garnish.

#### 🏠 Offline Cellar ("La Mia Dispensa")
- Manage your personal stock offline across **Wine, Beer, Sparkling / Champagne, Amaro / Liqueur, Spirits, and Spritz / Aperitivo** with quantities, subtypes/colors, and ABV.
- **Camera Label Scanner:** Photograph any bottle label to auto-fill details and generate a cached offline sommelier card.
- **2-Tap Add from Results:** Move any recommended bottle straight into your cellar with custom purchased quantity (merging duplicates automatically).
- **Search, Filter & Sort:** Instant search, category and color/subtype chips, and ascending/descending sorting by *Recent, ABV, Quantity, Origin, Type,* or *Name*.

#### ❤️ Favorites, History, Voice & Localization
- **Favorites with Dish Memory:** Save favorite bottles and cocktail recipes along with paired menus/dishes and **re-propose** them in one tap.
- **Native TTS & WhatsApp Share:** Listen to full pairings, single bottles, or cellar cards aloud, or share formatted lists via WhatsApp.
- **Light / Dark / System Theme:** Editorial light cream palette and warm dark wine-bar theme with quick header toggle.
- **Multi-Language Support:** Full UI, Gemini responses, TTS voice, and speech dictation in **Italiano, English, Español, and Français**.

---

### 🛠️ Tech Stack & Architecture

| Layer | Technology |
|---|---|
| **Framework** | Flutter (Material 3, Dart null-safe) |
| **AI Engine** | Google Gemini REST API (default `gemini-helium`, customizable model ID via `SommelierAiProvider` interface) |
| **Local Persistence** | `shared_preferences` (backward-compatible offline JSON storage — no backend required) |
| **Voice & Audio** | `flutter_tts` (native Text-to-Speech), `speech_to_text` (native dictation) |
| **Camera & Location** | `image_picker`, `geolocator`, `geocoding` |
| **UI & Branding** | `google_fonts` (`Playfair Display` + `Plus Jakarta Sans`), `flutter_launcher_icons` |
| **Testing** | 132 automated unit & widget tests (`flutter test`, clean `flutter analyze`) |

---

### 📋 Requirements

- **Flutter SDK** (`>= 3.22` recommended) and Dart SDK
- A **Google Gemini API Key** from [Google AI Studio](https://aistudio.google.com/)
- **For iOS:** macOS, Xcode, CocoaPods (`brew install cocoapods`), and an Apple Developer signing identity (free Apple ID works for personal device deployment)
- **For Android:** Android Studio / Android SDK & USB debugging enabled

---

### 🚀 Installation & Running

1. **Clone the repository and install dependencies:**
   ```bash
   git clone [https://github.com/MikeCillo/Stappa.git](https://github.com/MikeCillo/Stappa.git)
   cd Stappa
   flutter pub get
   ```

2. **iOS setup (first run only):**
   ```bash
   cd ios && pod install && cd ..
   ```

3. **Run on a connected device (release mode recommended):**
   ```bash
   flutter run --release
   ```

4. **Configure your Gemini API Key:**
   - Open **Settings** inside the app and paste your Gemini API Key (stored strictly locally on your device).
   - Alternatively, inject it at build time without committing it to code:
     ```bash
     flutter run --release --dart-define=GEMINI_API_KEY=YOUR_API_KEY
     ```

5. **Run static analysis and tests:**
   ```bash
   flutter analyze
   flutter test
   ```

### 🔒 Privacy & Security
- No API keys are stored in the repository.
- Your API key, cellar inventory, favorites, and pairing history remain stored exclusively on your device.
- *Please drink responsibly.*

---
---

<a id="-italiano"></a>
## 🇮🇹 Italiano

**Stappa!** è un'app mobile cross-platform sviluppata in **Flutter (Material 3)** e alimentata dalle **Google Gemini API**. Progettata con un'estetica *Editorial Wine Bar Minimal*, funziona come un sommelier personale *menu-first*: parte da ciò che stai mangiando, dalle bottiglie che hai in casa o dalla carta/scaffale che hai davanti per consigliarti sempre la scelta giusta.

### ✨ Funzionalità principali

#### 🍽️ Abbinamenti su misura (*Menu-first*)
- **Tutte le occasioni:** selettore a lista per *Cena, Pranzo, Aperitivo / Antipasti, Serata* e accesso diretto immediato alla modalità *Fine Pasto*.
- **Input Testuale e Vocale:** descrivi liberamente il menù scrivendo, usando la **dettatura vocale nativa** o combinando tag culinari rapidi (*Terra, Mare, Misto, Pizza, Hamburger, Grigliata, Aperitivo, Sushi, Indiano, Vegetariano, Formaggi & Salumi, Dolci*).
- **2–3 Proposte Complete e Argomentate per Portata:** scegli i preset rapidi (`1`, `2`, `3`) oppure imposta liberamente il numero di bottiglie/portate (`1–10`) con lo stepper `- / +`. Ogni scheda include:
  - Identikit completo (territorio, vitigni o stile birrario, malti e luppoli);
  - Spiegazione dell'abbinamento sul piatto;
  - Temperatura di servizio e calice consigliato con motivazione;
  - Gradazione alcolica (`% vol`) con **badge di avviso automatico** se una proposta supera il limite impostato.
- **Filtri Avanzati a Selezione Multipla:**
  - **Territorio Internazionale (Disattivabile + GPS):** 20 regioni italiane, 110 province, grandi aree estere di vino, birra, distillati e amari (Francia, Spagna, Portogallo, Germania, Austria, Belgio, Irlanda, Scozia, Regno Unito, Turchia, Danimarca, Olanda, Stati Uniti/California, Cile, Argentina, Giappone, ecc.), zone libere e GPS. Quando il filtro è spento, nessun vincolo geografico viene inviato all'AI.
  - **Stili Vino, Birra e Mix:** combinazioni libere con mutua esclusione automatica delle caratteristiche opposte.
  - **Prezzo Massimo Esatto (€) e Gradazione Massima:** imposta un budget preciso (es. `Max 15€`, `Max 25€` o valore personalizzato) e un limite alcolico (incluso `Analcolico ≤0,5°`).

#### 🛒 Modalità «Scegli tra queste» (Carta Ristorante & Scaffale Supermercato)
- Disponibile separatamente sia per il **Pasto** sia per il **Fine Pasto**.
- Carica **fino a 3 foto** (fotocamera o galleria) della carta dei vini/birre o dello scaffale, **oppure** inserisci le bottiglie a mano con campi strutturati (*Nome + Voce, Prezzo €, Colore/Tipologia, Gradazione %*) e avvisi istantanei se superano budget o gradazione.
- Gemini confronta esclusivamente le bottiglie disponibili in base a piatto, budget e limiti, motivando perché la #1 batte le alternative.

#### 🍸 Modulo Fine Pasto & Ricette Cocktail *(Diretto o abbinato al pasto)*
- Accessibile sia subito dall'occasione in alto (es. per abbinare un dolce o chiedere solo un digestivo), sia come aggiunta opzionale a fine cena per armonizzarsi con tutto ciò che hai mangiato e bevuto prima.
- Supporta **Amari / Digestivi, Distillati (Grappa, Whisky, Rum, Gin, Vodka), Liquori, Vini Dolci / Passiti, Spritz / Aperitivi, Bollicine / Spumante / Champagne** (con sotto-filtri colore e dosaggio *Pas Dosé, Brut, Demi-Sec, Dolce*) e **Cocktail** completi di ricetta con dosi esatte (`ml`/`cl`), preparazione passo passo e guarnizione.

#### 🏠 La Mia Dispensa (Offline)
- Gestione locale delle bottiglie in casa suddivise in **Vino, Birra, Spumante / Champagne, Amaro / Liquore, Distillato e Spritz / Aperitivo**, con quantità, sottotipo/colore e gradazione.
- **Scansione Etichetta con Fotocamera:** fotografa un'etichetta per compilare i campi e salvare in locale la scheda sommelier completa.
- **Aggiunta rapida dai Risultati:** aggiungi qualsiasi proposta direttamente in Dispensa scegliendo la quantità acquistata (con somma automatica in caso di bottiglia già presente).
- **Ricerca, Filtri e Ordinamento:** barra di ricerca, filtri per categoria e sottotipo/colore, ordinamento crescente/decrescente per *Recenti, Gradazione, Quantità, Località, Tipologia* e *Nome*.

#### ❤️ Preferiti, Storico, Voce & Multilingua
- **Preferiti con memoria dei piatti:** salva bottiglie e ricette cocktail insieme al menù abbinato e **riproponi** l'abbinamento in un tap.
- **Ascolto Vocale (TTS) e Condivisione WhatsApp:** ascolta ad alta voce l'intero percorso, una singola bottiglia o una scheda della dispensa e condividi il riepilogo su WhatsApp.
- **Tema Chiaro / Scuro / Sistema:** palette chiara editoriale e dark mode *wine bar* con pulsante rapido nell'header.
- **Multilingua completo:** interfaccia, risposte di Gemini, voce TTS e dettatura sincronizzati in **Italiano, English, Español e Français**.

---

### 🛠️ Tecnologie e Architettura

| Livello | Tecnologia |
|---|---|
| **Framework** | Flutter (Material 3, Dart null-safe) |
| **Motore AI** | Google Gemini REST API (`gemini-helium` di default, modello configurabile tramite interfaccia astratta `SommelierAiProvider`) |
| **Persistenza Locale** | `shared_preferences` (storage JSON locale retrocompatibile, nessun server richiesto) |
| **Voce & Audio** | `flutter_tts` (sintesi vocale nativa), `speech_to_text` (dettatura nativa) |
| **Fotocamera & GPS** | `image_picker`, `geolocator`, `geocoding` |
| **UI & Branding** | `google_fonts` (`Playfair Display` + `Plus Jakarta Sans`), `flutter_launcher_icons` |
| **Qualità & Test** | 132 test automatici unit & widget (`flutter test`, `flutter analyze` a zero warning) |

---

### 📋 Requisiti

- **Flutter SDK** (consigliato `>= 3.22`) e Dart SDK
- Una **Gemini API Key** gratuita da [Google AI Studio](https://aistudio.google.com/)
- **Per iOS:** macOS, Xcode, CocoaPods (`brew install cocoapods`) e firma Apple Developer (basta anche un Apple ID gratuito per l'installazione sul proprio iPhone)
- **Per Android:** Android Studio / Android SDK con debug USB attivo

---

### 🚀 Installazione e Avvio

1. **Clona il repository e installa le dipendenze:**
   ```bash
   git clone [https://github.com/MikeCillo/Stappa.git](https://github.com/MikeCillo/Stappa.git)
   cd Stappa
   flutter pub get
   ```

2. **Setup iOS (solo la prima volta):**
   ```bash
   cd ios && pod install && cd ..
   ```

3. **Avvia sul dispositivo collegato (consigliata modalità release):**
   ```bash
   flutter run --release
   ```

4. **Inserisci la tua Gemini API Key:**
   - Apri le **Impostazioni** dentro l'app e incolla la tua chiave API (salvata esclusivamente in locale sul dispositivo).
   - In alternativa, passala a tempo di build senza salvarla nel codice:
     ```bash
     flutter run --release --dart-define=GEMINI_API_KEY=LA_TUA_CHIAVE
     ```

5. **Analisi statica e test:**
   ```bash
   flutter analyze
   flutter test
   ```

### 🔒 Privacy e Sicurezza
- Nessuna chiave API è inclusa nel repository.
- Chiave API, dispensa, preferiti e storico restano salvati esclusivamente nella memoria locale del dispositivo.
- *Bevi responsabilmente.*