# Jobstellen — план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Flutter-приложение для Windows и Android, которое ищет места на Ausbildung и практику в Германии (BA + Arbeitnow + OSM), ранжирует компании и показывает карточку компании с плюсами, минусами и контактами.

**Architecture:** Клиенты источников (`lib/data/sources/*`) возвращают простые доменные модели. Чистые функции в `lib/domain/*` отвечают за объединение, рейтинг, плюсы и минусы и извлечение контактов, и покрыты тестами на реальных фикстурах. `SearchService` собирает выдачу. UI (`lib/features/*`) на Riverpod. Кэш и избранное хранятся в локальной SQLite.

**Tech Stack:** Flutter stable (Dart 3), `dio`, `flutter_riverpod`, `go_router`, `sqflite` + `sqflite_common_ffi` (Windows), `flutter_map` + `latlong2` + `flutter_map_marker_cluster`, `html`, `url_launcher`, `shared_preferences`, `package_info_plus`, `geolocator`, `flutter_localizations` + `intl` (gen-l10n). Inno Setup 6 для установщика Windows.

**Spec:** `docs/superpowers/specs/2026-12-01-jobstellen-design.md`

## Global Constraints

- Никаких ИИ-сервисов и личных API-ключей. Единственный заголовок-ключ: `X-API-Key: jobboerse-jobsuche` (только для BA).
- Все HTTP-запросы идут с `User-Agent: Jobstellen/<version> (personal, non-commercial)`.
- Сеть используется только по действию пользователя. Нет фоновых задач, аналитики и автоматической проверки обновлений.
- Не больше 4 параллельных запросов. У всех запросов таймауты (connect 10 с, receive 15 с; страница сайта компании — 8 с).
- TTL кэша:
  - поиск, детали BA, лента Arbeitnow — 24 ч;
  - Wikidata и сайт компании — 7 дней.
- Teilzeit/Vollzeit не используется нигде.
- Языки UI: `ru`, `de`. По умолчанию язык системы, иначе `de`. Немецкие термины в русском UI не переводятся.
- `applicationId` / org: `de.jobstellen.app`; Android minSdk 24; Windows 10/11 x64.
- Радиус: 5–100 км, шаг 5, по умолчанию 25. Слой OSM: радиус ≤ 15 км, ≤ 400 объектов.
- Рейтинг 0–100 → звёзды 0–5 с шагом 0,5. Подпись: «Оценка по открытым данным» / «Bewertung aus offenen Daten».
- Анимации отключаются при `MediaQuery.disableAnimations` или настройке «Меньше анимаций» (остаются только затухания ≤ 150 мс).

## Review Focus

1. **BA отвечает 403 или меняет версию API.** Ожидается: v6 → запасная v4 (и для списка, и для деталей). Выдача из остальных источников не ломается, плашка «Источник недоступен». Тест в Task 5.
2. **Overpass перегружен (502/504/429).** Ожидается: перебор зеркал с задержкой. Блок «Инициативная заявка» показывает понятную ошибку, вакансии видны. Тест в Task 7.
3. **Город вне Германии или неоднозначный («Ham»).** Ожидается: подсказки только по Германии (bbox). Тест в Task 4.
4. **Поиск без вакансий (0 результатов) или без сети.** Ожидается: пустое состояние или ошибка с кнопкой «Повторить», без исключения. Тест в Task 12.
5. **Одно название компании в разных написаниях («Otto GmbH & Co. KG» и «OTTO»).** Ожидается: одна компания. Тест в Task 8.

---

## Порядок и зависимости

Tasks 1–11 — ядро без UI (TDD). Task 12 — оркестрация. Tasks 13–19 — интерфейс. Task 20 — сборка установщиков.

---

### Task 0: Инструменты и каркас проекта

**Files:**
- Create: проект Flutter в корне репозитория
- Create: `.gitignore` (+ `android/keystore/`, `dist/`, `*.jks`), `analysis_options.yaml` (flutter_lints)

- [ ] **Step 1:** Установить Flutter SDK stable в `C:\dev\flutter`, добавить его в PATH пользователя.
- [ ] **Step 2:** Установить Android command-line tools в `C:\dev\android-sdk`. Через `sdkmanager` поставить `platform-tools`, `platforms;android-35`, `build-tools;35.0.0`, затем `flutter config --android-sdk C:\dev\android-sdk` и `flutter doctor --android-licenses` (лицензии принимает пользователь).
- [ ] **Step 3:** Установить Visual Studio 2022 Build Tools с workload `Microsoft.VisualStudio.Workload.VCTools` (+ Windows SDK), а также Inno Setup 6 (через `winget`).
- [ ] **Step 4:** Выполнить `flutter doctor -v`. Ожидается: ✓ Flutter, ✓ Android toolchain, ✓ Visual Studio.
- [ ] **Step 5:** В корне выполнить `flutter create --org de.jobstellen --project-name jobstellen --platforms android,windows .`, затем `git init`. Добавить зависимости из Tech Stack в `pubspec.yaml`, указать `generate: true`.
- [ ] **Step 6:** Выполнить `flutter test` (дефолтный тест). Ожидается: PASS. Затем `flutter build windows --debug`. Ожидается: успешная сборка.
- [ ] **Step 7:** Commit: `chore: scaffold flutter project`.

### Task 1: HTTP-слой и кэш

**Files:**
- Create: `lib/core/http.dart`, `lib/core/cache_store.dart`, `lib/core/geo.dart`
- Test: `test/core/http_test.dart`, `test/core/cache_store_test.dart`, `test/core/geo_test.dart`

**Interfaces — Produces:**
- `const appUserAgent` (собирается из версии), `Dio createDio({Map<String,String> headers = const {}})`
- `class RequestLimiter { RequestLimiter(int max); Future<T> run<T>(Future<T> Function() task); }`, общий экземпляр `final globalLimiter = RequestLimiter(4);`
- `Future<T> withRetry<T>(Future<T> Function() fn, {int attempts = 3, Duration base = const Duration(seconds: 1), bool Function(Object e)? retryIf})` — экспоненциальная задержка.
- `class CacheStore { static Future<CacheStore> open({String? path}); Database get db; Future<Object?> getJson(String key); Future<void> putJson(String key, Object json, Duration ttl); Future<void> clear(); }` — таблица `cache(key TEXT PK, json TEXT, expires_at INTEGER)`. На Windows/тестах используется `databaseFactoryFfi`.
- `double haversineKm(double lat1, double lon1, double lat2, double lon2)`

- [ ] **Step 1:** Тесты:
  - `limiter never runs more than 4 at once` — 10 задач с задержкой, счётчик активных ≤ 4;
  - `withRetry retries then succeeds` — падает 2 раза, на 3-й успех, вызовов 3;
  - `withRetry respects retryIf=false` — 1 вызов;
  - `cache returns null after ttl` — put с TTL 1 мс, затем get → null;
  - `cache roundtrip` — map → тот же map;
  - `haversine Hamburg–Berlin ≈ 255 km` (±5).
- [ ] **Step 2:** `flutter test test/core`. Ожидается: FAIL (нет символов).
- [ ] **Step 3:** Реализовать. `createDio` ставит User-Agent, `Accept-Encoding: gzip`, connect 10 с, receive 15 с.
- [ ] **Step 4:** `flutter test test/core`. Ожидается: PASS.
- [ ] **Step 5:** Commit: `feat(core): http client, limiter, retry, sqlite cache`.

### Task 2: Доменные модели

**Files:**
- Create: `lib/domain/models.dart`
- Test: `test/domain/models_test.dart`

**Interfaces — Produces** (обычные immutable-классы с `copyWith`, `toJson`/`fromJson` для кэша):
- `enum VacancyType { ausbildung, praktikum }`, `enum TypeFilter { ausbildung, praktikum, both }`, `enum SourceKind { ba, arbeitnow, osm }`, `enum SortMode { rating, distance, date }`
- `enum ContactKind { email, phone, person, website }`, `enum ContactSource { vacancyText, osm, website, wikidata }`
- `class Contact { ContactKind kind; String value; String? label; ContactSource source; }` — равенство по `(kind, нормализованное value)`.
- `class CityPoint { String name; String? plz; String? state; double lat; double lon; }`
- `class Vacancy { String refId; SourceKind source; VacancyType type; String title; String? profession; String companyName; String? companyKey; double? lat; double? lon; String? address; double? distanceKm; DateTime? publishedAt; DateTime? startDate; bool payGiven; bool isTemp; bool isPrivateAgency; String url; String? description; bool detailsLoaded; }`
- `class OsmTagFilter { String key; List<String> values; }`
- `class OsmPlace { String id; String name; double lat; double lon; String? website; String? phone; String? email; String? address; String? categoryKey; }` — `categoryKey`, например `craft:bakery`.
- `enum ScoreComponent { hiring, pay, perspective, transparency, freshness, known }`
- `class ScoreResult { int total; Map<ScoreComponent,int> parts; Set<ScoreComponent> applicable; bool refined; double get stars; }` — `stars = (total / 20 * 2).round() / 2`.
- `class Insight { String key; bool positive; int count; int total; }`
- `class CompanyInfo { String wikidataId; String? description; String? industry; int? employees; String? website; String? summary; }`
- `class Company { String id; String name; double? lat; double? lon; String? address; double? distanceKm; String? website; String? categoryKey; List<Vacancy> vacancies; List<Contact> contacts; Set<SourceKind> sources; CompanyInfo? info; ScoreResult? score; List<Insight> insights; bool get hasVacancies; }`
- `class SearchQuery { String? keyword; String? professionId; CityPoint city; int radiusKm; TypeFilter types; bool includeInitiative; }`

- [ ] **Step 1:** Тесты:
  - `ScoreResult.stars` — 0→0, 47→2.5, 90→4.5, 100→5;
  - `Contact equality ignores spaces/case` — `+49 40 123` == `+4940123`, `A@B.de` == `a@b.de`;
  - `Company json roundtrip`.
- [ ] **Step 2:** Запустить тесты. Ожидается: FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** Запустить тесты. Ожидается: PASS.
- [ ] **Step 5:** Commit: `feat(domain): models`.

### Task 3: Словарь профессий и подсказки

**Files:**
- Create: `assets/data/professions.json`, `lib/domain/professions.dart`
- Test: `test/domain/professions_test.dart`

**Interfaces — Produces:**
- `class Profession { String id; String de; String ru; List<String> synonyms; List<OsmTagFilter> osm; bool praktikumField; }`
- `class Suggestion { String label; String? secondary; String queryValue; String? professionId; bool recent; }` — `queryValue` всегда немецкое.
- `class ProfessionIndex { static Future<ProfessionIndex> load(AssetBundle b); factory ProfessionIndex.fromJson(List json); List<Suggestion> suggest(String q, {List<String> recent = const [], int limit = 8}); Profession? byId(String id); void learn(Iterable<String> germanNames); List<String> learned; }`

**Данные:**
- Все признанные профессии Ausbildung по списку BIBB (~330): `de`, `ru`, 0–5 синонимов на ru/de.
- Плюс ~25 направлений практики (`praktikumField: true`): Marketing, IT/Softwareentwicklung, Pflege, Büro/Verwaltung, Handwerk, Einzelhandel, Gastronomie, Logistik, Erziehung, Medizin, Recht, Finanzen, Design, Medien, Elektrotechnik, Maschinenbau, Bau, Hotel, Tourismus, Personalwesen, Vertrieb, Labor, Sozialarbeit, Landwirtschaft, Kfz.
- `osm` заполняется хотя бы для 60 самых частых профессий. Обязательно: Koch → `amenity=restaurant|cafe`, `tourism=hotel`; Bäcker → `craft=bakery`, `shop=bakery`; MFA → `amenity=doctors|clinic`; ZFA → `amenity=dentist`; Kfz-Mechatroniker → `shop=car_repair|car`; Friseur → `shop=hairdresser`; PTA → `amenity=pharmacy`; Erzieher → `amenity=kindergarten`; Elektroniker → `craft=electrician`; Anlagenmechaniker SHK → `craft=plumber|hvac`; Kaufmann im Einzelhandel → `shop=supermarket|clothes|department_store`; Hotelfachmann → `tourism=hotel`; Fachinformatiker → `office=it|company`; Industriekaufmann → `office=company`; Steuerfachangestellter → `office=tax_advisor`; Rechtsanwaltsfachangestellter → `office=lawyer`.

**Алгоритм `suggest`:** нормализация (нижний регистр, ä→ae, ö→oe, ü→ue, ß→ss, кириллица как есть). Ранг: префиксное совпадение с `de`/`ru` (3) > префикс синонима (2) > вхождение подстроки (1) > расстояние Левенштейна ≤ 1 для запросов ≥ 4 символов (0,5). Недавние запросы, начинающиеся с q, идут первыми с `recent: true`. Затем выученные названия. Дедупликация по `queryValue`. Меньше 2 символов → только недавние.

- [ ] **Step 1:** Тесты:
  - `'пов'` → первая подсказка `queryValue == 'Koch/Köchin'`, `secondary == 'Повар'` (или наоборот по языку);
  - `'koch'` → содержит `Koch/Köchin`;
  - `'фахинф'` или `'програм'` → содержит `Fachinformatiker/in`;
  - `'bakcer'` (опечатка) → содержит `Bäcker/in`;
  - `'k'` с recent `['Koch']` → только `[Koch]`, `recent: true`;
  - `learn(['Fachkraft Küche'])`, затем `'fachkr'` → содержит `Fachkraft Küche`;
  - `limit` = 8;
  - JSON: все записи имеют непустые `de` и `ru`, id уникальны, записей ≥ 300.
- [ ] **Step 2:** Запустить. Ожидается: FAIL.
- [ ] **Step 3:** Составить `professions.json`, реализовать `ProfessionIndex`, зарегистрировать asset в `pubspec.yaml`.
- [ ] **Step 4:** Запустить. Ожидается: PASS.
- [ ] **Step 5:** Commit: `feat(domain): profession dictionary with ru/de suggestions`.

### Task 4: Photon — города и геокодирование

**Files:**
- Create: `lib/data/sources/photon_client.dart`
- Test: `test/data/photon_client_test.dart`, `test/fixtures/photon_hamburg.json`, `test/fixtures/photon_ham.json`

**Interfaces — Produces:** `class PhotonClient { PhotonClient(Dio dio, CacheStore cache); Future<List<CityPoint>> suggestCities(String q, {String lang = 'de'}); Future<CityPoint?> geocode(String text); }`

- URL: `https://photon.komoot.io/api/?q=<q>&lang=<de|en>&limit=8&layer=city&layer=postcode&bbox=5.87,47.27,15.04,55.06`.
- Результаты фильтруются по `countrycode == 'DE'`, дедупликация по name+plz. Кэш `geocode` — 30 дней.
- Фикстуры снять curl'ом.

- [ ] **Step 1:** Тесты (Dio с подменённым адаптером, отдающим фикстуру):
  - `suggestCities parses Hamburg with lat/lon`;
  - `drops non-DE features` — фикстура `photon_ham.json` содержит Францию;
  - `query sends bbox param`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 5: Клиент Bundesagentur

**Files:**
- Create: `lib/data/sources/ba_client.dart`
- Test: `test/data/ba_client_test.dart`, `test/fixtures/ba_list_ausbildung.json`, `test/fixtures/ba_list_praktikum.json`, `test/fixtures/ba_details.json`

**Interfaces:**
- Consumes: `createDio`, `withRetry`, `globalLimiter`, `CacheStore`, `Vacancy`, `CityPoint`.
- Produces:
  - `class BaPage { List<Vacancy> items; int total; }`
  - `class BaDetails { String? description; bool payGiven; bool isTemp; bool isPrivateAgency; }`
  - `class BaClient { BaClient(Dio dio, CacheStore cache); Future<BaPage> search({String? was, required CityPoint city, required int radiusKm, required VacancyType type, int page = 1, int size = 100}); Future<BaDetails> details(String refnr); static String jobUrl(String refnr); }`

**Значения:**
- База `https://rest.arbeitsagentur.de/jobboerse/jobsuche-service`, заголовок `X-API-Key: jobboerse-jobsuche`.
- Список: путь `pc/v6/jobs`, при 403/404 — `pc/v4/jobs`. Параметры `wo=<city.name>`, `umkreis`, `angebotsart` (4 = ausbildung, 34 = praktikum), `page`, `size`, `was` (если задан).
- Детали: `pc/v4/jobdetails/<base64(refnr)>`, при 403/404 — `pc/v6/jobdetails/...`.
- `jobUrl` = `https://www.arbeitsagentur.de/jobsuche/jobdetail/<refnr>`.
- Маппинг полей:
  - `companyKey ← arbeitgeberKundennummerHash`;
  - `payGiven ← verguetungsangabe != 'KEINE_ANGABEN'`;
  - lat/lon ← `stellenlokationen[0].breite/laenge`;
  - `distanceKm` — haversine от `city`;
  - `publishedAt ← datumErsteVeroeffentlichung`;
  - `startDate ← eintrittszeitraum.von`;
  - `profession ← hauptberuf`.
- Кэш: ключ `ba:list:<все параметры>`, `ba:det:<refnr>`, TTL 24 ч.

- [ ] **Step 1:** Тесты:
  - `parses ausbildung list` — число элементов, первый `companyName`, `type == ausbildung`, lat/lon, `payGiven == false` для `KEINE_ANGABEN`;
  - `sends api key header and angebotsart=34 for praktikum`;
  - `falls back to v4 on 403` — адаптер отдаёт 403 для v6;
  - `details parses description and flags`;
  - `details base64-encodes refnr` (`10000-1208821439-S` → `MTAwMDAtMTIwODgyMTQzOS1T`);
  - `second call served from cache` — адаптер вызван 1 раз.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 6: Клиент Arbeitnow

**Files:**
- Create: `lib/data/sources/arbeitnow_client.dart`
- Test: `test/data/arbeitnow_client_test.dart`, `test/fixtures/arbeitnow_page1.json`

**Interfaces:**
- Consumes: `PhotonClient.geocode`, `haversineKm`.
- Produces: `class ArbeitnowClient { ArbeitnowClient(Dio dio, CacheStore cache, PhotonClient photon); Future<List<Vacancy>> fetch({String? keyword, required CityPoint center, required int radiusKm, required TypeFilter types}); }`

**Значения:**
- `https://www.arbeitnow.com/api/job-board-api?page=N`, N = 1..5. Остановка, если `links.next == null`. Каждая страница кэшируется 24 ч.
- Тип определяется по заголовку:
  - `ausbildung` — `Ausbildung|Azubi|Auszubildende`;
  - `praktikum` — `Praktikum|Praktikant|Pflichtpraktikum|Intern(ship)?\b`;
  - остальное отбрасывается.
- `keyword` (если задан) должен встречаться в title или tags без учёта регистра.
- `location` → `geocode`. Записи вне радиуса и с неизвестной геопозицией отбрасываются. `url ← url`, `refId ← 'an:' + slug`, `description ← description` (HTML → текст), `detailsLoaded = true`.

- [ ] **Step 1:** Тесты:
  - `keeps only internship/ausbildung titles`;
  - `filters by radius` — Photon подменён, возвращает две точки: одну в радиусе, другую вне;
  - `keyword filter`;
  - `respects TypeFilter.ausbildung`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 7: Клиент Overpass

**Files:**
- Create: `lib/data/sources/overpass_client.dart`
- Test: `test/data/overpass_client_test.dart`, `test/fixtures/overpass_hamburg.json`

**Interfaces — Produces:**
- `class OverpassClient { OverpassClient(Dio dio, CacheStore cache, {List<String> mirrors = defaultMirrors}); Future<List<OsmPlace>> places({required CityPoint center, required int radiusKm, List<OsmTagFilter>? filters}); }`
- `String buildOverpassQuery(CityPoint c, int radiusM, List<OsmTagFilter> filters)`
- `const defaultMirrors = ['https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter', 'https://overpass.private.coffee/api/interpreter'];`
- `const defaultCompanyFilters` — `office=*`, `craft=*`, `company=*`, `industrial=*`, `amenity=clinic|dentist|doctors|pharmacy|kindergarten`, `healthcare=*`.

**Значения:**
- Радиус = `min(radiusKm, 15) * 1000`.
- Запрос: `[out:json][timeout:25];(nwr(around:R,lat,lon)[name][<key>(~"^(v1|v2)$")];...);out center tags 400;`. Для `*` — `[key]`.
- POST `data=<query>`. При 429/502/503/504 или таймауте — следующее зеркало после паузы 1 с, 2 с, 4 с. Если все зеркала упали — `OverpassUnavailable`.
- Кэш 24 ч по `(lat округлён до 0,01, lon, R, filters)`.
- Маппинг тегов:
  - `website|contact:website`, `phone|contact:phone`, `email|contact:email`;
  - адрес: `addr:street addr:housenumber, addr:postcode addr:city`;
  - `categoryKey` — первый найденный из `craft`, `shop`, `amenity`, `office`, `healthcare`, `tourism`, `industrial`, в виде `key:value`;
  - координаты у way/relation — из `center`.

- [ ] **Step 1:** Тесты:
  - `buildOverpassQuery caps radius at 15 km` — 40 → `around:15000`;
  - `query uses profession filters` — `craft=bakery` в строке;
  - `parses places with contacts and center`;
  - `tries next mirror on 502` — первое зеркало 502, второе ok, результат непустой;
  - `throws OverpassUnavailable when all mirrors fail`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 8: Объединение компаний

**Files:**
- Create: `lib/domain/merge.dart`
- Test: `test/domain/merge_test.dart`

**Interfaces — Produces:**
- `String normalizeCompanyName(String name)`
- `class MergeResult { List<Company> withVacancies; List<Company> initiative; }`
- `MergeResult mergeCompanies({required List<Vacancy> vacancies, required List<OsmPlace> places, required CityPoint center})`

**Правила (из спеки §6):**
- Нормализация: нижний регистр, умлауты → ae/oe/ue/ss, удалить правовые формы (`gmbh & co. kg`, `gmbh`, `mbh`, `ag`, `kg`, `ug (haftungsbeschränkt)`, `ug`, `e.k.`, `e.v.`, `co.`, `se`, `ohg`, `gbr`), пунктуацию, лишние пробелы.
- Группировка вакансий: по `companyKey`, если есть, иначе по нормализованному имени. Отдельно для каждого источника, затем BA и Arbeitnow сливаются по нормализованному имени.
- Координаты компании — от первой вакансии.
- OSM-место сливается с компанией, если нормализованные имена равны или одно содержит другое (длина ≥ 5), и расстояние < 500 м. Тогда в компанию переносятся website, контакты (`ContactSource.osm`), `categoryKey`, добавляется `SourceKind.osm`. Иначе получается отдельная компания без вакансий.
- `distanceKm` компании — от `center`.
- `Company.id`: `ba:<key>` | `an:<name>` | `osm:<id>`.

- [ ] **Step 1:** Тесты:
  - `normalize 'Otto GmbH & Co. KG' == normalize('OTTO')`;
  - `groups vacancies by companyKey`;
  - `merges OSM place within 500m and similar name` — website перенесён, `sources` содержит osm;
  - `keeps OSM place 2 km away as initiative`;
  - `merges BA and Arbeitnow same company`;
  - `does not merge short names by containment` — `'abc'` и `'abc logistik'` не сливаются.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 9: Анализ текста — плюсы, минусы, контакты

**Files:**
- Create: `lib/domain/insights.dart`, `lib/domain/contact_extractor.dart`
- Test: `test/domain/insights_test.dart`, `test/domain/contact_extractor_test.dart`, `test/fixtures/impressum_sample.html`, `test/fixtures/homepage_sample.html`

**Interfaces — Produces:**
- `const insightRules` — список `InsightRule { String key; bool positive; RegExp pattern; }`. Ключи плюсов:
  - `uebernahme`, `tarif`, `bonus_pay`, `vacation`, `ticket`, `training`, `canteen`, `homeoffice`, `device`, `pension`, `fitness`, `mentor`, `pay_given`.
  - Ключи минусов: `shifts`, `no_pay`, `temp_agency`, `private_agency`, `far`, `no_contact`, `stale`.
- `List<Insight> vacancyInsights(Vacancy v, {required int radiusKm, DateTime? now})`
  - текстовые правила работают только при `v.description != null`;
  - `pay_given` / `no_pay` — по `payGiven`;
  - `temp_agency` / `private_agency` — по флагам;
  - `stale` — `publishedAt` старше 60 дней;
  - `far` — `distanceKm > 0.75 * radiusKm`.
- `List<Insight> companyInsights(Company c, {required int radiusKm, DateTime? now})`
  - агрегирует: плюс есть, если он есть хотя бы у одной вакансии (`count` = у скольких, `total` = вакансий);
  - минус — так же;
  - `no_contact`, если `c.contacts` пуст и нет website.
- `List<Contact> extractContactsFromText(String text, ContactSource source)`:
  - e-mail, включая `[at]`/`(at)`/` at ` + `[dot]`;
  - телефоны: `+49…` / `0…`, 7–15 цифр, допускаются пробелы, `/`, `-`, `()`;
  - персоны: `(Frau|Herr) [A-ZÄÖÜ][\wäöüß-]+( [A-ZÄÖÜ][\wäöüß-]+)?` в пределах 120 символов от `Ansprechpartner|Ausbildungsleit|Personal|Recruiting|HR|Kontakt`.
- `List<Contact> extractContactsFromHtml(String html)` — текст из `html` + `mailto:` / `tel:` ссылки.
- `List<Uri> findContactPageLinks(String html, Uri base)` — ссылки, у которых href или текст совпадает с `impressum|kontakt|karriere|jobs|ausbildung`. Только того же хоста, максимум 3, Impressum первым.

- [ ] **Step 1:** Тесты:
  - `detects Übernahme and Tarif` в тексте «…gute Übernahmechancen… Vergütung nach Tarifvertrag…»;
  - `detects shifts as negative` («Schichtdienst, auch am Wochenende»);
  - `no text rules when description null` — только `no_pay`;
  - `far when 20 km of 25`;
  - `companyInsights counts temp_agency 1 of 3`;
  - `extracts obfuscated email` («bewerbung [at] firma [dot] de» → `bewerbung@firma.de`);
  - `extracts phone '040 / 123 456-7'`;
  - `extracts person near Ansprechpartner` («Ansprechpartnerin: Frau Anna Müller» → `person`, `Frau Anna Müller`);
  - `html mailto and tel`;
  - `findContactPageLinks returns impressum first and same-host only`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 10: Рейтинг

**Files:**
- Create: `lib/domain/scoring.dart`
- Test: `test/domain/scoring_test.dart`

**Interfaces — Produces:** `ScoreResult scoreCompany(Company c, {DateTime? now})`. Известность определяется по `c.info != null`. `refined` = все вакансии `detailsLoaded`.

**Правила (спека §7):**

| Компонент | Макс. | Правило |
|---|---|---|
| hiring | 25 | `min(n, 5) * 5` |
| pay | 20 | любая `payGiven` → 12; +8, если описание содержит `€`-сумму или `Tarif\|TVöD\|TV-L\|IG Metall` |
| perspective | 15 | `Übernahme\|unbefristet` в любом описании |
| transparency | 20 | website 7; есть контакт 7; любое описание > 600 символов 6 |
| freshness | 10 | свежайшая ≤ 14 дней → 10; ≤ 45 дней → 5 |
| known | 10 | `info != null` |

- **Без вакансий:** `applicable = {transparency, known}`, `total = round((transparency + known) / 30 * 100)`. С вакансиями `applicable` = все, `total` = сумма.

- [ ] **Step 1:** Тесты:
  - `OSM company with website+phone, not known → 47`;
  - `same + known → 80`;
  - `5 fresh paid vacancies with Tarif+Übernahme+long text+website+contact+known → 100`;
  - `1 vacancy, no details, 30 days old → hiring 5, pay 0, freshness 5, refined false`;
  - `perspective only from description`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 11: Wikidata и сайт компании

**Files:**
- Create: `lib/data/sources/wikidata_client.dart`, `lib/data/sources/website_scraper.dart`
- Test: `test/data/wikidata_client_test.dart`, `test/data/website_scraper_test.dart`, фикстуры `wikidata_search_otto.json`, `wikidata_entity_otto.json`, `wikipedia_summary_otto.json`

**Interfaces — Produces:**
- `class WikidataClient { WikidataClient(Dio dio, CacheStore cache); Future<CompanyInfo?> lookup(String companyName, {required String lang}); }`
  - `wbsearchentities` (`language=de`, `limit=5`) → `wbgetentities` (`props=claims|descriptions|labels|sitelinks`, `languages=de|ru`).
  - Объект принимается, если `P17 == Q183` или у `P159` (штаб-квартира) страна Q183. Если P17/P159 нет — не принимается.
  - Поля: `industry` — метка P452 (отдельный `wbgetentities`), `employees` — P1128, `website` — P856, `summary` — `https://<lang>.wikipedia.org/api/rest_v1/page/summary/<title>` по sitelink `<lang>wiki`, иначе `dewiki`.
  - Кэш 7 дней, ключ `wd:<normalizedName>:<lang>`.
- `class WebsiteScraper { WebsiteScraper(Dio dio, CacheStore cache); Future<List<Contact>> contacts(Uri website); }`
  - Главная → `findContactPageLinks` → до 3 страниц.
  - Таймаут 8 с, только `content-type` text/html, размер ≤ 1 МБ.
  - Ошибки возвращают пустой список.
  - Кэш 7 дней.

- [ ] **Step 1:** Тесты:
  - `lookup returns description, website, employees for Otto`;
  - `rejects entity without Germany`;
  - `uses ru summary when lang=ru and sitelink exists`;
  - `scraper follows impressum and extracts email` (адаптер отдаёт `homepage_sample.html`, затем `impressum_sample.html`);
  - `scraper returns [] on timeout`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 12: SearchService — сборка выдачи

**Files:**
- Create: `lib/data/search_service.dart`, `lib/data/providers.dart`
- Test: `test/data/search_service_test.dart`

**Interfaces:**
- Consumes: все клиенты (Tasks 4–7, 11), `mergeCompanies`, `companyInsights`, `scoreCompany`, `ProfessionIndex.learn`.
- Produces:
  - `enum SourceStatus { ok, failed, skipped }`
  - `class SearchOutcome { List<Company> withVacancies; List<Company> initiative; Map<SourceKind, SourceStatus> status; bool canLoadMore; int totalBa; }`
  - `class SearchService { SearchService({required BaClient ba, required ArbeitnowClient arbeitnow, required OverpassClient overpass, required WikidataClient wikidata, required WebsiteScraper scraper, required ProfessionIndex professions}); Future<SearchOutcome> run(SearchQuery q); Future<SearchOutcome> loadMore(); Future<Company> refine(Company c, {required String lang}); }`
  - `List<Company> sortCompanies(List<Company> list, SortMode mode)`:
    - rating — по `score.total` убыв., при равенстве по расстоянию;
    - distance — возр.;
    - date — по свежайшей `publishedAt` убыв., компании без даты в конце.
  - Riverpod (`providers.dart`): `cacheStoreProvider`, `dioProvider`, клиенты, `professionIndexProvider`, `searchServiceProvider`, `searchControllerProvider` (`AsyncNotifier<SearchOutcome?>` с методами `search(SearchQuery)`, `loadMore()`, `setSort(SortMode)`), `companyProvider.family(String id)` (refine + кэш).

**Логика `run`:**
1. Параллельно запускаются:
   - BA: для каждого типа из `types` — страницы 1..3 (стоп, если набрано ≥ total);
   - Arbeitnow;
   - Overpass (если `includeInitiative`). Фильтры — `osm` профессии, если `professionId` задан и у профессии есть `osm`. Иначе `defaultCompanyFilters`, а флаг `initiativeUnmatched = true` (свернуть блок в UI).
2. Ошибка источника → `status[source] = failed`, остальные продолжают работать.
3. Если BA и Arbeitnow оба упали и OSM упал или пропущен — выбрасывается `SearchFailed`.
4. `mergeCompanies` → `companyInsights` + `scoreCompany` для всех.
5. Предзагрузка: детали BA для вакансий первых 20 компаний `withVacancies` по рейтингу (через `globalLimiter`). Затем повторно insights и score, `vacancy.detailsLoaded = true`.
6. `ProfessionIndex.learn` по `profession` всех вакансий.
7. Сортировка: `withVacancies` и `initiative` сортируются раздельно.

`loadMore` — следующие 3 страницы BA каждого типа, объединение с имеющимися, пересортировка. `refine` загружает детали всех вакансий компании, Wikidata, сайт (если есть website), пересчитывает insights и score и сохраняет компанию в кэш `company:<id>` на 24 ч.

- [ ] **Step 1:** Тесты (клиенты — фейки):
  - `merges sources and splits initiative`;
  - `prefetches details for top 20 only` — у фейка BA 30 компаний, `details` вызван для вакансий 20 компаний;
  - `overpass failure keeps vacancies, status osm=failed`;
  - `BA 403 on all versions + arbeitnow ok → results, status ba=failed`;
  - `all sources fail → throws SearchFailed`;
  - `empty results → empty lists, no throw`;
  - `uses profession OSM filters when professionId has osm`;
  - `sortCompanies by date puts undated last`;
  - `refine adds wikidata info and website contacts and sets refined`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 13: Оболочка приложения — тема, языки, навигация, настройки

**Files:**
- Create:
  - `lib/main.dart`, `lib/app/app.dart`, `lib/app/theme.dart`, `lib/app/router.dart`, `lib/app/settings.dart`, `lib/app/motion.dart`;
  - `l10n.yaml`, `lib/l10n/app_ru.arb`, `lib/l10n/app_de.arb`;
  - `assets/fonts/Manrope-*.ttf` (OFL, из github.com/google/fonts) + `OFL.txt`.
- Test: `test/app/settings_test.dart`, `test/app/shell_test.dart`

**Interfaces — Produces:**
- `class AppSettings { Locale? locale; ThemeMode themeMode; bool reduceMotion; List<String> recentQueries; List<CityPoint> recentCities; }`, `settingsProvider` (Notifier, хранится в `shared_preferences`).
- `bool motionEnabled(BuildContext ctx)` — false, если `MediaQuery.disableAnimationsOf(ctx)` или `reduceMotion`.
- `Duration motion(BuildContext ctx, Duration d)` — 0 или `d`.
- `AppTheme.light()`, `AppTheme.dark()` — Material 3:
  - primary `#1E3A8A`, accent `#F59E0B`;
  - radius 20;
  - шрифт Manrope;
  - тёмная поверхность `#0F172A`.
- Маршруты `go_router`: `/search`, `/results`, `/company/:id`, `/favorites`, `/settings`.
  - Оболочка: `NavigationBar` при ширине < 900 px, `NavigationRail` при ≥ 900 px.
  - Вкладки: Поиск · Избранное · Настройки.
- Строки ARB: все тексты UI, включая ярлыки `Insight.key` (`insight_uebernahme` и т.д.), `ScoreComponent` и OSM-категории (топ-40 `categoryKey`; для остальных — сырой value).

- [ ] **Step 1:** Тесты:
  - `default locale de when system is en`;
  - `ru when system ru`;
  - `settings persist reduceMotion`;
  - `shell shows NavigationRail at 1000px and NavigationBar at 400px`;
  - `every key in app_ru.arb exists in app_de.arb`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS. `flutter run -d windows` — приложение запускается, вкладки переключаются.
- [ ] **Step 5:** Commit.

### Task 14: Экран поиска

**Files:**
- Create: `lib/features/search/search_screen.dart`, `lib/features/search/profession_field.dart`, `lib/features/search/city_field.dart`
- Test: `test/features/search_screen_test.dart`

**Interfaces:**
- Consumes: `ProfessionIndex.suggest`, `PhotonClient.suggestCities`, `settingsProvider`, `searchControllerProvider.search`.

**Поведение (спека §9, 5.1a, 5.4):**
- **Поле профессии:** `RawAutocomplete`, подсказки без сети, до 8. Строка подсказки: основной текст на языке UI, вторичный — на другом языке. Недавние помечены иконкой часов.
- **Поле города:** задержка ввода 350 мс, минимум 2 символа. Кнопка «📍 Моё местоположение» через `geolocator` (однократно; при отказе в разрешении скрыть). Координаты превращаются в ближайший город через `photon.komoot.io/reverse`.
- **Радиус:** ползунок 5–100, шаг 5.
- **Тип:** `SegmentedButton` Ausbildung / Praktikum / Оба (по умолчанию «Оба»).
- **Переключатель** «Компании без вакансий» (вкл.).
- **«Найти»** неактивна без выбранного города.
- **Недавние города** — до 5 чипов.

- [ ] **Step 1:** Тесты:
  - `typing 'пов' shows Koch suggestion`;
  - `selecting ru suggestion sets German query value`;
  - `search disabled without city`;
  - `submit calls controller with radius 25, both, includeInitiative true`;
  - `de locale labels`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 15: Экран результатов (список)

**Files:**
- Create: `lib/features/results/results_screen.dart`, `lib/features/results/company_card.dart`, `lib/features/results/star_rating.dart`, `lib/features/results/skeleton.dart`
- Test: `test/features/results_screen_test.dart`

**Поведение:**
- **Шапка:** «<профессия> · <город> · <радиус> км · <тип>», меню сортировки (`SortMode`), переключатель «список / карта».
- **Список:**
  - сначала `withVacancies`;
  - затем заголовок «Инициативная заявка (N)», сворачиваемый (свёрнут, если `initiativeUnmatched`);
  - внизу «Загрузить ещё», если `canLoadMore`.
- **Карточка:** название, звёзды + число, «N Ausbildung · M Praktikum», расстояние, до 3 чипов insights (положительные первыми). Компания без вакансий: бейдж «Инициативная заявка», вместо вакансий — категория.
- **Плашки** по `status`, если источник `failed`.
- **Состояния:** пусто → иллюстрация + «Ничего не найдено, увеличьте радиус». Ошибка (`SearchFailed`) → кнопка «Повторить».
- **Анимации** (если `motionEnabled`):
  - каскадное появление (`40 мс × index`, максимум 10 элементов, fade + slide 12 px);
  - звёзды заполняются за 400 мс;
  - нажатие — масштаб 0,97 с пружиной;
  - `Hero(tag: 'company-<id>')` на названии и аватаре;
  - во время загрузки — скелетоны с мерцанием.
- Нажатие на карточку → `/company/:id`.

- [ ] **Step 1:** Тесты:
  - `renders vacancies before initiative header`;
  - `initiative collapsed when initiativeUnmatched`;
  - `shows source failed banner`;
  - `empty state text`;
  - `retry button on SearchFailed`;
  - `no animations when disableAnimations` — pumpAndSettle сразу.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 16: Карта

**Files:**
- Create: `lib/features/results/results_map.dart`
- Test: `test/features/results_map_test.dart`

**Поведение:**
- `flutter_map`, тайлы `https://tile.openstreetmap.org/{z}/{x}/{y}.png` с `userAgentPackageName: 'de.jobstellen.app'` и надписью «© OpenStreetMap».
- Кластеризация маркеров.
- Цвет маркера:
  - ≥ 4 звезды — зелёный;
  - ≥ 2,5 — янтарный;
  - иначе — красный;
  - компании без вакансий — серый.
- Круг радиуса поиска.
- Нажатие на маркер → нижняя мини-карточка (`CompanyCard` в компактном режиме).
- Переход «список ↔ карта» — `AnimatedSwitcher` (fade-through 250 мс).
- Карта создаётся только при выборе вида «карта»; тайлы не грузятся в виде «список».

- [ ] **Step 1:** Тесты:
  - `map not built in list mode` — `find.byType(FlutterMap)` → nothing;
  - `grey marker for initiative company`;
  - `tap marker shows mini card`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 17: Страница компании

**Files:**
- Create: `lib/features/company/company_screen.dart`, `lib/features/company/score_breakdown.dart`, `lib/features/company/contacts_section.dart`, `lib/features/company/vacancy_tile.dart`
- Test: `test/features/company_screen_test.dart`

**Interfaces:**
- Consumes: `companyProvider(id)` (вызывает `refine`), `favoritesProvider` (Task 18).

**Секции (спека §9):**
- **Шапка:** Hero-аватар с инициалами, название, звёзды, категория или отрасль, расстояние, ссылка на сайт.
- **«О компании»:** `info.summary` / `description`, сотрудники, отрасль. Если данных нет — «Нет данных».
- **«Вакансии (N)»:** тип, название, дата публикации, начало. Кнопка «На arbeitsagentur.de ↗». Описание раскрывается по нажатию.
- **«Плюсы» / «Минусы»:** ярлыки из ARB, с «1 из 3», если `total > 1`.
- **«Почему такая оценка»:** раскрывающийся блок, полосы по `ScoreComponent` (только `applicable`). Подпись «Оценка по открытым данным». Если `!refined` — «предварительная».
- **«Контакты»:** иконка по `kind`, источник мелким шрифтом, кнопки «Позвонить» (`tel:`), «Написать» (`mailto:`), «Копировать». Если контактов нет — «Контакты не найдены» + кнопки «Сайт» / «Вакансия».
- **Нижняя панель:** «♡ В избранное» и выбор статуса.
- Во время `refine` — скелетоны секций. Данные списка показываются сразу.
- Все ссылки открываются через `url_launcher` во внешнем приложении.

- [ ] **Step 1:** Тесты:
  - `shows pros and cons with counts`;
  - `breakdown shows only applicable components for initiative company`;
  - `no contacts → fallback buttons`;
  - `email contact has mailto action`;
  - `preliminary label when not refined`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 18: Избранное и статусы заявок

**Files:**
- Create: `lib/features/favorites/favorites_repository.dart`, `lib/features/favorites/favorites_screen.dart`
- Test: `test/features/favorites_repository_test.dart`, `test/features/favorites_screen_test.dart`

**Interfaces — Produces:**
- `enum ApplicationStatus { interested, applied, interview, accepted, rejected }`
- `class Favorite { Company company; ApplicationStatus status; String note; DateTime statusChangedAt; DateTime refreshedAt; }`
- `class FavoritesRepository { FavoritesRepository(Database db); Future<List<Favorite>> all(); Future<void> upsert(Favorite f); Future<void> remove(String companyId); Future<bool> contains(String companyId); }` — таблица `favorites(company_id PK, company_json, status, note, status_changed_at, refreshed_at)`.
- `favoritesProvider` (AsyncNotifier). При открытии экрана — `refine` для записей с `refreshedAt` старше 24 ч, не больше 10 за раз.

**UI:**
- Секции по статусу в порядке enum, каждая сворачивается.
- Карточка: смена статуса (меню), заметка, дата смены статуса.
- Смахивание удаляет запись, есть «Отменить» в SnackBar.

- [ ] **Step 1:** Тесты:
  - `upsert then all returns item`;
  - `status change updates statusChangedAt`;
  - `refresh limited to 10 stale items`;
  - `screen groups by status`;
  - `swipe remove + undo restores`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 19: Настройки и проверка обновлений

**Files:**
- Create: `lib/features/settings/settings_screen.dart`, `lib/data/update_checker.dart`, `lib/app/config.dart`
- Test: `test/data/update_checker_test.dart`, `test/features/settings_screen_test.dart`

**Interfaces — Produces:**
- `lib/app/config.dart`: `const githubOwner = '<заполняется в Task 20>'; const githubRepo = 'jobstellen';`
- `class UpdateInfo { String version; String notes; Uri? apkUrl; Uri? exeUrl; Uri pageUrl; }`
- `class UpdateChecker { UpdateChecker(Dio dio); Future<UpdateInfo?> check(String currentVersion); }`
  - `GET https://api.github.com/repos/<owner>/<repo>/releases/latest`;
  - `tag_name` без `v`;
  - семантическое сравнение;
  - `assets[].browser_download_url` по имени `Jobstellen.apk` / `JobstellenSetup.exe`;
  - `null`, если не новее.
- `bool isNewer(String a, String b)`

**UI:**
- Язык (System / Русский / Deutsch), тема, «Меньше анимаций».
- «Очистить кэш» (`CacheStore.clear`, избранное не трогается) с подтверждением.
- «Источники данных и как считается рейтинг» — статичный текст ru/de с таблицей весов из спеки §7 и списком источников.
- Версия (`package_info_plus`).
- «Проверить обновления»:
  - диалог с notes и кнопкой «Скачать» (Android → apkUrl, Windows → exeUrl, через внешний браузер);
  - «У вас последняя версия» или ошибка сети.

- [ ] **Step 1:** Тесты:
  - `isNewer('1.2.0','1.10.0')` — 1.10.0 новее;
  - `check parses assets`;
  - `check returns null when same version`;
  - `clear cache keeps favorites`;
  - `language switch changes texts to de`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit.

### Task 20: Иконка, подпись, установщики

**Files:**
- Create: `assets/icon/icon.png` (1024², собственная простая иконка), `installer/jobstellen.iss`, `scripts/build_release.ps1`, `android/key.properties` (в .gitignore)
- Modify: `android/app/build.gradle(.kts)` (signingConfig release, `minSdk 24`, `applicationId de.jobstellen.app`, label «Jobstellen»), `windows/runner/Runner.rc` (название, версия)

- [ ] **Step 1:** Сгенерировать иконки: `flutter_launcher_icons` (dev dependency), Android adaptive + Windows `.ico`.
- [ ] **Step 2:** Создать keystore: `keytool -genkeypair -v -keystore android/keystore/jobstellen.jks -alias jobstellen -keyalg RSA -keysize 2048 -validity 10000`. Пароль генерируется и записывается в `android/key.properties`, файл в git не попадает. Сказать пользователю, где лежит keystore и что его нужно сохранить в резервной копии.
- [ ] **Step 3:** `installer/jobstellen.iss`:
  - AppId — фиксированный GUID;
  - `{autopf}\Jobstellen`;
  - ярлыки в меню «Пуск» и опционально на рабочем столе;
  - языки `russian` и `german`;
  - `OutputBaseFilename=JobstellenSetup`;
  - источник `build\windows\x64\runner\Release\*`.
- [ ] **Step 4:** `scripts/build_release.ps1`:
  1. `flutter test`;
  2. `flutter build apk --release`;
  3. `flutter build windows --release`;
  4. `ISCC installer\jobstellen.iss`;
  5. копирование в `dist\Jobstellen.apk` и `dist\JobstellenSetup.exe`.
  Скрипт останавливается при первой ошибке.
- [ ] **Step 5:** Запустить `scripts/build_release.ps1`. Ожидается: оба файла в `dist/`, все тесты PASS.
- [ ] **Step 6:** Ручная проверка Windows: установить `JobstellenSetup.exe`, запустить, выполнить поиск «Koch, Hamburg, 25 км, Оба». Ожидается: список и блок «Инициативная заявка», работает переход на карту, открывается карточка компании, переключается язык.
- [ ] **Step 7:** Ручная проверка Android: эмулятор (`sdkmanager "system-images;android-35;google_apis;x86_64"` + AVD) или телефон пользователя, `adb install dist\Jobstellen.apk`, тот же сценарий.
- [ ] **Step 8:** GitHub. Спросить пользователя, создавать ли репозиторий `jobstellen` в его аккаунте (приватный или публичный — для `releases/latest` без ключа нужен **публичный**). Только после ответа:
  - заполнить `githubOwner`, пересобрать;
  - выполнить `gh repo create` и `gh release create v1.0.0 dist/Jobstellen.apk dist/JobstellenSetup.exe`;
  - каждая публикация — только с подтверждения пользователя.
- [ ] **Step 9:** Commit: `build: release scripts and installers`.

---

## Self-review (выполнено)

- **Покрытие спеки:**
  - §5.1–5.7 → Tasks 3–7, 9, 11;
  - §6 → 8;
  - §7 → 10;
  - §8 → 9;
  - §9 → 14–19;
  - §10 → 13, 15–17;
  - §11 → 1, 12, 16;
  - §12 → 13;
  - §13 → 20;
  - обновления → 19–20;
  - Review Focus → тесты в Tasks 4, 5, 7, 8, 12.
- **Согласованность имён:** `scoreCompany`, `companyInsights`, `mergeCompanies`, `SearchOutcome`, `ProfessionIndex.suggest/learn`, `CacheStore.getJson/putJson` используются одинаково во всех задачах.
- **Замечание:** для `releases/latest` без ключа репозиторий должен быть публичным. Это вынесено в Task 20 Step 8 как вопрос пользователю.
