import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/data/sources/arbeitnow_client.dart';
import 'package:jobstellen/data/sources/ausbildungde_client.dart';
import 'package:jobstellen/data/sources/azubi_client.dart';
import 'package:jobstellen/data/sources/azubiyo_client.dart';
import 'package:jobstellen/data/sources/ba_client.dart';
import 'package:jobstellen/data/sources/berufenet_client.dart';
import 'package:jobstellen/data/sources/careers_client.dart';
import 'package:jobstellen/data/sources/ihk_client.dart';
import 'package:jobstellen/data/sources/nominatim_client.dart';
import 'package:jobstellen/data/sources/overpass_client.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/data/sources/website_scraper.dart';
import 'package:jobstellen/data/sources/wikidata_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:path_provider/path_provider.dart';

/// Network only on user action: failed providers are not retried
/// automatically.
Duration? _noRetry(int retryCount, Object error) => null;

/// SQLite cache. Android keeps the sqflite default location; desktop uses
/// the per-user application support directory.
final cacheStoreProvider = FutureProvider<CacheStore>((ref) async {
  String? path;
  if (!Platform.isAndroid) {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    path = '${dir.path}${Platform.pathSeparator}jobstellen.db';
  }
  final store = await CacheStore.open(path: path);
  ref.onDispose(store.db.close);
  return store;
}, retry: _noRetry);

final dioProvider = Provider<Dio>((ref) {
  final dio = createDio();
  ref.onDispose(dio.close);
  return dio;
});

final baClientProvider = FutureProvider<BaClient>(
  (ref) async => BaClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

final photonClientProvider = FutureProvider<PhotonClient>(
  (ref) async => PhotonClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

final arbeitnowClientProvider = FutureProvider<ArbeitnowClient>(
  (ref) async => ArbeitnowClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
    await ref.watch(photonClientProvider.future),
  ),
  retry: _noRetry,
);

/// IHK Azubi-Stellenmarkt; one instance, so its request gate covers every
/// search.
final ihkClientProvider = FutureProvider<IhkClient>(
  (ref) async => IhkClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
    await ref.watch(photonClientProvider.future),
  ),
  retry: _noRetry,
);

/// ausbildung.de; one instance, so its request gate covers every search.
final ausbildungDeClientProvider = FutureProvider<AusbildungDeClient>(
  (ref) async => AusbildungDeClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
    await ref.watch(photonClientProvider.future),
  ),
  retry: _noRetry,
);

/// azubi.de; one instance, so its request gate covers every search.
final azubiClientProvider = FutureProvider<AzubiClient?>(
  (ref) async => AzubiClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
    await ref.watch(photonClientProvider.future),
  ),
  retry: _noRetry,
);

/// azubiyo.de; one instance, so its request gate covers every search.
final azubiyoClientProvider = FutureProvider<AzubiyoClient?>(
  (ref) async => AzubiyoClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
    await ref.watch(photonClientProvider.future),
  ),
  retry: _noRetry,
);

/// A company's own postings from its careers feed (Personio, softgarden).
final careersFeedProvider = FutureProvider<CareersFeed?>((ref) async {
  final client = CareersClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  );
  return (company) => client.vacancies(company: company);
}, retry: _noRetry);

final overpassClientProvider = FutureProvider<OverpassClient>(
  (ref) async => OverpassClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

/// Fallback for the initiative block while Overpass is down.
final nominatimClientProvider = FutureProvider<NominatimClient>(
  (ref) async => NominatimClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

final wikidataClientProvider = FutureProvider<WikidataClient>(
  (ref) async => WikidataClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

final websiteScraperProvider = FutureProvider<WebsiteScraper>(
  (ref) async => WebsiteScraper(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

/// Profession dictionary plus names learned by earlier searches.
final professionIndexProvider = FutureProvider<ProfessionIndex>((ref) async {
  final cache = await ref.watch(cacheStoreProvider.future);
  return ProfessionIndex.load(
    rootBundle,
    initialLearned: await loadLearnedProfessions(cache),
  );
}, retry: _noRetry);

/// Content language for Wikidata/Wikipedia: the UI language (ru, de, en or
/// uk); Wikidata falls back to German where that language is missing.
final contentLangProvider = Provider<String>(
  (ref) => ref.watch(appLocaleProvider).languageCode,
);

final searchServiceProvider = FutureProvider<SearchService>(
  (ref) async => SearchService(
    ba: await ref.watch(baClientProvider.future),
    arbeitnow: await ref.watch(arbeitnowClientProvider.future),
    ihk: await ref.watch(ihkClientProvider.future),
    ausbildungDe: await ref.watch(ausbildungDeClientProvider.future),
    azubi: await ref.watch(azubiClientProvider.future),
    azubiyo: await ref.watch(azubiyoClientProvider.future),
    careers: await ref.watch(careersFeedProvider.future),
    overpass: await ref.watch(overpassClientProvider.future),
    nominatim: await ref.watch(nominatimClientProvider.future),
    wikidata: await ref.watch(wikidataClientProvider.future),
    scraper: await ref.watch(websiteScraperProvider.future),
    professions: await ref.watch(professionIndexProvider.future),
    cache: await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);

/// The query of the latest search (`null` before the first one). The
/// results header shows it and "retry" re-runs it.
class LastQueryNotifier extends Notifier<SearchQuery?> {
  @override
  SearchQuery? build() => null;

  void set(SearchQuery q) => state = q;
}

final lastQueryProvider = NotifierProvider<LastQueryNotifier, SearchQuery?>(
  LastQueryNotifier.new,
);

/// Current search results; `null` before the first search.
class SearchNotifier extends AsyncNotifier<SearchOutcome?> {
  SortMode _sort = SortMode.rating;
  int _generation = 0;
  int _version = 0;

  @override
  FutureOr<SearchOutcome?> build() => null;

  Future<void> search(SearchQuery query) async {
    // The sources come from the settings; the search screen never sets them.
    final q = query.copyWith(
      sources: ref.read(settingsProvider).enabledSources,
    );
    final generation = ++_generation;
    _version++;
    ref.read(lastQueryProvider.notifier).set(q);
    state = const AsyncLoading();
    SearchService? service;
    final result = await AsyncValue.guard(() async {
      service = await ref.read(searchServiceProvider.future);
      return (await service!.run(q)).sortedBy(_sort);
    });
    if (generation != _generation) return;
    _setResults(result);
    if (result.value?.initiativePending ?? false) {
      await _completeInitiative(service!, generation);
    }
  }

  /// Puts the late initiative into the results of search [generation]. A
  /// failure there only marks OSM as failed; the results stay.
  Future<void> _completeInitiative(
    SearchService service,
    int generation,
  ) async {
    SearchOutcome? done;
    try {
      done = await service.completeInitiative();
    } catch (_) {
      done = null;
    }
    final current = state.value;
    if (generation != _generation || state.isLoading || state.hasError) return;
    if (current == null) return;
    if (done != null) {
      _setResults(AsyncData(done.sortedBy(_sort)));
    } else if (current.initiativePending) {
      _setResults(AsyncData(current.initiativeFailed()));
    }
  }

  /// Appends the next BA pages. On failure the current results stay and the
  /// error is rethrown for the caller to report.
  Future<void> loadMore() async {
    final current = state.value;
    if (state.isLoading || state.hasError) return;
    if (current == null || !current.canLoadMore) return;
    final generation = _generation;
    final service = await ref.read(searchServiceProvider.future);
    final more = await service.loadMore();
    if (generation == _generation) _setResults(AsyncData(more.sortedBy(_sort)));
  }

  void setSort(SortMode mode) {
    _sort = mode;
    final current = state.value;
    if (current != null) state = AsyncData(current.sortedBy(mode));
  }

  /// Bumped whenever the results are replaced by a search or `loadMore`.
  int get version => _version;

  /// Puts a refined company into the results (re-sorted), unless the
  /// results changed since [version] was read.
  void applyRefined(Company c, {required int version}) {
    final current = state.value;
    if (version != _version || state.isLoading || state.hasError) return;
    if (current == null) return;
    state = AsyncData(current.replacing(c).sortedBy(_sort));
  }

  void _setResults(AsyncValue<SearchOutcome?> result) {
    _version++;
    state = result;
    // Open company cards re-read the new results.
    ref.invalidate(companyProvider);
  }
}

final searchControllerProvider =
    AsyncNotifierProvider<SearchNotifier, SearchOutcome?>(
      SearchNotifier.new,
      retry: _noRetry,
    );

/// A fully loaded company: refined from the current results (and written
/// back into them), otherwise the copy cached by an earlier refine (24 h).
/// Null when neither exists. Re-evaluated after every search and `loadMore`.
final companyProvider = FutureProvider.autoDispose.family<Company?, String>((
  ref,
  id,
) async {
  final service = await ref.watch(searchServiceProvider.future);
  final controller = ref.read(searchControllerProvider.notifier);
  final version = controller.version;
  final outcome = ref.read(searchControllerProvider).value;
  Company? current;
  for (final c in [...?outcome?.withVacancies, ...?outcome?.initiative]) {
    if (c.id == id) {
      current = c;
      break;
    }
  }
  if (current == null) return service.cachedCompany(id);
  final refined = await service.refine(
    current,
    lang: ref.read(contentLangProvider),
  );
  controller.applyRefined(refined, version: version);
  return refined;
}, retry: _noRetry);

/// BERUFENET profession profiles ("О профессии").
final berufenetClientProvider = FutureProvider<BerufenetClient>(
  (ref) async => BerufenetClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: _noRetry,
);
