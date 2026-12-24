/// Regioni italiane con le rispettive province e città metropolitane.
const Map<String, List<String>> italianRegions = {
  'Abruzzo': ['Chieti', "L'Aquila", 'Pescara', 'Teramo'],
  'Basilicata': ['Matera', 'Potenza'],
  'Calabria': ['Catanzaro', 'Cosenza', 'Crotone', 'Reggio Calabria', 'Vibo Valentia'],
  'Campania': ['Avellino', 'Benevento', 'Caserta', 'Napoli', 'Salerno'],
  'Emilia-Romagna': ['Bologna', 'Ferrara', 'Forlì-Cesena', 'Modena', 'Parma', 'Piacenza', 'Ravenna', 'Reggio Emilia', 'Rimini'],
  'Friuli-Venezia Giulia': ['Gorizia', 'Pordenone', 'Trieste', 'Udine'],
  'Lazio': ['Frosinone', 'Latina', 'Rieti', 'Roma', 'Viterbo'],
  'Liguria': ['Genova', 'Imperia', 'La Spezia', 'Savona'],
  'Lombardia': ['Bergamo', 'Brescia', 'Como', 'Cremona', 'Lecco', 'Lodi', 'Mantova', 'Milano', 'Monza e Brianza', 'Pavia', 'Sondrio', 'Varese'],
  'Marche': ['Ancona', 'Ascoli Piceno', 'Fermo', 'Macerata', 'Pesaro e Urbino'],
  'Molise': ['Campobasso', 'Isernia'],
  'Piemonte': ['Alessandria', 'Asti', 'Biella', 'Cuneo', 'Novara', 'Torino', 'Verbano-Cusio-Ossola', 'Vercelli'],
  'Puglia': ['Bari', 'Barletta-Andria-Trani', 'Brindisi', 'Foggia', 'Lecce', 'Taranto'],
  'Sardegna': ['Cagliari', 'Gallura Nord-Est Sardegna', 'Medio Campidano', 'Nuoro', 'Ogliastra', 'Oristano', 'Sassari', 'Sulcis Iglesiente'],
  'Sicilia': ['Agrigento', 'Caltanissetta', 'Catania', 'Enna', 'Messina', 'Palermo', 'Ragusa', 'Siracusa', 'Trapani'],
  'Toscana': ['Arezzo', 'Firenze', 'Grosseto', 'Livorno', 'Lucca', 'Massa-Carrara', 'Pisa', 'Pistoia', 'Prato', 'Siena'],
  'Trentino-Alto Adige': ['Bolzano', 'Trento'],
  'Umbria': ['Perugia', 'Terni'],
  "Valle d'Aosta": ['Aosta'],
  'Veneto': ['Belluno', 'Padova', 'Rovigo', 'Treviso', 'Venezia', 'Verona', 'Vicenza'],
};

/// Paesi e zone del vino fuori dall'Italia.
const List<String> wineCountries = [
  'Francia', 'Borgogna', 'Bordeaux', 'Champagne', 'Loira', 'Alsazia', 'Spagna',
  'Portogallo', 'Germania', 'Austria', 'Svizzera', 'Grecia', 'Ungheria',
  'Slovenia', 'Croazia', 'Stati Uniti', 'California', 'Oregon', 'Cile',
  'Argentina', 'Uruguay', 'Australia', 'Nuova Zelanda', 'Sudafrica', 'Giappone',
];

/// Paesi della birra non già presenti tra quelli del vino.
const List<String> beerCountries = [
  'Belgio', 'Danimarca', 'Olanda (Paesi Bassi)', 'Repubblica Ceca',
  'Regno Unito', 'Scozia', 'Irlanda', 'Norvegia', 'Svezia', 'Polonia', 'Messico',
];

/// Distillati, amari e vini non già elencati sopra.
const List<String> spiritCountries = [
  'Inghilterra', 'Galles', 'Finlandia', 'Turchia', 'Georgia', 'Libano',
  'Israele', 'India', 'Canada', 'Brasile', 'Cuba', 'Giamaica',
  'Repubblica Dominicana', 'Barbados', 'Martinica',
];
