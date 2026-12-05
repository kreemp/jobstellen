/// Shared immutable domain models. Plain Dart, no code generation.
/// Enums serialize by `.name`, DateTime as ISO-8601 strings.
library;

enum VacancyType { ausbildung, praktikum, dualesStudium }

/// Every [VacancyType]; the default of [SearchQuery.types].
const Set<VacancyType> kAllVacancyTypes = {
  VacancyType.ausbildung,
  VacancyType.praktikum,
  VacancyType.dualesStudium,
};

/// [SearchQuery.types] of a query saved by version 1.2 or older, when the
/// type was one value: `ausbildung` included dual study programmes then.
Set<VacancyType> _legacyTypes(String name) => switch (name) {
  'ausbildung' => {VacancyType.ausbildung, VacancyType.dualesStudium},
  'praktikum' => {VacancyType.praktikum},
  _ => kAllVacancyTypes,
};

Set<VacancyType> _typesFromJson(Object? v) {
  if (v is String) return _legacyTypes(v);
  if (v is List) {
    final out = {
      for (final n in v)
        ?VacancyType.values.where((t) => t.name == n).firstOrNull,
    };
    if (out.isNotEmpty) return out;
  }
  return kAllVacancyTypes;
}

enum SourceKind {
  ba,
  arbeitnow,
  osm,
  ihk,
  ausbildungde,
  careers,
  azubi,
  azubiyo,
}

/// Every [SourceKind]; the default of [SearchQuery.sources] and
/// `AppSettings.enabledSources`.
const Set<SourceKind> kAllSources = {
  SourceKind.ba,
  SourceKind.arbeitnow,
  SourceKind.osm,
  SourceKind.ihk,
  SourceKind.ausbildungde,
  SourceKind.careers,
  SourceKind.azubi,
  SourceKind.azubiyo,
};

/// Sources that deliver vacancies (everything except OSM places and company
/// career sites).
const Set<SourceKind> kVacancySources = {
  SourceKind.ba,
  SourceKind.arbeitnow,
  SourceKind.ihk,
  SourceKind.ausbildungde,
  SourceKind.azubi,
  SourceKind.azubiyo,
};

enum SortMode { rating, distance, date }

/// School-leaving certificate, lowest first (the order is used to compare).
enum SchoolLevel { hauptschule, realschule, abitur }

/// [SchoolLevel] for a Bundesagentur `geforderterBildungsabschluss` value;
/// null when none is required or the value is unknown.
SchoolLevel? schoolLevelFromBa(String? value) {
  final v = value?.toUpperCase() ?? '';
  if (v.isEmpty || v.contains('KEIN')) return null;
  if (v.contains('HAUPTSCHUL')) return SchoolLevel.hauptschule;
  if (v.contains('MITTLERE') || v.contains('REALSCHUL')) {
    return SchoolLevel.realschule;
  }
  if (v.contains('ABITUR') || v.contains('HOCHSCHULREIFE')) {
    return SchoolLevel.abitur;
  }
  return null;
}

enum ContactKind { email, phone, person, website }

enum ContactSource { vacancyText, osm, website, wikidata }

enum ScoreComponent { hiring, pay, perspective, transparency, freshness, known }

T _enumByName<T extends Enum>(List<T> values, Object? name) =>
    values.byName(name as String);

/// Like [_enumByName] for sources, but `null` for names this version does not
/// know (for example written by a newer app version).
SourceKind? _sourceOrNull(Object? name) =>
    SourceKind.values.where((s) => s.name == name).firstOrNull;

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

double? _double(Object? v) => (v as num?)?.toDouble();

class Contact {
  const Contact({
    required this.kind,
    required this.value,
    this.label,
    required this.source,
  });

  final ContactKind kind;
  final String value;
  final String? label;
  final ContactSource source;

  /// Emails: trimmed and lowercased. Phones: digits and a leading plus only.
  /// Others: trimmed.
  String get normalizedValue {
    final v = value.trim();
    switch (kind) {
      case ContactKind.email:
        return v.toLowerCase();
      case ContactKind.phone:
        final digits = v.replaceAll(RegExp(r'[^0-9]'), '');
        return v.startsWith('+') ? '+$digits' : digits;
      case ContactKind.person:
      case ContactKind.website:
        return v;
    }
  }

  Contact copyWith({
    ContactKind? kind,
    String? value,
    String? label,
    ContactSource? source,
  }) => Contact(
    kind: kind ?? this.kind,
    value: value ?? this.value,
    label: label ?? this.label,
    source: source ?? this.source,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'value': value,
    'label': label,
    'source': source.name,
  };

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
    kind: _enumByName(ContactKind.values, j['kind']),
    value: j['value'] as String,
    label: j['label'] as String?,
    source: _enumByName(ContactSource.values, j['source']),
  );

  @override
  bool operator ==(Object other) =>
      other is Contact &&
      other.kind == kind &&
      other.normalizedValue == normalizedValue;

  @override
  int get hashCode => Object.hash(kind, normalizedValue);
}

class CityPoint {
  const CityPoint({
    required this.name,
    this.plz,
    this.state,
    required this.lat,
    required this.lon,
  });

  final String name;
  final String? plz;
  final String? state;
  final double lat;
  final double lon;

  CityPoint copyWith({
    String? name,
    String? plz,
    String? state,
    double? lat,
    double? lon,
  }) => CityPoint(
    name: name ?? this.name,
    plz: plz ?? this.plz,
    state: state ?? this.state,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'plz': plz,
    'state': state,
    'lat': lat,
    'lon': lon,
  };

  factory CityPoint.fromJson(Map<String, dynamic> j) => CityPoint(
    name: j['name'] as String,
    plz: j['plz'] as String?,
    state: j['state'] as String?,
    lat: (j['lat'] as num).toDouble(),
    lon: (j['lon'] as num).toDouble(),
  );
}

/// An additional place where the same vacancy is published.
class VacancyLink {
  const VacancyLink({required this.source, required this.url});

  final SourceKind source;
  final String url;

  Map<String, dynamic> toJson() => {'source': source.name, 'url': url};

  /// `null` when the source name is unknown.
  static VacancyLink? tryFromJson(Map<String, dynamic> j) {
    final source = _sourceOrNull(j['source']);
    final url = j['url'];
    if (source == null || url is! String) return null;
    return VacancyLink(source: source, url: url);
  }

  factory VacancyLink.fromJson(Map<String, dynamic> j) => VacancyLink(
    source: _enumByName(SourceKind.values, j['source']),
    url: j['url'] as String,
  );

  @override
  bool operator ==(Object other) =>
      other is VacancyLink && other.source == source && other.url == url;

  @override
  int get hashCode => Object.hash(source, url);
}

class Vacancy {
  const Vacancy({
    required this.refId,
    required this.source,
    required this.type,
    required this.title,
    this.profession,
    required this.companyName,
    this.companyKey,
    this.lat,
    this.lon,
    this.address,
    this.distanceKm,
    this.publishedAt,
    this.startDate,
    this.payGiven = false,
    this.isTemp = false,
    this.isPrivateAgency = false,
    required this.url,
    this.description,
    this.detailsLoaded = false,
    this.links = const [],
    this.requiredSchool,
  });

  final String refId;
  final SourceKind source;
  final VacancyType type;
  final String title;
  final String? profession;
  final String companyName;
  final String? companyKey;
  final double? lat;
  final double? lon;
  final String? address;
  final double? distanceKm;
  final DateTime? publishedAt;
  final DateTime? startDate;
  final bool payGiven;
  final bool isTemp;
  final bool isPrivateAgency;
  final String url;
  final String? description;
  final bool detailsLoaded;

  /// Other sources that publish the same vacancy; [url]/[source] stay primary.
  final List<VacancyLink> links;

  /// School certificate the employer asks for, when the source says so.
  final SchoolLevel? requiredSchool;

  Vacancy copyWith({
    String? refId,
    SourceKind? source,
    VacancyType? type,
    String? title,
    String? profession,
    String? companyName,
    String? companyKey,
    double? lat,
    double? lon,
    String? address,
    double? distanceKm,
    DateTime? publishedAt,
    DateTime? startDate,
    bool? payGiven,
    bool? isTemp,
    bool? isPrivateAgency,
    String? url,
    String? description,
    bool? detailsLoaded,
    List<VacancyLink>? links,
    SchoolLevel? requiredSchool,
  }) => Vacancy(
    refId: refId ?? this.refId,
    source: source ?? this.source,
    type: type ?? this.type,
    title: title ?? this.title,
    profession: profession ?? this.profession,
    companyName: companyName ?? this.companyName,
    companyKey: companyKey ?? this.companyKey,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    address: address ?? this.address,
    distanceKm: distanceKm ?? this.distanceKm,
    publishedAt: publishedAt ?? this.publishedAt,
    startDate: startDate ?? this.startDate,
    payGiven: payGiven ?? this.payGiven,
    isTemp: isTemp ?? this.isTemp,
    isPrivateAgency: isPrivateAgency ?? this.isPrivateAgency,
    url: url ?? this.url,
    description: description ?? this.description,
    detailsLoaded: detailsLoaded ?? this.detailsLoaded,
    links: links ?? this.links,
    requiredSchool: requiredSchool ?? this.requiredSchool,
  );

  Map<String, dynamic> toJson() => {
    'refId': refId,
    'source': source.name,
    'type': type.name,
    'title': title,
    'profession': profession,
    'companyName': companyName,
    'companyKey': companyKey,
    'lat': lat,
    'lon': lon,
    'address': address,
    'distanceKm': distanceKm,
    'publishedAt': publishedAt?.toIso8601String(),
    'startDate': startDate?.toIso8601String(),
    'payGiven': payGiven,
    'isTemp': isTemp,
    'isPrivateAgency': isPrivateAgency,
    'url': url,
    'description': description,
    'detailsLoaded': detailsLoaded,
    'links': [for (final l in links) l.toJson()],
    if (requiredSchool != null) 'requiredSchool': requiredSchool!.name,
  };

  factory Vacancy.fromJson(Map<String, dynamic> j) => Vacancy(
    refId: j['refId'] as String,
    // An unknown source (newer app version) must not break parsing.
    source: _sourceOrNull(j['source']) ?? SourceKind.careers,
    type: _enumByName(VacancyType.values, j['type']),
    title: j['title'] as String,
    profession: j['profession'] as String?,
    companyName: j['companyName'] as String,
    companyKey: j['companyKey'] as String?,
    lat: _double(j['lat']),
    lon: _double(j['lon']),
    address: j['address'] as String?,
    distanceKm: _double(j['distanceKm']),
    publishedAt: _date(j['publishedAt']),
    startDate: _date(j['startDate']),
    requiredSchool: _schoolOrNull(j['requiredSchool']),
    payGiven: j['payGiven'] as bool? ?? false,
    isTemp: j['isTemp'] as bool? ?? false,
    isPrivateAgency: j['isPrivateAgency'] as bool? ?? false,
    url: j['url'] as String,
    description: j['description'] as String?,
    detailsLoaded: j['detailsLoaded'] as bool? ?? false,
    links: [
      for (final l in (j['links'] as List? ?? const []))
        ?VacancyLink.tryFromJson(l as Map<String, dynamic>),
    ],
  );
}

class OsmTagFilter {
  const OsmTagFilter({required this.key, required this.values});

  final String key;
  final List<String> values;

  OsmTagFilter copyWith({String? key, List<String>? values}) =>
      OsmTagFilter(key: key ?? this.key, values: values ?? this.values);

  Map<String, dynamic> toJson() => {'key': key, 'values': values};

  factory OsmTagFilter.fromJson(Map<String, dynamic> j) => OsmTagFilter(
    key: j['key'] as String,
    values: (j['values'] as List).cast<String>(),
  );
}

class OsmPlace {
  const OsmPlace({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    this.website,
    this.phone,
    this.email,
    this.address,
    this.categoryKey,
  });

  final String id;
  final String name;
  final double lat;
  final double lon;
  final String? website;
  final String? phone;
  final String? email;
  final String? address;

  /// For example `craft:bakery`.
  final String? categoryKey;

  OsmPlace copyWith({
    String? id,
    String? name,
    double? lat,
    double? lon,
    String? website,
    String? phone,
    String? email,
    String? address,
    String? categoryKey,
  }) => OsmPlace(
    id: id ?? this.id,
    name: name ?? this.name,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    website: website ?? this.website,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    address: address ?? this.address,
    categoryKey: categoryKey ?? this.categoryKey,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': lat,
    'lon': lon,
    'website': website,
    'phone': phone,
    'email': email,
    'address': address,
    'categoryKey': categoryKey,
  };

  factory OsmPlace.fromJson(Map<String, dynamic> j) => OsmPlace(
    id: j['id'] as String,
    name: j['name'] as String,
    lat: (j['lat'] as num).toDouble(),
    lon: (j['lon'] as num).toDouble(),
    website: j['website'] as String?,
    phone: j['phone'] as String?,
    email: j['email'] as String?,
    address: j['address'] as String?,
    categoryKey: j['categoryKey'] as String?,
  );
}

class ScoreResult {
  const ScoreResult({
    required this.total,
    required this.parts,
    required this.applicable,
    required this.refined,
  });

  final int total;
  final Map<ScoreComponent, int> parts;
  final Set<ScoreComponent> applicable;
  final bool refined;

  /// 0-5 stars in steps of 0.5.
  double get stars => (total / 20 * 2).round() / 2;

  ScoreResult copyWith({
    int? total,
    Map<ScoreComponent, int>? parts,
    Set<ScoreComponent>? applicable,
    bool? refined,
  }) => ScoreResult(
    total: total ?? this.total,
    parts: parts ?? this.parts,
    applicable: applicable ?? this.applicable,
    refined: refined ?? this.refined,
  );

  Map<String, dynamic> toJson() => {
    'total': total,
    'parts': {for (final e in parts.entries) e.key.name: e.value},
    'applicable': [for (final c in applicable) c.name],
    'refined': refined,
  };

  factory ScoreResult.fromJson(Map<String, dynamic> j) => ScoreResult(
    total: j['total'] as int,
    parts: {
      for (final e in (j['parts'] as Map).entries)
        _enumByName(ScoreComponent.values, e.key): e.value as int,
    },
    applicable: {
      for (final n in j['applicable'] as List)
        _enumByName(ScoreComponent.values, n),
    },
    refined: j['refined'] as bool,
  );
}

class Insight {
  const Insight({
    required this.key,
    required this.positive,
    required this.count,
    required this.total,
  });

  final String key;
  final bool positive;
  final int count;
  final int total;

  Insight copyWith({String? key, bool? positive, int? count, int? total}) =>
      Insight(
        key: key ?? this.key,
        positive: positive ?? this.positive,
        count: count ?? this.count,
        total: total ?? this.total,
      );

  Map<String, dynamic> toJson() => {
    'key': key,
    'positive': positive,
    'count': count,
    'total': total,
  };

  factory Insight.fromJson(Map<String, dynamic> j) => Insight(
    key: j['key'] as String,
    positive: j['positive'] as bool,
    count: j['count'] as int,
    total: j['total'] as int,
  );
}

class CompanyInfo {
  const CompanyInfo({
    required this.wikidataId,
    this.description,
    this.industry,
    this.employees,
    this.website,
    this.summary,
  });

  final String wikidataId;
  final String? description;
  final String? industry;
  final int? employees;
  final String? website;
  final String? summary;

  CompanyInfo copyWith({
    String? wikidataId,
    String? description,
    String? industry,
    int? employees,
    String? website,
    String? summary,
  }) => CompanyInfo(
    wikidataId: wikidataId ?? this.wikidataId,
    description: description ?? this.description,
    industry: industry ?? this.industry,
    employees: employees ?? this.employees,
    website: website ?? this.website,
    summary: summary ?? this.summary,
  );

  Map<String, dynamic> toJson() => {
    'wikidataId': wikidataId,
    'description': description,
    'industry': industry,
    'employees': employees,
    'website': website,
    'summary': summary,
  };

  factory CompanyInfo.fromJson(Map<String, dynamic> j) => CompanyInfo(
    wikidataId: j['wikidataId'] as String,
    description: j['description'] as String?,
    industry: j['industry'] as String?,
    employees: (j['employees'] as num?)?.toInt(),
    website: j['website'] as String?,
    summary: j['summary'] as String?,
  );
}

class Company {
  const Company({
    required this.id,
    required this.name,
    this.lat,
    this.lon,
    this.address,
    this.distanceKm,
    this.website,
    this.categoryKey,
    this.vacancies = const [],
    this.contacts = const [],
    this.sources = const {},
    this.info,
    this.score,
    this.insights = const [],
  });

  final String id;
  final String name;
  final double? lat;
  final double? lon;
  final String? address;
  final double? distanceKm;
  final String? website;
  final String? categoryKey;
  final List<Vacancy> vacancies;
  final List<Contact> contacts;
  final Set<SourceKind> sources;
  final CompanyInfo? info;
  final ScoreResult? score;
  final List<Insight> insights;

  bool get hasVacancies => vacancies.isNotEmpty;

  Company copyWith({
    String? id,
    String? name,
    double? lat,
    double? lon,
    String? address,
    double? distanceKm,
    String? website,
    String? categoryKey,
    List<Vacancy>? vacancies,
    List<Contact>? contacts,
    Set<SourceKind>? sources,
    CompanyInfo? info,
    ScoreResult? score,
    List<Insight>? insights,
  }) => Company(
    id: id ?? this.id,
    name: name ?? this.name,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    address: address ?? this.address,
    distanceKm: distanceKm ?? this.distanceKm,
    website: website ?? this.website,
    categoryKey: categoryKey ?? this.categoryKey,
    vacancies: vacancies ?? this.vacancies,
    contacts: contacts ?? this.contacts,
    sources: sources ?? this.sources,
    info: info ?? this.info,
    score: score ?? this.score,
    insights: insights ?? this.insights,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': lat,
    'lon': lon,
    'address': address,
    'distanceKm': distanceKm,
    'website': website,
    'categoryKey': categoryKey,
    'vacancies': [for (final v in vacancies) v.toJson()],
    'contacts': [for (final c in contacts) c.toJson()],
    'sources': [for (final s in sources) s.name],
    'info': info?.toJson(),
    'score': score?.toJson(),
    'insights': [for (final i in insights) i.toJson()],
  };

  factory Company.fromJson(Map<String, dynamic> j) => Company(
    id: j['id'] as String,
    name: j['name'] as String,
    lat: _double(j['lat']),
    lon: _double(j['lon']),
    address: j['address'] as String?,
    distanceKm: _double(j['distanceKm']),
    website: j['website'] as String?,
    categoryKey: j['categoryKey'] as String?,
    vacancies: [
      for (final v in (j['vacancies'] as List? ?? const []))
        Vacancy.fromJson(v as Map<String, dynamic>),
    ],
    contacts: [
      for (final c in (j['contacts'] as List? ?? const []))
        Contact.fromJson(c as Map<String, dynamic>),
    ],
    sources: {
      for (final s in (j['sources'] as List? ?? const [])) ?_sourceOrNull(s),
    },
    info: j['info'] == null
        ? null
        : CompanyInfo.fromJson(j['info'] as Map<String, dynamic>),
    score: j['score'] == null
        ? null
        : ScoreResult.fromJson(j['score'] as Map<String, dynamic>),
    insights: [
      for (final i in (j['insights'] as List? ?? const []))
        Insight.fromJson(i as Map<String, dynamic>),
    ],
  );
}

class SearchQuery {
  const SearchQuery({
    this.keyword,
    this.professionId,
    required this.city,
    required this.radiusKm,
    this.types = kAllVacancyTypes,
    required this.includeInitiative,
    this.sources = kAllSources,
    this.startYear,
    this.mySchool,
  });

  final String? keyword;
  final String? professionId;
  final CityPoint city;
  final int radiusKm;

  /// Vacancy types to show; never empty.
  final Set<VacancyType> types;
  final bool includeInitiative;

  /// Sources to ask for this search.
  final Set<SourceKind> sources;

  /// Only vacancies starting in this year (when their start is known).
  final int? startYear;

  /// The searcher's certificate: vacancies known to require a higher one are
  /// hidden.
  final SchoolLevel? mySchool;

  /// Whether the type, start-year or certificate filter can drop vacancies.
  bool get filtersVacancies =>
      startYear != null ||
      mySchool != null ||
      !kAllVacancyTypes.every(types.contains);

  /// Whether [v] passes the type, start-year and certificate filters.
  /// Unknown data never excludes a vacancy.
  bool accepts(Vacancy v) {
    if (!types.contains(v.type)) return false;
    final year = startYear, school = mySchool;
    if (year != null && v.startDate != null && v.startDate!.year != year) {
      return false;
    }
    final need = v.requiredSchool;
    if (school != null && need != null && need.index > school.index) {
      return false;
    }
    return true;
  }

  SearchQuery copyWith({
    String? keyword,
    String? professionId,
    CityPoint? city,
    int? radiusKm,
    Set<VacancyType>? types,
    bool? includeInitiative,
    Set<SourceKind>? sources,
    Object? startYear = _unset,
    Object? mySchool = _unset,
  }) => SearchQuery(
    keyword: keyword ?? this.keyword,
    professionId: professionId ?? this.professionId,
    city: city ?? this.city,
    radiusKm: radiusKm ?? this.radiusKm,
    types: types ?? this.types,
    includeInitiative: includeInitiative ?? this.includeInitiative,
    sources: sources ?? this.sources,
    startYear: identical(startYear, _unset)
        ? this.startYear
        : startYear as int?,
    mySchool: identical(mySchool, _unset)
        ? this.mySchool
        : mySchool as SchoolLevel?,
  );

  Map<String, dynamic> toJson() => {
    'keyword': keyword,
    'professionId': professionId,
    'city': city.toJson(),
    'radiusKm': radiusKm,
    'types': [
      for (final t in VacancyType.values)
        if (types.contains(t)) t.name,
    ],
    'includeInitiative': includeInitiative,
    'sources': [for (final s in sources) s.name],
    if (startYear != null) 'startYear': startYear,
    if (mySchool != null) 'mySchool': mySchool!.name,
  };

  factory SearchQuery.fromJson(Map<String, dynamic> j) => SearchQuery(
    keyword: j['keyword'] as String?,
    professionId: j['professionId'] as String?,
    city: CityPoint.fromJson(j['city'] as Map<String, dynamic>),
    radiusKm: j['radiusKm'] as int,
    types: _typesFromJson(j['types']),
    includeInitiative: j['includeInitiative'] as bool,
    sources: j['sources'] == null
        ? kAllSources
        : {for (final s in j['sources'] as List) ?_sourceOrNull(s)},
    startYear: j['startYear'] as int?,
    mySchool: _schoolOrNull(j['mySchool']),
  );
}

const Object _unset = Object();

SchoolLevel? _schoolOrNull(Object? name) {
  for (final l in SchoolLevel.values) {
    if (l.name == name) return l;
  }
  return null;
}
