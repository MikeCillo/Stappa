import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class LocationException implements Exception {
  final String message;
  const LocationException(this.message);
  @override
  String toString() => message;
}

class LocationService {
  static final Geocoding _geo = Geocoding();
  static final _capRe = RegExp(r'^\d{5}$');

  static bool isCap(String s) => _capRe.hasMatch(s.trim());

  static String _format(Placemark p, {String? cap}) {
    final city = (p.locality?.isNotEmpty ?? false)
        ? p.locality!
        : (p.subAdministrativeArea ?? '');
    final region = p.administrativeArea ?? '';
    final base = [city, region].where((e) => e.isNotEmpty).join(', ');
    final c = cap ?? p.postalCode;
    if (base.isEmpty) return c == null || c.isEmpty ? '' : 'CAP $c';
    return c == null || c.isEmpty ? base : '$base (CAP $c)';
  }

  /// Posizione corrente → "Città, Regione (CAP xxxxx)".
  static Future<String> fromGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException('Attiva la localizzazione del telefono.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw const LocationException(
          'Permesso posizione negato: scrivi città o CAP a mano.');
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 15)),
      );
      final marks = await _geo.placemarkFromCoordinates(pos.latitude, pos.longitude);
      final text = marks.isEmpty ? '' : _format(marks.first);
      if (text.isEmpty) throw const LocationException('Posizione non risolta.');
      return text;
    } on LocationException {
      rethrow;
    } catch (_) {
      throw const LocationException(
          'Non riesco a rilevare la posizione. Scrivi città o CAP a mano.');
    }
  }

  /// CAP italiano → "Città, Regione (CAP xxxxx)". In caso di errore restituisce "CAP xxxxx".
  static Future<String> fromCap(String cap) async {
    final c = cap.trim();
    try {
      final locs = await _geo.locationFromAddress('$c, Italia')
          .timeout(const Duration(seconds: 8));
      if (locs.isNotEmpty) {
        final marks = await _geo.placemarkFromCoordinates(
                locs.first.latitude, locs.first.longitude)
            .timeout(const Duration(seconds: 8));
        if (marks.isNotEmpty) {
          final t = _format(marks.first, cap: c);
          if (t.isNotEmpty) return t;
        }
      }
    } catch (_) {}
    return 'CAP $c';
  }
}
