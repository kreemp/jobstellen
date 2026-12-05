import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart' show CancelToken;

import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/arbeitnow_client.dart';
import 'package:jobstellen/data/sources/ausbildungde_client.dart';
import 'package:jobstellen/data/sources/azubi_client.dart';
import 'package:jobstellen/data/sources/azubiyo_client.dart';
import 'package:jobstellen/data/sources/ba_client.dart';
import 'package:jobstellen/data/sources/ihk_client.dart';
import 'package:jobstellen/data/sources/nominatim_client.dart';
import 'package:jobstellen/data/sources/overpass_client.dart';
import 'package:jobstellen/data/sources/website_scraper.dart';
import 'package:jobstellen/data/sources/wikidata_client.dart';
import 'package:jobstellen/domain/contact_extractor.dart';
import 'package:jobstellen/domain/insights.dart';
import 'package:jobstellen/domain/merge.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:jobstellen/domain/scoring.dart';
import 'package:jobstellen/domain/vacancy_dedupe.dart';

/// `pending`: still running after the first outcome (only OSM, see
/// [SearchService.completeInitiative]).
enum SourceStatus { ok, failed, skipped, pending }

/// Thrown when no enabled vacancy source answered and OSM gave nothing.
class SearchFailed implements Exception {
  const SearchFailed([this.message = 'All sources failed']);

  final String message;

  @override
  String toString() => 'SearchFailed: $message';
}

class SearchOutcome {
  const SearchOutcome({
    required this.withVacancies,
    required this.initiative,
    required this.status,
    required this.canLoadMore,
    required this.totalBa,
    required this.initiativeUnmatched,
    this.initiativePending = false,
    this.sort = SortMode.rating,
  });

  final List<Company> withVacancies;
  final List<Company> initiative;
  final Map<SourceKind, SourceStatus> status;
  final bool canLoadMore;

  /// Sum of the BA totals over the searched types.
  final int totalBa;

  /// Initiative places were found with the default filters (no profession
  /// with OSM filters), so the UI collapses that block.
  final bool initiativeUnmatched;

  /// OSM was still running when this outcome was assembled: [initiative] is
  /// empty for now and `SearchService.completeInitiative` brings it.
  final bool initiativePending;

  /// The order of both lists.
  final SortMode sort;

  /// Replaces the company with the same id (if present) by [c].
  /// A company whose vacancies the search filters removed (known after its
  /// details loaded) leaves the vacancy block.
  SearchOutcome replacing(Company c) {
    List<Company> swap(List<Company> l) => [
      for (final x in l) x.id == c.id ? c : x,
    ];
    return SearchOutcome(
      withVacancies: [
        for (final x in swap(withVacancies))
          if (x.id != c.id || c.vacancies.isNotEmpty) x,
      ],
      initiative: swap(initiative),
      status: status,
      canLoadMore: canLoadMore,
      totalBa: totalBa,
      initiativeUnmatched: initiativeUnmatched,
      initiativePending: initiativePending,
      sort: sort,
    );
  }

  /// Only the companies [keep] accepts, in both lists.
  SearchOutcome where(bool Function(Company c) keep) => SearchOutcome(
    withVacancies: withVacancies.where(keep).toList(),
    initiative: initiative.where(keep).toList(),
    status: status,
    canLoadMore: canLoadMore,
    totalBa: totalBa,
    initiativeUnmatched: initiativeUnmatched,
    initiativePending: initiativePending,
    sort: sort,
  );

  /// The pending initiative gave up: status osm failed, nothing pending.
  SearchOutcome initiativeFailed() => SearchOutcome(
    withVacancies: withVacancies,
    initiative: initiative,
    status: Map.unmodifiable({...status, SourceKind.osm: SourceStatus.failed}),
    canLoadMore: canLoadMore,
    totalBa: totalBa,
    initiativeUnmatched: initiativeUnmatched,
    sort: sort,
  );

  /// Re-sorts both lists without any network access.
  SearchOutcome sortedBy(SortMode mode) => SearchOutcome(
    withVacancies: sortCompanies(withVacancies, mode),
    initiative: sortCompanies(initiative, mode),
    status: status,
    canLoadMore: canLoadMore,
    totalBa: totalBa,
    initiativeUnmatched: initiativeUnmatched,
    initiativePending: initiativePending,
    sort: mode,
  );
}

/// Stable sort: rating (score desc, then distance), distance (asc) or date
/// (newest vacancy first). Missing values go last.
List<Company> sortCompanies(List<Company> list, SortMode mode) {
  int nullsLast(Comparable<Object>? a, Comparable<Object>? b) {
    if (a == null || b == null) return a == null ? (b == null ? 0 : 1) : -1;
    return a.compareTo(b);
  }

  int byDistance(Company a, Company b) => nullsLast(a.distanceKm, b.distanceKm);

  int byRating(Company a, Company b) {
    final s = (b.score?.total ?? -1).compareTo(a.score?.total ?? -1);
    return s != 0 ? s : byDistance(a, b);
  }

  DateTime? newest(Company c) {
    DateTime? best;
    for (final v in c.vacancies) {
      final p = v.publishedAt;
      if (p != null && (best == null || p.isAfter(best))) best = p;
    }
    return best;
  }

  final dates = mode == SortMode.date
      ? {for (final c in list) c: newest(c)}
      : const <Company, DateTime?>{};
  int byDate(Company a, Company b) {
    final da = dates[a], db = dates[b];
    if (da == null || db == null) return nullsLast(da, db);
    return db.compareTo(da);
  }

  final compare = switch (mode) {
    SortMode.rating => byRating,
    SortMode.distance => byDistance,
    SortMode.date => byDate,
  };

  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((a, b) {
    final c = compare(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

const learnedProfessionsKey = 'professions:learned';
const _learnedTtl = Duration(days: 3650);
const _companyTtl = Duration(hours: 24);

/// Learned profession names persisted by earlier searches (empty on error).
Future<List<String>> loadLearnedProfessions(CacheStore cache) async {
  try {
    final raw = await cache.getJson(learnedProfessionsKey);
    return raw is List ? raw.whereType<String>().toList() : const [];
  } catch (_) {
    return const [];
  }
}

/// Paging state of one BA vacancy type.
class _BaCursor {
  _BaCursor(this.type);

  final VacancyType type;
  int nextPage = 1;
  int collected = 0;
  int? total;
  bool exhausted = false;

  bool get hasMore => !exhausted && (total == null || collected < total!);
}

/// Raw data of one search; `loadMore` adds to it.
class _Session {
  _Session(this.query, this.cursors);

  final SearchQuery query;
  final List<_BaCursor> cursors;

  /// BA vacancies by refId; prefetched details replace the entry.
  final ba = <String, Vacancy>{};
  List<Vacancy> arbeitnow = const [];
  List<Vacancy> ihk = const [];
  List<Vacancy> ausbildungde = const [];
  List<Vacancy> azubi = const [];
  List<Vacancy> azubiyo = const [];
  List<OsmPlace> places = const [];
  final status = <SourceKind, SourceStatus>{};
  bool initiativeUnmatched = false;
  bool ready = false;
  Future<SearchOutcome>? loadingMore;

  /// OSM places (null on failure) while the initiative is still pending.
  Future<List<OsmPlace>?>? osm;

  /// Bumped by every assembly, so a slower one can tell it is outdated.
  int assemblies = 0;

  /// Set when a newer search starts: no further requests for this one.
  bool cancelled = false;

  /// Aborts the OSM requests (Overpass, Nominatim) still in flight.
  final osmTokens = <CancelToken>[];

  void cancel() {
    cancelled = true;
    for (final t in osmTokens) {
      t.cancel('superseded');
    }
  }

  /// Companies refined in this search; their Wikidata info, website and
  /// contacts survive re-assembly in `loadMore`.
  final refined = <String, Company>{};
}

/// Outcome of fetching BA pages: [ok] is false when every type failed on its
/// first page; [error] is the first error seen, if any.
typedef _BaFetch = ({bool ok, Object? error, StackTrace? stack});

/// A company's own Ausbildung/Praktikum postings from its careers feed
/// (Personio, softgarden, ...); never throws.
typedef CareersFeed = Future<List<Vacancy>> Function(Company company);

/// The sources a query really uses: all of them when it names no vacancy
/// source at all.
Set<SourceKind> effectiveSources(Set<SourceKind> sources) =>
    sources.any(kVacancySources.contains) ? sources : kAllSources;

/// Runs all sources, merges and scores the results.
class SearchService {
  SearchService({
    required this._ba,
    required this._arbeitnow,
    this._ihk,
    this._ausbildungDe,
    this._azubi,
    this._azubiyo,
    this._careers,
    required this._overpass,
    required this._nominatim,
    required this._wikidata,
    required this._scraper,
    required this._professions,
    required this._cache,
    this._initialOsmWait = const Duration(milliseconds: 1500),
    this._osmBudget = const Duration(seconds: 40),
    this._overpassBudget = const Duration(seconds: 10),
    this._siteBudget = const Duration(seconds: 12),
  });

  final BaClient _ba;
  final ArbeitnowClient _arbeitnow;
  final IhkClient? _ihk;
  final AusbildungDeClient? _ausbildungDe;
  final AzubiClient? _azubi;
  final AzubiyoClient? _azubiyo;
  final CareersFeed? _careers;
  final OverpassClient _overpass;
  final NominatimClient _nominatim;
  final WikidataClient _wikidata;
  final WebsiteScraper _scraper;
  final ProfessionIndex _professions;
  final CacheStore _cache;

  /// How long the first outcome waits for OSM after BA and Arbeitnow.
  final Duration _initialOsmWait;

  /// Overall time OSM may take, counted from the start of the search.
  final Duration _osmBudget;

  /// Overpass time within [_osmBudget]; the rest is left for Nominatim.
  final Duration _overpassBudget;

  /// Time IHK, ausbildung.de, azubi.de and AZUBIYO may take before they
  /// count as failed, so a slow site never holds the other results back.
  final Duration _siteBudget;

  static const _pagesPerBatch = 3;
  static const _prefetchCompanies = 20;
  static const _prefetchPerCompany = 5;
  static const _prefetchTotal = 60;
  static const _refineDetails = 15;
  static const _detailWorkers = 4;
  static const _defaultRadiusKm = 25;

  /// Safety margin over the OSM budget: the budget itself is enforced by
  /// cancelling the requests, which then hand back their partial results.
  static const _osmBudgetGrace = Duration(seconds: 3);

  _Session? _session;

  Future<SearchOutcome> run(SearchQuery query) async {
    final q = query.copyWith(sources: effectiveSources(query.sources));
    final on = q.sources.contains;
    // BA lists Ausbildung and Duales Studium under one offer type.
    final types = [
      if (q.types.contains(VacancyType.ausbildung) ||
          q.types.contains(VacancyType.dualesStudium))
        VacancyType.ausbildung,
      if (q.types.contains(VacancyType.praktikum)) VacancyType.praktikum,
    ];
    final s = _Session(q, [
      if (on(SourceKind.ba))
        for (final t in types) _BaCursor(t),
    ]);
    _session?.cancel();
    _session = s;

    final profession = q.professionId == null
        ? null
        : _professions.byId(q.professionId!);
    final osmFilters = profession != null && profession.osm.isNotEmpty
        ? profession.osm
        : null;
    final initiative = q.includeInitiative && on(SourceKind.osm);
    s.initiativeUnmatched = initiative && osmFilters == null;

    final keyword = _keyword(q);
    // All sources start now; none of the futures can complete with an error.
    final baFuture = on(SourceKind.ba) ? _fetchBa(s, keyword) : null;
    final anFuture = on(SourceKind.arbeitnow)
        ? _attempt(
            () => _arbeitnow.fetch(
              keyword: keyword,
              center: q.city,
              radiusKm: q.radiusKm,
              types: q.types,
            ),
          )
        : null;
    final ihk = _ihk, adde = _ausbildungDe;
    final ihkFuture = ihk != null && on(SourceKind.ihk)
        ? _attempt(
            () => ihk
                .search(keyword: keyword, city: q.city, radiusKm: q.radiusKm)
                .timeout(_siteBudget),
          )
        : null;
    final addeFuture = adde != null && on(SourceKind.ausbildungde)
        ? _attempt(
            () => adde
                .search(
                  keyword: keyword,
                  city: q.city,
                  radiusKm: q.radiusKm,
                  types: q.types,
                )
                .timeout(_siteBudget),
          )
        : null;
    final azubi = _azubi, azubiyo = _azubiyo;
    final azubiFuture = azubi != null && on(SourceKind.azubi)
        ? _attempt(
            () => azubi
                .search(
                  keyword: keyword,
                  city: q.city,
                  radiusKm: q.radiusKm,
                  types: q.types,
                )
                .timeout(_siteBudget),
          )
        : null;
    final azubiyoFuture = azubiyo != null && on(SourceKind.azubiyo)
        ? _attempt(
            () => azubiyo
                .search(
                  keyword: keyword,
                  city: q.city,
                  radiusKm: q.radiusKm,
                  types: q.types,
                )
                .timeout(_siteBudget),
          )
        : null;
    final osmFuture = initiative
        ? _initiativePlaces(
            s,
            osmFilters,
          ).timeout(_osmBudget + _osmBudgetGrace, onTimeout: () => null)
        : null;

    SourceStatus statusOf(bool ok) =>
        ok ? SourceStatus.ok : SourceStatus.failed;
    s.status[SourceKind.ba] = baFuture == null
        ? SourceStatus.skipped
        : statusOf((await baFuture).ok);
    Future<List<Vacancy>> collect(
      SourceKind kind,
      Future<List<Vacancy>?>? f,
    ) async {
      if (f == null) {
        s.status[kind] = SourceStatus.skipped;
        return const [];
      }
      final list = await f;
      s.status[kind] = statusOf(list != null);
      return _ofTypes(list ?? const [], q.types);
    }

    s.arbeitnow = await collect(SourceKind.arbeitnow, anFuture);
    s.ihk = await collect(SourceKind.ihk, ihkFuture);
    s.ausbildungde = await collect(SourceKind.ausbildungde, addeFuture);
    s.azubi = await collect(SourceKind.azubi, azubiFuture);
    s.azubiyo = await collect(SourceKind.azubiyo, azubiyoFuture);
    final mainFailed = !_anyVacancySourceOk(s);
    if (osmFuture == null) {
      s.status[SourceKind.osm] = SourceStatus.skipped;
    } else if (mainFailed) {
      // Nothing else to show: the initiative is the whole result.
      _applyOsm(s, await osmFuture);
    } else {
      // A slow OSM must not hold the vacancies back: it gets a short extra
      // wait, then the outcome goes out with the initiative pending.
      final early = await osmFuture
          .then<({List<OsmPlace>? places})?>((p) => (places: p))
          .timeout(_initialOsmWait, onTimeout: () => null);
      if (early != null) {
        _applyOsm(s, early.places);
      } else {
        s.osm = osmFuture;
        s.status[SourceKind.osm] = SourceStatus.pending;
      }
    }

    if (mainFailed && s.status[SourceKind.osm] != SourceStatus.ok) {
      throw const SearchFailed();
    }

    final out = await _assemble(s);
    s.ready = true;
    return out;
  }

  /// Waits for the initiative that [run] left pending and returns the
  /// outcome with it (status osm ok or failed). Null when nothing is
  /// pending or a newer search replaced this one.
  Future<SearchOutcome?> completeInitiative() async {
    final s = _session;
    final osm = s?.osm;
    if (s == null || osm == null) return null;
    final places = await osm;
    if (s.cancelled) return null;
    if (s.osm != null) {
      s.osm = null;
      _applyOsm(s, places);
    }
    // A loadMore in flight or finishing meanwhile has newer pages: wait for
    // it and assemble again, so this outcome is the most complete one.
    while (true) {
      final more = s.loadingMore;
      if (more != null) {
        try {
          await more;
        } catch (_) {
          // loadMore reports its own failure
        }
        if (s.cancelled) return null;
      }
      final mark = ++s.assemblies;
      final out = await _assemble(s);
      if (s.cancelled) return null;
      if (mark == s.assemblies && s.loadingMore == null) return out;
    }
  }

  /// Overpass places for the initiative block (null on failure). When
  /// Overpass is unavailable or too slow and the profession has OSM
  /// [professionFilters], Nominatim looks for the same place types instead;
  /// with the default filters there is no fallback. A request still running
  /// when its budget ends is aborted; Nominatim then keeps the places it has.
  Future<List<OsmPlace>?> _initiativePlaces(
    _Session s,
    List<OsmTagFilter>? professionFilters,
  ) async {
    final q = s.query;
    final clock = Stopwatch()..start();
    final overpassToken = CancelToken();
    s.osmTokens.add(overpassToken);
    try {
      return await _overpass
          .places(
            center: q.city,
            radiusKm: q.radiusKm,
            filters: professionFilters ?? defaultCompanyFilters,
            cancelToken: overpassToken,
          )
          .timeout(_overpassBudget < _osmBudget ? _overpassBudget : _osmBudget);
    } on OverpassUnavailable {
      // fall back below
    } on TimeoutException {
      // Frees the limiter slot and stops the remaining mirrors.
      overpassToken.cancel('Overpass budget expired');
    } catch (_) {
      return null;
    }
    final remaining = _osmBudget - clock.elapsed;
    if (professionFilters == null ||
        s.cancelled ||
        remaining <= Duration.zero) {
      return null;
    }
    final token = CancelToken();
    s.osmTokens.add(token);
    final deadline = Timer(remaining, () => token.cancel('OSM budget expired'));
    try {
      return await _attempt(
        () => _nominatim.places(
          center: q.city,
          radiusKm: q.radiusKm,
          filters: professionFilters,
          cancelled: () => s.cancelled,
          cancelToken: token,
        ),
      );
    } finally {
      deadline.cancel();
    }
  }

  /// True when at least one vacancy source was asked and answered.
  bool _anyVacancySourceOk(_Session s) =>
      kVacancySources.any((k) => s.status[k] == SourceStatus.ok);

  List<Vacancy> _ofTypes(List<Vacancy> list, Set<VacancyType> types) => [
    for (final v in list)
      if (types.contains(v.type)) v,
  ];

  void _applyOsm(_Session s, List<OsmPlace>? places) {
    s.places = places ?? const [];
    s.status[SourceKind.osm] = places != null
        ? SourceStatus.ok
        : SourceStatus.failed;
  }

  /// Next 3 BA pages of every type that still has more results. When no new
  /// vacancy arrived and a page request failed, that error is rethrown and
  /// the session stays as it was (the pages can be retried).
  Future<SearchOutcome> loadMore() {
    final s = _session;
    if (s == null || !s.ready) {
      throw StateError('loadMore() needs a completed run()');
    }
    return s.loadingMore ??= () async {
      try {
        final before = s.ba.length;
        final fetch = await _fetchBa(s, _keyword(s.query));
        final error = fetch.error;
        if (s.ba.length == before && error != null) {
          Error.throwWithStackTrace(error, fetch.stack ?? StackTrace.current);
        }
        s.assemblies++;
        return await _assemble(s);
      } finally {
        s.loadingMore = null;
      }
    }();
  }

  /// Loads everything known about [c]: BA details of up to 15 newest
  /// vacancies not loaded yet, Wikidata and the website contacts. The result
  /// is cached as `company:<id>` for 24 h. [inSearch] is false when [c] does
  /// not come from the current search (favorites): its distances refer to
  /// another centre, so the "far" con is skipped.
  Future<Company> refine(
    Company c, {
    required String lang,
    bool inSearch = true,
    Set<SourceKind>? sources,
  }) async {
    final session = _session;
    final enabled = effectiveSources(
      sources ?? session?.query.sources ?? kAllSources,
    );
    final loaded = await _loadDetails(
      _newestUnloaded(c.vacancies, _refineDetails),
    );
    final vacancies = [for (final v in c.vacancies) loaded[v.refId] ?? v];
    if (session != null) {
      for (final v in loaded.values) {
        if (session.ba.containsKey(v.refId)) session.ba[v.refId] = v;
      }
    }

    CompanyInfo? info;
    try {
      info = await _wikidata.lookup(c.name, lang: lang);
    } catch (_) {
      info = null;
    }

    final website = c.website ?? info?.website;
    final contacts = [...c.contacts];
    final uri = website == null ? null : _websiteUri(website);
    if (uri != null) {
      for (final contact in await _scraper.contacts(uri)) {
        if (!contacts.contains(contact)) contacts.add(contact);
      }
    }

    if (!enabled.contains(SourceKind.careers)) {
      vacancies.removeWhere((v) => v.source == SourceKind.careers);
    }
    final careers = _careers;
    if (careers != null && enabled.contains(SourceKind.careers)) {
      for (final v in await careers(
        c.copyWith(website: website, vacancies: vacancies),
      )) {
        if (!vacancies.any((x) => x.refId == v.refId)) vacancies.add(v);
      }
    }

    final radius = inSearch
        ? session?.query.radiusKm ?? _defaultRadiusKm
        : null;
    final full = _evaluate(
      c.copyWith(
        vacancies: dedupeVacancies(vacancies),
        info: info,
        website: website,
        contacts: contacts,
      ),
      radius,
    );
    // Within a search, the company page follows the search filters too; the
    // cache (and so Favorites) keeps every vacancy.
    final filter = inSearch ? session?.query : null;
    final refined = filter == null || !filter.filtersVacancies
        ? full
        : _evaluate(
            full.copyWith(
              vacancies: [
                for (final v in full.vacancies)
                  if (filter.accepts(v)) v,
              ],
            ),
            radius,
          );
    session?.refined[c.id] = refined;
    try {
      await _cache.putJson('company:${c.id}', full.toJson(), _companyTtl);
    } catch (_) {
      // cache is best-effort
    }
    return refined;
  }

  /// A company refined within the last 24 h, if cached.
  Future<Company?> cachedCompany(String id) async {
    try {
      final raw = await _cache.getJson('company:$id');
      return raw is Map ? Company.fromJson(raw.cast<String, dynamic>()) : null;
    } catch (_) {
      return null;
    }
  }

  String? _keyword(SearchQuery q) {
    final k = q.keyword?.trim();
    if (k != null && k.isNotEmpty) return k;
    final id = q.professionId;
    return id == null ? null : _professions.byId(id)?.de;
  }

  /// Fetches up to 3 pages per type with more results.
  Future<_BaFetch> _fetchBa(_Session s, String? keyword) async {
    final active = s.cursors.where((c) => c.hasMore).toList();
    final results = await Future.wait(
      active.map((c) => _fetchPages(s, c, keyword)),
    );
    final failed = results.where((r) => r.error != null).firstOrNull;
    return (
      ok: active.isEmpty || results.any((r) => r.ok),
      error: failed?.error,
      stack: failed?.stack,
    );
  }

  Future<_BaFetch> _fetchPages(_Session s, _BaCursor c, String? keyword) async {
    for (var i = 0; i < _pagesPerBatch && c.hasMore; i++) {
      if (s.cancelled) break;
      final BaPage page;
      try {
        page = await _ba.search(
          was: keyword,
          city: s.query.city,
          radiusKm: s.query.radiusKm,
          type: c.type,
          page: c.nextPage,
        );
      } catch (e, st) {
        if (c.nextPage == 1) {
          // Type unusable for this search; later pages may be retried.
          c.exhausted = true;
          return (ok: false, error: e, stack: st);
        }
        return (ok: true, error: e, stack: st);
      }
      c.nextPage++;
      c.total = page.total;
      c.collected += page.fetched;
      if (page.fetched == 0) c.exhausted = true;
      for (final v in page.items) {
        s.ba.putIfAbsent(v.refId, () => v);
      }
    }
    return (ok: true, error: null, stack: null);
  }

  Future<SearchOutcome> _assemble(_Session s) async {
    final q = s.query;
    final merged = mergeCompanies(
      vacancies: [
        ...s.ba.values,
        ...s.ihk,
        ...s.ausbildungde,
        ...s.azubi,
        ...s.azubiyo,
        ...s.arbeitnow,
      ],
      places: s.places,
      center: q.city,
    );
    final cached = await _cachedCompanies([
      for (final c in [...merged.withVacancies, ...merged.initiative])
        if (!s.refined.containsKey(c.id)) c.id,
    ]);
    Company enrich(Company c) => _evaluate(
      _deduped(
        _withRefined(
          c,
          s.refined[c.id] ?? cached[c.id],
          careers: q.sources.contains(SourceKind.careers),
        ),
      ),
      q.radiusKm,
    );
    var withVacancies = _filtered([
      for (final c in merged.withVacancies) enrich(c),
    ], q);
    final initiative = [for (final c in merged.initiative) enrich(c)];

    // Details may reveal a required certificate: filter again afterwards.
    withVacancies = _filtered(await _prefetch(s, withVacancies), q);
    await _learn(s);

    return SearchOutcome(
      withVacancies: sortCompanies(withVacancies, SortMode.rating),
      initiative: sortCompanies(initiative, SortMode.rating),
      status: Map.unmodifiable(s.status),
      canLoadMore: s.cursors.any((c) => c.hasMore),
      totalBa: s.cursors.fold(0, (sum, c) => sum + (c.total ?? 0)),
      initiativeUnmatched: s.initiativeUnmatched,
      initiativePending: s.status[SourceKind.osm] == SourceStatus.pending,
    );
  }

  /// Applies the start-year and certificate filters of [q]: vacancies known
  /// not to fit are dropped, companies left without vacancies disappear and
  /// the others are re-rated.
  List<Company> _filtered(List<Company> companies, SearchQuery q) {
    if (!q.filtersVacancies) return companies;
    final out = <Company>[];
    for (final c in companies) {
      final kept = [
        for (final v in c.vacancies)
          if (q.accepts(v)) v,
      ];
      if (kept.isEmpty) continue;
      out.add(
        kept.length == c.vacancies.length
            ? c
            : _evaluate(c.copyWith(vacancies: kept), q.radiusKm),
      );
    }
    return out;
  }

  /// Companies refined within the last 24 h (`company:<id>`), by id.
  Future<Map<String, Company>> _cachedCompanies(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final Map<String, Object?> raw;
    try {
      raw = await _cache.getJsonMany([for (final id in ids) 'company:$id']);
    } catch (_) {
      return const {};
    }
    final out = <String, Company>{};
    for (final v in raw.values) {
      if (v is! Map) continue;
      try {
        final c = Company.fromJson(v.cast<String, dynamic>());
        out[c.id] = c;
      } catch (_) {
        // corrupt row: ignore
      }
    }
    return out;
  }

  /// Re-applies the enrichment of an earlier refine of the same company
  /// ([r]): Wikidata info, website, contacts and loaded vacancy details.
  Company _withRefined(Company c, Company? r, {bool careers = true}) {
    if (r == null) return c;
    final details = {
      for (final v in r.vacancies)
        if (v.detailsLoaded) v.refId: v,
    };
    Vacancy withDetails(Vacancy v) {
      final d = details[v.refId];
      if (d == null || v.detailsLoaded) return v;
      return v.copyWith(
        description: d.description,
        payGiven: v.payGiven || d.payGiven,
        isTemp: d.isTemp,
        isPrivateAgency: d.isPrivateAgency,
        requiredSchool: d.requiredSchool,
        detailsLoaded: true,
      );
    }

    return c.copyWith(
      info: r.info,
      website: c.website ?? r.website,
      contacts: [
        ...c.contacts,
        for (final x in r.contacts)
          if (!c.contacts.contains(x)) x,
      ],
      vacancies: [
        for (final v in c.vacancies) withDetails(v),
        // Postings from the company's own feed are only found by a refine.
        for (final v in r.vacancies)
          if (careers &&
              v.source == SourceKind.careers &&
              !c.vacancies.any((x) => x.refId == v.refId))
            v,
      ],
    );
  }

  Company _deduped(Company c) {
    final v = dedupeVacancies(c.vacancies);
    return identical(v, c.vacancies) ? c : c.copyWith(vacancies: v);
  }

  /// BA details for the top 20 companies by preliminary rating: up to 5
  /// newest vacancies each, 60 requests at most. Stops as soon as a newer
  /// search starts.
  Future<List<Company>> _prefetch(_Session s, List<Company> companies) async {
    final todo = <Vacancy>[];
    final top = sortCompanies(
      companies,
      SortMode.rating,
    ).take(_prefetchCompanies);
    for (final c in top) {
      for (final v in _newestUnloaded(c.vacancies, _prefetchPerCompany)) {
        if (todo.length < _prefetchTotal) todo.add(v);
      }
    }
    if (todo.isEmpty || s.cancelled) return companies;
    final loaded = await _loadDetails(todo, cancelled: () => s.cancelled);
    if (loaded.isEmpty) return companies;
    for (final v in loaded.values) {
      s.ba[v.refId] = v;
    }
    return [
      for (final c in companies)
        c.vacancies.any((v) => loaded.containsKey(v.refId))
            ? _evaluate(
                c.copyWith(
                  vacancies: [
                    for (final v in c.vacancies) loaded[v.refId] ?? v,
                  ],
                ),
                s.query.radiusKm,
              )
            : c,
    ];
  }

  /// Up to [n] BA vacancies without details, newest first (undated last).
  List<Vacancy> _newestUnloaded(List<Vacancy> vacancies, int n) {
    final open = [
      for (final v in vacancies)
        if (v.source == SourceKind.ba && !v.detailsLoaded) v,
    ];
    if (open.length <= n) return open;
    final indexed = [for (var i = 0; i < open.length; i++) (i, open[i])];
    indexed.sort((a, b) {
      final pa = a.$2.publishedAt, pb = b.$2.publishedAt;
      if (pa != null && pb != null && pa != pb) return pb.compareTo(pa);
      if ((pa == null) != (pb == null)) return pa == null ? 1 : -1;
      return a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed.take(n)) e.$2];
  }

  /// BA details for [todo] by refId, at most 4 requests at a time (so other
  /// requests, e.g. city suggestions, are not queued behind a long batch);
  /// failed calls are left out. Once [cancelled] returns true no new request
  /// starts.
  Future<Map<String, Vacancy>> _loadDetails(
    List<Vacancy> todo, {
    bool Function()? cancelled,
  }) async {
    final out = <String, Vacancy>{};
    var next = 0;
    Future<void> worker() async {
      while (next < todo.length) {
        if (cancelled?.call() ?? false) return;
        final d = await _withVacancyDetails(todo[next++]);
        if (d.detailsLoaded) out[d.refId] = d;
      }
    }

    await Future.wait([
      for (var i = 0; i < math.min(_detailWorkers, todo.length); i++) worker(),
    ]);
    return out;
  }

  Future<Vacancy> _withVacancyDetails(Vacancy v) async {
    if (v.source != SourceKind.ba || v.detailsLoaded) return v;
    try {
      final d = await _ba.details(v.refId);
      return v.copyWith(
        description: d.description,
        payGiven: v.payGiven || d.payGiven,
        isTemp: d.isTemp,
        isPrivateAgency: d.isPrivateAgency,
        requiredSchool: d.requiredSchool,
        detailsLoaded: true,
      );
    } catch (_) {
      return v;
    }
  }

  /// The result of [f], or null when it throws.
  Future<T?> _attempt<T extends Object>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  /// Puts the contacts found in loaded vacancy texts first (spec §5.7),
  /// then recomputes insights and score. A null [radiusKm] skips "far".
  Company _evaluate(Company c, int? radiusKm) {
    final contacts = withVacancyTextContacts([
      for (final v in c.vacancies) v.description,
    ], c.contacts);
    final e = identical(contacts, c.contacts)
        ? c
        : c.copyWith(contacts: contacts);
    return e.copyWith(
      insights: companyInsights(e, radiusKm: radiusKm),
      score: scoreCompany(e),
    );
  }

  Future<void> _learn(_Session s) async {
    _professions.learn([
      for (final v in [...s.ba.values, ...s.arbeitnow])
        if (v.profession != null) v.profession!,
    ]);
    try {
      await _cache.putJson(
        learnedProfessionsKey,
        _professions.learned,
        _learnedTtl,
      );
    } catch (_) {
      // persistence must not fail a search
    }
  }

  Uri? _websiteUri(String website) {
    final w = website.trim();
    if (w.isEmpty) return null;
    return Uri.tryParse(w.contains('://') ? w : 'https://$w');
  }
}
