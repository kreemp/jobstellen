# Дополнительные источники вакансий — план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Добавить в поиск IHK Azubi-Stellenmarkt и ausbildung.de, а в карточку компании — вакансии из её карьерных фидов (Personio, softgarden и т. п.). Дубли объявлений склеиваются, источники можно выключать в настройках.

**Architecture:** Три новых клиента в `lib/data/sources/` по шаблону существующих (limiter + `limitedRetry` + кэш с защитой). `SearchService` запускает IHK и ausbildung.de параллельно с BA и Arbeitnow, а карьерные фиды подключает в `refine`. Новая чистая функция склеивает одинаковые вакансии внутри компании до расчёта рейтинга. В настройках появляется набор включённых источников, который передаётся в `SearchQuery`.

**Tech Stack:** Flutter 3.50 / Dart 3.14, dio, package:html, Riverpod 3, sqflite (как в проекте).

**Spec:** `docs/superpowers/specs/2026-12-02-more-sources-design.md` (дополняет `docs/superpowers/specs/2026-12-01-jobstellen-design.md`).

## Global Constraints

- Никаких ИИ-сервисов и личных API-ключей. User-Agent: `appUserAgent` из `lib/core/http.dart`.
- Сеть только по действию пользователя. Не больше 4 параллельных запросов (`globalLimiter`).
- IHK и ausbildung.de: не больше 2 страниц результатов за поиск, запросы к одному сайту строго по очереди, пауза ≥ 1 с между ними. Кэш 24 ч.
- Карьерные фиды: только в `refine` (при открытии карточки компании). Кэш 24 ч.
- Сбой источника → его статус `failed` и плашка. Выдача остальных источников не ломается.
- ru/de: все новые строки в обоих ARB с одинаковыми ключами. Material импортируется через `package:material_ui/material_ui.dart`.
- Teilzeit/Vollzeit нигде не используются.

## Review Focus

1. **Изменилась разметка IHK или ausbildung.de (0 карточек на странице, где они ожидаются).** Ожидается: статус источника `failed` (не «0 результатов»), плашка, остальные источники работают. Тест в Tasks 2 и 3: фикстура со «сломанной» разметкой → исключение `ParseFailed`.
2. **Одно объявление в BA, IHK и ausbildung.de.** Ожидается: одна вакансия, в `links` три источника, `hiring` не завышен. Тест в Task 5.
3. **Источник выключен в настройках.** Ожидается: никаких запросов к нему, статус `skipped`. Тест в Task 5.
4. **Сайт компании без системы вакансий или с битым фидом.** Ожидается: `refine` работает как раньше, без ошибки. Тест в Task 4.
5. **Город, который IHK не находит в своих подсказках места.** Ожидается: IHK `failed` или пусто, без падения. Тест в Task 2.

---

### Task 1: Модели, настройки источников, подписи

**Files:**
- Modify: `lib/domain/models.dart`, `lib/app/settings.dart`, `lib/l10n/app_ru.arb`, `lib/l10n/app_de.arb`, `lib/l10n/labels.dart`
- Test: `test/domain/models_test.dart`, `test/app/settings_test.dart`

**Interfaces — Produces:**
- `enum SourceKind { ba, arbeitnow, osm, ihk, ausbildungde, careers }` (новые значения добавляются в конец).
- `class VacancyLink { final SourceKind source; final String url; }` (toJson/fromJson).
- `Vacancy.links: List<VacancyLink>` (по умолчанию пусто; JSON без поля читается как пустой список). Основной `url`/`source` остаются.
- `SearchQuery.sources: Set<SourceKind>` (по умолчанию все значения; JSON без поля → все).
- `AppSettings.enabledSources: Set<SourceKind>` (по умолчанию все; хранится в shared_preferences как список имён; неизвестные имена игнорируются) и `SettingsNotifier.setSourceEnabled(SourceKind, bool)`.
- `String sourceLabel(AppLocalizations l, SourceKind s)` в `labels.dart`. Подписи: «Bundesagentur für Arbeit», «Arbeitnow», «OpenStreetMap», «IHK Azubi-Stellenmarkt», «ausbildung.de», «Сайт компании» / «Firmenwebsite».

- [ ] **Step 1:** Тесты:
  - `old Vacancy json without links parses`;
  - `VacancyLink roundtrip`;
  - `SearchQuery json without sources → all`;
  - `enabledSources persists and ignores unknown names`;
  - `sourceLabel covers every SourceKind in ru and de`.
- [ ] **Step 2:** Запустить. Ожидается: FAIL.
- [ ] **Step 3:** Реализовать, регенерировать l10n.
- [ ] **Step 4:** `flutter test` и `flutter analyze`. Ожидается: PASS / clean.
- [ ] **Step 5:** Commit `feat(domain): new source kinds, vacancy links, source settings`.

### Task 2: Клиент IHK Azubi-Stellenmarkt

**Files:**
- Create: `lib/data/sources/ihk_client.dart`
- Test: `test/data/ihk_client_test.dart`, `test/fixtures/ihk_*.html` / `.json` (реальные ответы, сохранённые curl'ом)

**Interfaces:**
- Consumes: `createDio`, `globalLimiter`, `limitedRetry`, `isTransientDioError`, `CacheStore`, `haversineKm`, `Vacancy`, `CityPoint`, `PhotonClient.geocode`.
- Produces: `class IhkClient { IhkClient(Dio dio, CacheStore cache, PhotonClient photon, {Future<void> Function(Duration) delay}); Future<List<Vacancy>> search({String? keyword, required CityPoint city, required int radiusKm}); }`, а также `class ParseFailed implements Exception` (общий для HTML-источников; объявить в `lib/data/sources/html_source.dart` вместе с helper `Future<void> politePause(...)`, если удобно).

**Детали:**
- Сайт: `https://ihk-azubi-stellenmarkt.indexinternet.de/` (встраивается в meine-ausbildung-in-deutschland.de). Поиск — форма POST `such_form_v2` с полями `jobs` (ключевое слово), `geopost_id`/`id_geopost_name` (место из их подсказок), `umkreis_eo` и т. д. Исполнитель находит эндпоинт подсказок места и точный формат запроса (DevTools не нужны — достаточно разобрать HTML/JS страницы и сделать несколько curl-запросов, ≤ 1 в секунду).
- Тип всегда `ausbildung`, `source: SourceKind.ihk`, `refId: 'ihk:<anzeige id>'`, `url` — ссылка на объявление (без счётчика кликов, если можно получить прямую), `companyName`, `title`, место → `address`. Координаты: из страницы, если есть, иначе `photon.geocode('<plz> <ort>')`. Дальше 1,2 × радиус — отбросить.
- Не больше 2 страниц, по очереди, пауза ≥ 1 с. Кэш на запрос 24 ч.
- Если ожидаемый контейнер результатов не найден → `ParseFailed`. Если найден, но пуст → пустой список.

- [ ] **Step 1:** Тесты на фикстурах:
  - `parses Koch Hamburg results` (число, первое название и компания, type ausbildung, id);
  - `drops results beyond radius`;
  - `unknown city → empty list, no throw`;
  - `changed markup → ParseFailed`;
  - `at most 2 pages, sequential with ≥1 s pause` (инжектируемая delay);
  - `cache hit makes no request`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS. Одна живая проверка curl'ом: «Koch, Hamburg, 25 км», число в отчёте.
- [ ] **Step 5:** Commit `feat(data): IHK Azubi-Stellenmarkt client`.

### Task 3: Клиент ausbildung.de

**Files:**
- Create: `lib/data/sources/ausbildungde_client.dart`
- Test: `test/data/ausbildungde_client_test.dart`, `test/fixtures/ausbildungde_*.html`

**Interfaces:**
- Produces: `class AusbildungDeClient { AusbildungDeClient(Dio dio, CacheStore cache, PhotonClient photon, {Future<void> Function(Duration) delay}); Future<List<Vacancy>> search({String? keyword, required CityPoint city, required int radiusKm, required TypeFilter types}); }`. Использует `ParseFailed` из Task 2.

**Детали:**
- `GET https://www.ausbildung.de/suche/?search=<keyword>|<city>` (проверено: отдаёт HTML с карточками `data-testid="jp-title"`). Исполнитель находит параметры радиуса и пагинации и устойчивые селекторы: опираться на `data-testid`, `id="jobPostingCard-N"`, JSON-LD или ссылки, а не на хешированные CSS-классы.
- Тип по заголовку: `Praktikum|Praktikant|Pflichtpraktikum|Intern(ship)?\b` → praktikum; `Ausbildung|Azubi|Auszubildende|duales Studium|Duales Studium` → ausbildung; иначе пропустить. Учитывать `types`.
- `source: SourceKind.ausbildungde`, `refId: 'adde:<slug или id>'`, `url` — абсолютная ссылка на объявление. Координаты через `photon.geocode` (кэш), дальше 1,2 × радиус — отбросить.
- Не больше 2 страниц, по очереди, пауза ≥ 1 с, кэш 24 ч. Не найден контейнер или ни одной ожидаемой карточки на непустой странице → `ParseFailed`.

- [ ] **Step 1:** Тесты:
  - `parses cards: title, company, location, url, type`;
  - `type filter`;
  - `radius filter`;
  - `changed markup → ParseFailed`;
  - `2 pages max with pause`;
  - `cache hit no request`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS. Одна живая проверка «Koch, Hamburg».
- [ ] **Step 5:** Commit `feat(data): ausbildung.de client`.

### Task 4: Карьерные фиды компаний

**Files:**
- Create: `lib/data/sources/careers_client.dart`
- Test: `test/data/careers_client_test.dart`, `test/fixtures/personio_*.xml`, `test/fixtures/softgarden_*`

**Interfaces:**
- Consumes: `isPublicWebHost`, `webUri` (или аналог), HTML-парсинг вне UI-изолята (как в `website_scraper.dart`).
- Produces: `class CareersClient { CareersClient(Dio dio, CacheStore cache); Future<List<Vacancy>> vacancies({required Company company}); }`.

**Детали:**
- Определение системы вакансий:
  1. Сайт компании сам является фидом/ATS-хостом.
  2. Иначе на главной и до 2 страниц «karriere/jobs» есть ссылки на `*.jobs.personio.de` / `*.jobs.personio.com`, `*.softgarden.io`.
  3. Исполнитель может добавить ещё 1–2 распространённые в Германии ATS с открытым публичным фидом (например, recruitee `*.recruitee.com/api/offers`, join.com) — только с открытым фидом без ключа.
- Personio: `https://<slug>.jobs.personio.de/xml?language=de`. Softgarden: публичный JSON/RSS-фид, который найдёт исполнитель.
- Берутся только позиции с заголовком Ausbildung/Praktikum (те же регулярные выражения, что в Task 3). `source: SourceKind.careers`, `refId: 'cr:<ats>:<id>'`, `url` на объявление, `companyName` = `company.name`, координаты компании.
- Ограничения: таймаут 8 с, размер ≤ 1 МБ, только публичные хосты, без повторов, кэш 24 ч по хосту. Любая ошибка → пустой список (не бросать).

- [ ] **Step 1:** Тесты:
  - `personio xml → only Ausbildung/Praktikum vacancies`;
  - `detects personio link on homepage`;
  - `softgarden feed parsed`;
  - `no ATS → empty, ≤ 3 page requests`;
  - `broken feed → empty, no throw`;
  - `private host rejected`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat(data): company careers feeds (Personio, softgarden)`.

### Task 5: Встраивание в поиск, склейка дублей, провайдеры

**Files:**
- Create: `lib/domain/vacancy_dedupe.dart`
- Modify: `lib/data/search_service.dart`, `lib/data/providers.dart`
- Test: `test/domain/vacancy_dedupe_test.dart`, `test/data/search_service_test.dart`

**Interfaces:**
- Produces: `List<Vacancy> dedupeVacancies(List<Vacancy> vacancies)`.
  - Ключ: нормализованный заголовок (нижний регистр, без `(m/w/d)`-подобных пометок, `all genders`, годов 2025–2030, пунктуации и лишних пробелов) + тип.
  - Остаётся вакансия с наибольшим приоритетом источника: ba > ihk > ausbildungde > careers > arbeitnow. Её `links` пополняются ссылками всех склеенных (источник + url, без повторов).
  - `detailsLoaded`/`description` берутся у той, где они есть.
- `SearchService` получает `IhkClient`, `AusbildungDeClient`, `CareersClient` (обязательные параметры конструктора).
- `run`:
  - IHK и ausbildung.de запускаются параллельно с BA и Arbeitnow, только если они есть в `q.sources`; иначе статус `skipped`, запросов нет.
  - BA, Arbeitnow и OSM тоже учитывают `q.sources`.
  - Все вакансии проходят через `mergeCompanies`, затем `dedupeVacancies` по каждой компании, затем `_evaluate`.
  - Новые источники влияют на `SearchFailed`: ошибка — только когда все включённые источники вакансий упали и OSM не дал результата.
- `refine`: если `SourceKind.careers` включён, `careers.vacancies(company)` добавляется к вакансиям компании, затем склейка и пересчёт. Нужно знать включённые источники сессии; для обновления избранного — из настроек.
- `providers.dart`: провайдеры новых клиентов. `SearchNotifier.search` подставляет `settings.enabledSources` в запрос, если экран поиска не передал их явно.

- [ ] **Step 1:** Тесты:
  - `dedupe merges BA+IHK+ausbildung.de same title, keeps BA, 3 links`;
  - `different titles not merged`;
  - `hiring score counts deduped vacancies`;
  - `disabled source makes no request, status skipped`;
  - `IHK ParseFailed → status failed, others ok`;
  - `all vacancy sources failed + no OSM → SearchFailed`;
  - `refine adds careers vacancies when enabled; not when disabled`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS. Полный `flutter test`.
- [ ] **Step 5:** Commit `feat(search): IHK, ausbildung.de and careers feeds in search, vacancy dedupe`.

### Task 6: Интерфейс — переключатели источников, ссылки источников, страница «Источники»

**Files:**
- Modify: `lib/features/settings/settings_screen.dart`, `lib/features/settings/about_screen.dart`, `lib/features/company/vacancy_tile.dart`, `lib/features/results/results_screen.dart` (плашки), ARB
- Test: `test/features/settings_screen_test.dart`, `test/features/company_screen_test.dart`, `test/features/results_screen_test.dart`

**Поведение:**
- **Настройки → раздел «Источники поиска» / «Suchquellen»:** переключатель на каждый `SourceKind` с подписью из `sourceLabel` и короткой пометкой. Для IHK и ausbildung.de: «читает страницы сайта, может временно не работать» / «liest Webseiten aus, kann zeitweise ausfallen». Минимум один источник вакансий (ba/arbeitnow/ihk/ausbildungde) должен остаться включённым — последний переключатель неактивен с подсказкой.
- **Плашки «Источник недоступен»** на экране результатов для новых источников (через `sourceLabel`).
- **Вакансия на странице компании:**
  - чип источника;
  - если `links` больше одного, строка «Также на: IHK · ausbildung.de», каждая ссылка открывается во внешнем браузере (через `webUri` + `openExternal`);
  - кнопка основного перехода подписана по источнику («На arbeitsagentur.de», «На IHK», «На ausbildung.de», «На сайте компании»).
- **«Источники данных и как считается рейтинг»:** добавить три новых источника с пояснением.

- [ ] **Step 1:** Тесты:
  - `toggling a source persists`;
  - `last vacancy source cannot be disabled`;
  - `vacancy with 3 links shows also-on links and opens them`;
  - `banner for failed IHK`;
  - `about page lists new sources (ru, de)`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Реализовать.
- [ ] **Step 4:** PASS, analyze clean.
- [ ] **Step 5:** Commit `feat(ui): source toggles, vacancy source links, sources page`.

### Task 7: Версия 1.1.0 (выполняет контроллер)

- [ ] **Step 1:** `pubspec.yaml` → `version: 1.1.0+2`, `lib/app/config.dart` → `appVersion = '1.1.0'`.
- [ ] **Step 2:** Живая проверка без интерфейса: «Koch, Hamburg, 25 км» → у всех источников есть статусы, вакансии IHK и ausbildung.de в выдаче, дубли склеены. Время зафиксировать.
- [ ] **Step 3:** `scripts\build_release.ps1` → `dist\`.
- [ ] **Step 4:** Влить в main.
- [ ] **Step 5:** Обновить ветку `public` новым чистым коммитом (noreply-автор), сделать push и опубликовать релиз `v1.1.0` с обоими файлами. Проверить, что `releases/latest` отдаёт 1.1.0.
