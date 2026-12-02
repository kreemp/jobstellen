/// Nominatim fallback for the "Инициативная заявка" block: when Overpass is
/// down, nearby places of a profession's OSM types are looked up by their
/// German special phrase ("Bäckerei", "Restaurant", ...).
///
/// Usage policy: at most 1 request per second (we keep 1.1 s between
/// requests, strictly one at a time), an identifying User-Agent (set by
/// `createDio`), results cached, no retries.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/domain/models.dart';

/// German Nominatim phrase for each OSM `key=value` used by the profession
/// dictionary (`assets/data/professions.json`).
const nominatimPhrases = <String, String>{
  'aeroway=aerodrome': 'Flughafen',
  'amenity=animal_shelter': 'Tierheim',
  'amenity=bank': 'Bank',
  'amenity=cafe': 'Café',
  'amenity=clinic': 'Klinik',
  'amenity=courthouse': 'Gericht',
  'amenity=dentist': 'Zahnarzt',
  'amenity=doctors': 'Arzt',
  'amenity=fast_food': 'Imbiss',
  'amenity=hospital': 'Krankenhaus',
  'amenity=kindergarten': 'Kindergarten',
  'amenity=library': 'Bibliothek',
  'amenity=nursing_home': 'Pflegeheim',
  'amenity=pharmacy': 'Apotheke',
  'amenity=post_office': 'Postamt',
  'amenity=recycling': 'Recyclinghof',
  'amenity=restaurant': 'Restaurant',
  'amenity=social_facility': 'Sozialeinrichtung',
  'amenity=veterinary': 'Tierarzt',
  'craft=agricultural': 'Landtechnik',
  'craft=bakery': 'Bäckerei',
  'craft=blacksmith': 'Schmiede',
  'craft=boatbuilder': 'Bootsbau',
  'craft=bookbinder': 'Buchbinderei',
  'craft=brewery': 'Brauerei',
  'craft=builder': 'Bauunternehmen',
  'craft=butcher': 'Metzgerei',
  'craft=carpenter': 'Tischler',
  'craft=carver': 'Holzbildhauer',
  'craft=chimney_sweeper': 'Schornsteinfeger',
  'craft=confectionery': 'Konditorei',
  'craft=dental_technician': 'Dentallabor',
  'craft=electrician': 'Elektriker',
  'craft=engraver': 'Graveur',
  'craft=floorer': 'Bodenleger',
  'craft=gardener': 'Gärtnerei',
  'craft=glaziery': 'Glaserei',
  'craft=hatmaker': 'Hutmacher',
  'craft=hvac': 'Heizungsbauer',
  'craft=instrument_maker': 'Instrumentenbauer',
  'craft=jeweller': 'Goldschmied',
  'craft=metal_construction': 'Metallbau',
  'craft=mill': 'Mühle',
  'craft=painter': 'Maler',
  'craft=photographer': 'Fotograf',
  'craft=plasterer': 'Stuckateur',
  'craft=plumber': 'Klempner',
  'craft=pottery': 'Töpferei',
  'craft=printer': 'Druckerei',
  'craft=roofer': 'Dachdecker',
  'craft=saddler': 'Sattlerei',
  'craft=sailmaker': 'Segelmacher',
  'craft=sawmill': 'Sägewerk',
  'craft=scaffolder': 'Gerüstbau',
  'craft=shoemaker': 'Schuhmacher',
  'craft=sign_maker': 'Schilder',
  'craft=stonemason': 'Steinmetz',
  'craft=stove_fitter': 'Ofenbauer',
  'craft=tailor': 'Schneiderei',
  'craft=tiler': 'Fliesenleger',
  'craft=toolmaker': 'Werkzeugbau',
  'craft=upholsterer': 'Polsterei',
  'craft=watchmaker': 'Uhrmacher',
  'craft=window_construction': 'Fensterbau',
  'craft=winery': 'Weingut',
  'emergency=ambulance_station': 'Rettungswache',
  'healthcare=dietitian': 'Ernährungsberatung',
  'healthcare=occupational_therapist': 'Ergotherapie',
  'healthcare=physiotherapist': 'Physiotherapie',
  'healthcare=speech_therapist': 'Logopädie',
  'leisure=fitness_centre': 'Fitnessstudio',
  'leisure=horse_riding': 'Reitstall',
  'leisure=sports_centre': 'Sportzentrum',
  'leisure=swimming_pool': 'Schwimmbad',
  'man_made=water_works': 'Wasserwerk',
  'office=advertising_agency': 'Werbeagentur',
  'office=architect': 'Architekt',
  'office=cleaning': 'Gebäudereinigung',
  'office=company': 'Unternehmen',
  'office=employment_agency': 'Arbeitsvermittlung',
  'office=engineer': 'Ingenieurbüro',
  'office=estate_agent': 'Immobilienmakler',
  'office=financial': 'Finanzberatung',
  'office=government': 'Behörde',
  'office=insurance': 'Versicherung',
  'office=it': 'IT-Dienstleister',
  'office=laboratory': 'Labor',
  'office=lawyer': 'Rechtsanwalt',
  'office=logistics': 'Spedition',
  'office=notary': 'Notar',
  'office=publisher': 'Verlag',
  'office=security': 'Sicherheitsdienst',
  'office=surveyor': 'Vermessungsbüro',
  'office=tax_advisor': 'Steuerberater',
  'railway=station': 'Bahnhof',
  'shop=agrarian': 'Landhandel',
  'shop=bakery': 'Bäckerei',
  'shop=beauty': 'Kosmetikstudio',
  'shop=bicycle': 'Fahrradladen',
  'shop=books': 'Buchhandlung',
  'shop=butcher': 'Metzgerei',
  'shop=car': 'Autohaus',
  'shop=car_repair': 'Autowerkstatt',
  'shop=clothes': 'Bekleidungsgeschäft',
  'shop=confectionery': 'Süßwarenladen',
  'shop=convenience': 'Lebensmittelgeschäft',
  'shop=department_store': 'Kaufhaus',
  'shop=dry_cleaning': 'Reinigung',
  'shop=florist': 'Blumenladen',
  'shop=funeral_directors': 'Bestatter',
  'shop=garden_centre': 'Gartencenter',
  'shop=hairdresser': 'Friseur',
  'shop=hearing_aids': 'Hörgeräteakustiker',
  'shop=jewelry': 'Juwelier',
  'shop=laundry': 'Wäscherei',
  'shop=medical_supply': 'Sanitätshaus',
  'shop=motorcycle': 'Motorradhändler',
  'shop=motorcycle_repair': 'Motorradwerkstatt',
  'shop=musical_instrument': 'Musikgeschäft',
  'shop=optician': 'Optiker',
  'shop=pastry': 'Konditorei',
  'shop=photo': 'Fotogeschäft',
  'shop=shoe_repair': 'Schuhreparatur',
  'shop=shoes': 'Schuhgeschäft',
  'shop=supermarket': 'Supermarkt',
  'shop=travel_agency': 'Reisebüro',
  'shop=truck': 'Lkw-Händler',
  'shop=watches': 'Uhrengeschäft',
  'tourism=guest_house': 'Pension',
  'tourism=hotel': 'Hotel',
  'tourism=zoo': 'Zoo',
};

/// Phrases to search for [filters]: distinct, known values only, at most 4.
List<String> phrasesFor(List<OsmTagFilter> filters) {
  final out = <String>[];
  for (final f in filters) {
    for (final v in f.values) {
      final phrase = nominatimPhrases['${f.key}=$v'];
      if (phrase == null || out.contains(phrase)) continue;
      out.add(phrase);
      if (out.length == NominatimClient.maxPhrases) return out;
    }
  }
  return out;
}

/// Thrown when no phrase could be searched at all.
class NominatimUnavailable implements Exception {
  const NominatimUnavailable([this.message = 'Nominatim gave no results']);

  final String message;

  @override
  String toString() => 'NominatimUnavailable: $message';
}

class NominatimClient {
  NominatimClient(
    this._dio,
    this._cache, {
    this._delay = Future.delayed,
    this._now = DateTime.now,
  });

  final Dio _dio;
  final CacheStore _cache;
  final Future<void> Function(Duration) _delay;
  final DateTime Function() _now;

  static const maxPhrases = 4;
  static const _url = 'https://nominatim.openstreetmap.org/search';
  static const _spacing = Duration(milliseconds: 1100);
  static const _ttl = Duration(hours: 24);
  static const _maxRadiusKm = 15;

  /// End of the last request; the next one starts [_spacing] later.
  DateTime? _last;

  /// Requests run strictly one after another, also across searches.
  Future<void> _tail = Future.value();

  /// Places of the [filters] types within [radiusKm] (at most 15 km) around
  /// [center]. A 429 or any other failure stops the search and returns what
  /// was found so far; [NominatimUnavailable] when nothing could be loaded.
  /// Once [cancelled] returns true or [cancelToken] is cancelled no further
  /// request starts; cancelling the token also aborts the request (or the
  /// wait) in flight. Either way the places found so far are returned.
  Future<List<OsmPlace>> places({
    required CityPoint center,
    required int radiusKm,
    required List<OsmTagFilter> filters,
    bool Function()? cancelled,
    CancelToken? cancelToken,
  }) async {
    final radius = min(radiusKm, _maxRadiusKm);
    final wanted = {
      for (final f in filters)
        for (final v in f.values) '${f.key}:$v',
    };
    final found = <String, OsmPlace>{};
    var loaded = 0;
    for (final phrase in phrasesFor(filters)) {
      final key = _cacheKey(phrase, center, radius);
      var batch = await _readCache(key);
      if (batch == null) {
        if ((cancelled?.call() ?? false) ||
            (cancelToken?.isCancelled ?? false)) {
          break;
        }
        try {
          batch = await _fetch(phrase, center, radius, cancelToken);
        } catch (_) {
          break; // 429, network error or cancelled: keep what we have
        }
        try {
          await _cache.putJson(key, [for (final p in batch) p.toJson()], _ttl);
        } catch (_) {
          // a cache write failure must not discard a good result
        }
      }
      loaded++;
      for (final p in batch) {
        if (!wanted.contains(p.categoryKey)) continue;
        if (haversineKm(center.lat, center.lon, p.lat, p.lon) > radius) {
          continue;
        }
        found.putIfAbsent(p.id, () => p);
      }
    }
    if (loaded == 0) throw const NominatimUnavailable();
    return found.values.toList();
  }

  Future<List<OsmPlace>> _fetch(
    String phrase,
    CityPoint c,
    int radiusKm,
    CancelToken? cancelToken,
  ) {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    return () async {
      await previous;
      try {
        final last = _last;
        if (last != null) {
          final wait = _spacing - _now().difference(last);
          if (wait > Duration.zero) {
            final pause = _delay(wait);
            await (cancelToken == null
                ? pause
                : Future.any([pause, cancelToken.whenCancel]));
          }
        }
        if (cancelToken?.isCancelled ?? false) throw cancelToken!.cancelError!;
        try {
          final res = await globalLimiter.run(
            () => _dio.get<String>(
              _url,
              cancelToken: cancelToken,
              queryParameters: {
                'q': phrase,
                'format': 'jsonv2',
                'limit': '40',
                'extratags': '1',
                'addressdetails': '1',
                'bounded': '1',
                'viewbox': _viewbox(c, radiusKm),
                'accept-language': 'de',
              },
              options: Options(responseType: ResponseType.plain),
            ),
          );
          return _parse(jsonDecode(res.data ?? ''));
        } finally {
          _last = _now();
        }
      } finally {
        done.complete();
      }
    }();
  }

  /// `lonMin,latMax,lonMax,latMin` of the square around [c].
  String _viewbox(CityPoint c, int radiusKm) {
    const kmPerDegree = 111.195; // great circle, radius 6371 km
    final dLat = radiusKm / kmPerDegree;
    final dLon = radiusKm / (kmPerDegree * cos(c.lat * pi / 180));
    String f(double v) => v.toStringAsFixed(5);
    return '${f(c.lon - dLon)},${f(c.lat + dLat)},'
        '${f(c.lon + dLon)},${f(c.lat - dLat)}';
  }

  List<OsmPlace> _parse(Object? data) {
    if (data is! List) throw const FormatException('not a Nominatim list');
    final out = <OsmPlace>[];
    for (final e in data) {
      if (e is! Map) continue;
      final type = e['osm_type'];
      final id = e['osm_id'];
      if (type is! String || id == null) continue;
      final name = _text(e['name']);
      if (name == null) continue;
      final lat = double.tryParse('${e['lat']}');
      final lon = double.tryParse('${e['lon']}');
      if (lat == null || lon == null) continue;
      final tags = e['extratags'] is Map ? e['extratags'] as Map : const {};
      final address = e['address'] is Map ? e['address'] as Map : const {};

      String? first(Map<dynamic, dynamic> m, List<String> keys) {
        for (final k in keys) {
          final v = _text(m[k]);
          if (v != null) return v;
        }
        return null;
      }

      final street = [
        first(address, ['road']),
        first(address, ['house_number']),
      ].whereType<String>().join(' ');
      final town = [
        first(address, ['postcode']),
        first(address, ['city', 'town', 'village']),
      ].whereType<String>().join(' ');
      final addressText = [street, town].where((p) => p.isNotEmpty).join(', ');
      final category = _text(e['category']);
      final kind = _text(e['type']);

      out.add(
        OsmPlace(
          id: '$type/$id',
          name: name,
          lat: lat,
          lon: lon,
          website: first(tags, ['website', 'contact:website']),
          phone: first(tags, ['phone', 'contact:phone']),
          email: first(tags, ['email', 'contact:email']),
          address: addressText.isEmpty ? null : addressText,
          categoryKey: category == null || kind == null
              ? null
              : '$category:$kind',
        ),
      );
    }
    return out;
  }

  String? _text(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    return t.isEmpty ? null : t;
  }

  String _cacheKey(String phrase, CityPoint c, int radiusKm) =>
      'nominatim:$phrase:${c.lat.toStringAsFixed(2)}:'
      '${c.lon.toStringAsFixed(2)}:$radiusKm';

  Future<List<OsmPlace>?> _readCache(String key) async {
    try {
      final raw = await _cache.getJson(key);
      if (raw is! List) return null;
      return [
        for (final e in raw)
          OsmPlace.fromJson((e as Map).cast<String, dynamic>()),
      ];
    } catch (_) {
      return null; // unreadable or corrupt: a miss
    }
  }
}
