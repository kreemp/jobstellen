// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appTitle => 'Jobstellen';

  @override
  String get navSearch => 'Пошук';

  @override
  String get navFavorites => 'Обране';

  @override
  String get navSettings => 'Налаштування';

  @override
  String get placeholderNote => 'Цей екран ще в роботі.';

  @override
  String get actionRetry => 'Повторити';

  @override
  String get actionCancel => 'Скасувати';

  @override
  String get actionClose => 'Закрити';

  @override
  String get actionCopy => 'Копіювати';

  @override
  String get actionCopied => 'Скопійовано';

  @override
  String get actionUndo => 'Відмінити';

  @override
  String get actionDelete => 'Видалити';

  @override
  String get actionSave => 'Зберегти';

  @override
  String get actionShowMore => 'Показати більше';

  @override
  String get actionShowLess => 'Згорнути';

  @override
  String get actionOpenWebsite => 'Відкрити сайт';

  @override
  String get noData => 'Немає даних';

  @override
  String get linkOpenFailed => 'Не вдалося відкрити посилання';

  @override
  String get searchTitle => 'Ausbildung і практика поруч';

  @override
  String get searchProfessionLabel => 'Бажана вакансія або професія';

  @override
  String get searchProfessionHint => 'Наприклад, Koch або кухар';

  @override
  String get searchProfessionHelper =>
      'Можна залишити порожнім, тоді покажемо все';

  @override
  String get searchRecentQuery => 'Нещодавній запит';

  @override
  String get searchCityLabel => 'Місто або PLZ';

  @override
  String get searchCityHint => 'Hamburg або 20095';

  @override
  String get searchCityNotFound =>
      'Місто не знайдено. Перевірте написання або введіть PLZ.';

  @override
  String get searchCityError => 'Не вдалося завантажити підказки міст.';

  @override
  String get searchMyLocation => 'Моє місцеперебування';

  @override
  String get searchLocating => 'Визначаємо місцеперебування…';

  @override
  String get searchLocationFailed => 'Не вдалося визначити місцеперебування.';

  @override
  String get searchRadiusLabel => 'Радіус';

  @override
  String radiusKm(int km) {
    return '$km км';
  }

  @override
  String distanceKm(String distance) {
    return '$distance км';
  }

  @override
  String get searchTypeLabel => 'Тип місця';

  @override
  String get typeAusbildung => 'Ausbildung';

  @override
  String get typePraktikum => 'Praktikum';

  @override
  String get searchIncludeInitiative => 'Компанії без вакансій';

  @override
  String get searchIncludeInitiativeHint =>
      'Для ініціативної заявки (Initiativbewerbung)';

  @override
  String get searchSubmit => 'Знайти';

  @override
  String get searchNeedCity => 'Спочатку оберіть місто';

  @override
  String get searchRecentCities => 'Нещодавні міста';

  @override
  String get searchSubtitle =>
      'Вакансії Bundesagentur für Arbeit та Arbeitnow, а також компанії поруч з OpenStreetMap';

  @override
  String searchProfessionQueryAs(String query) {
    return 'До запиту піде: $query';
  }

  @override
  String get actionClear => 'Очистити';

  @override
  String get resultsTitle => 'Результати';

  @override
  String get resultsAnyProfession => 'Усі професії';

  @override
  String resultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count компанії',
      many: '$count компаній',
      few: '$count компанії',
      one: '$count компанія',
    );
    return '$_temp0';
  }

  @override
  String get resultsNoSearch =>
      'Оберіть місто на вкладці «Пошук», і тут з\'являться компанії.';

  @override
  String get resultsLoading => 'Шукаємо компанії…';

  @override
  String get sortLabel => 'Сортування';

  @override
  String get sortRating => 'За рейтингом';

  @override
  String get sortDistance => 'За відстанню';

  @override
  String get sortDate => 'За датою';

  @override
  String get viewList => 'Список';

  @override
  String get viewMap => 'Мапа';

  @override
  String mapNoCoords(int count) {
    return '$count без координат';
  }

  @override
  String get initiativeTitle => 'Ініціативна заявка';

  @override
  String initiativeHeader(int count) {
    return 'Ініціативна заявка ($count)';
  }

  @override
  String get initiativeExplain =>
      'Вакансій зараз немає, але можна надіслати ініціативну заявку.';

  @override
  String get initiativeUnmatched =>
      'Не підібрано за професією, показано всі компанії поруч';

  @override
  String get initiativeSearching => 'Шукаємо компанії поблизу…';

  @override
  String get loadMore => 'Завантажити ще';

  @override
  String get loadMoreFailed => 'Не вдалося завантажити ще. Спробуйте знову.';

  @override
  String vacancyCountAusbildung(int count) {
    return '$count Ausbildung';
  }

  @override
  String vacancyCountPraktikum(int count) {
    return '$count Praktikum';
  }

  @override
  String get emptyResultsTitle => 'Нічого не знайдено';

  @override
  String get emptyResultsBody =>
      'Збільште радіус або приберіть професію із запиту.';

  @override
  String get emptyResultsAction => 'Змінити пошук';

  @override
  String get searchFailedTitle => 'Пошук не вдався';

  @override
  String get searchFailedBody =>
      'Жодне джерело не відповіло. Перевірте підключення до інтернету.';

  @override
  String get sourceBa => 'Bundesagentur für Arbeit';

  @override
  String get sourceArbeitnow => 'Arbeitnow';

  @override
  String get sourceOsm => 'OpenStreetMap';

  @override
  String get sourceIhk => 'IHK Azubi-Stellenmarkt';

  @override
  String get sourceAusbildungde => 'ausbildung.de';

  @override
  String get sourceCareers => 'Сайт компанії';

  @override
  String get sourceFailedBa =>
      'Вакансії Bundesagentur für Arbeit зараз недоступні.';

  @override
  String get sourceFailedArbeitnow => 'Вакансії Arbeitnow зараз недоступні.';

  @override
  String get sourceFailedOsm => 'Компанії без вакансій тимчасово недоступні.';

  @override
  String get sourceFailedIhk =>
      'Вакансії IHK Azubi-Stellenmarkt зараз недоступні.';

  @override
  String get sourceFailedAusbildungde =>
      'Вакансії ausbildung.de зараз недоступні.';

  @override
  String get sourceFailedCareers =>
      'Вакансії з сайту компанії зараз недоступні.';

  @override
  String get mapAttribution => '© OpenStreetMap';

  @override
  String mapMissingCoordinates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count компанії без координат не показано',
      many: '$count компаній без координат не показано',
      few: '$count компанії без координат не показано',
      one: '$count компанію без координат не показано',
    );
    return '$_temp0';
  }

  @override
  String get ratingCaption => 'Оцінка за відкритими даними';

  @override
  String get ratingPreliminary => 'попередня';

  @override
  String ratingValue(String value) {
    return '$value з 5';
  }

  @override
  String get ratingWhy => 'Чому така оцінка';

  @override
  String get ratingFewerData =>
      'Мало даних: враховано лише прозорість і відомість.';

  @override
  String ratingPoints(int points, int max) {
    return '$points з $max';
  }

  @override
  String get ratingNotApplicable => 'не враховується';

  @override
  String get score_hiring => 'Активність найму';

  @override
  String get score_pay => 'Оплата';

  @override
  String get score_perspective => 'Перспектива';

  @override
  String get score_transparency => 'Прозорість';

  @override
  String get score_freshness => 'Свіжість';

  @override
  String get score_known => 'Відомість';

  @override
  String get companyAbout => 'Про компанію';

  @override
  String companyEmployees(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Працівників: $countString';
  }

  @override
  String get companyIndustry => 'Галузь';

  @override
  String companyVacancies(int count) {
    return 'Вакансії ($count)';
  }

  @override
  String get companyPros => 'Плюси';

  @override
  String get companyCons => 'Мінуси';

  @override
  String insightCount(int count, int total) {
    return '$count з $total';
  }

  @override
  String get companyContacts => 'Контакти';

  @override
  String get contactsNone => 'Контакти не знайдено';

  @override
  String get contactCall => 'Зателефонувати';

  @override
  String get contactWrite => 'Написати';

  @override
  String get contactWebsite => 'Сайт';

  @override
  String get contactSourceVacancy => 'з тексту вакансії';

  @override
  String get contactSourceOsm => 'з OpenStreetMap';

  @override
  String get contactSourceWebsite => 'із сайту компанії';

  @override
  String get contactSourceWikidata => 'з Wikidata';

  @override
  String get openVacancyBa => 'На arbeitsagentur.de';

  @override
  String get openVacancy => 'Відкрити вакансію';

  @override
  String get openVacancyIhk => 'На IHK';

  @override
  String get openVacancyAusbildungde => 'На ausbildung.de';

  @override
  String get openVacancyCareers => 'На сайті компанії';

  @override
  String get openVacancyArbeitnow => 'На Arbeitnow';

  @override
  String get vacancyAlsoOn => 'Також на:';

  @override
  String get contactVacancy => 'Вакансія';

  @override
  String get contactAddress => 'Адреса';

  @override
  String get actionBack => 'Назад';

  @override
  String get companyAttributionWikipedia =>
      'Текст: Wikipedia (CC BY-SA 4.0) · дані: Wikidata';

  @override
  String get companyAttributionWikidata => 'Дані: Wikidata';

  @override
  String vacancyPublished(String date) {
    return 'Опубліковано $date';
  }

  @override
  String vacancyStart(String date) {
    return 'Початок: $date';
  }

  @override
  String get vacancyShowDescription => 'Показати опис';

  @override
  String get vacancyHideDescription => 'Сховати опис';

  @override
  String get vacancyOriginalText => 'Текст вакансії німецькою, як в оригіналі.';

  @override
  String get companyLoadingDetails => 'Завантажуємо подробиці…';

  @override
  String get companyNotFound => 'Компанію не знайдено. Повторіть пошук.';

  @override
  String get companyDetailsFailed =>
      'Не вдалося завантажити подробиці. Показано дані зі списку.';

  @override
  String get favoriteAdd => 'До обраного';

  @override
  String get favoriteRemove => 'Прибрати з обраного';

  @override
  String get favoriteAdded => 'Додано до обраного';

  @override
  String get favoritesTitle => 'Обране';

  @override
  String get favoritesEmptyTitle => 'Поки що порожньо';

  @override
  String get favoritesEmptyBody =>
      'Натисніть ♡ на сторінці компанії, щоб зберегти її тут.';

  @override
  String get favoritesRefreshing => 'Оновлюємо застарілі дані…';

  @override
  String get statusLabel => 'Статус';

  @override
  String get statusInterested => 'Цікаво';

  @override
  String get statusApplied => 'Надіслано';

  @override
  String get statusInterview => 'Співбесіда';

  @override
  String get statusAccepted => 'Прийнято';

  @override
  String get statusRejected => 'Відмова';

  @override
  String statusChangedOn(String date) {
    return 'Статус змінено $date';
  }

  @override
  String get favoriteNote => 'Нотатка';

  @override
  String get favoriteNoteHint =>
      'Наприклад, кому ви писали і коли нагадати про себе';

  @override
  String favoriteRemoved(String name) {
    return 'Видалено з обраного: $name';
  }

  @override
  String get settingsTitle => 'Налаштування';

  @override
  String get settingsLanguage => 'Мова';

  @override
  String get settingsLanguageSystem => 'Як у системі';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get settingsTheme => 'Тема';

  @override
  String get themeSystem => 'Як у системі';

  @override
  String get themeLight => 'Світла';

  @override
  String get themeDark => 'Темна';

  @override
  String get settingsReduceMotion => 'Менше анімацій';

  @override
  String get settingsReduceMotionHint => 'Залишаються лише короткі згасання';

  @override
  String get settingsSourcesTitle => 'Джерела пошуку';

  @override
  String get settingsSourceNoteScraped =>
      'Зчитує сторінки сайту, може тимчасово не працювати';

  @override
  String get settingsSourceLastHint =>
      'Має лишитися принаймні одне джерело вакансій';

  @override
  String get settingsSourceOsmNote =>
      'Компанії без вакансій, адреси та контакти';

  @override
  String get settingsSourceCareersNote =>
      'Вакансії з сайту компанії, під час відкриття картки';

  @override
  String get settingsClearCache => 'Очистити кеш';

  @override
  String get settingsClearCacheHint => 'Обране збережеться';

  @override
  String get settingsClearCacheConfirmTitle => 'Очистити кеш?';

  @override
  String get settingsClearCacheConfirmBody =>
      'Кеш результатів пошуку та дані компаній буде видалено. Обране, збережені пошуки та чернетки листів залишаться.';

  @override
  String get settingsCacheCleared => 'Кеш очищено';

  @override
  String get settingsAbout => 'Джерела даних і як рахується рейтинг';

  @override
  String get aboutSourcesTitle => 'Джерела даних';

  @override
  String get aboutRatingTitle => 'Як рахується рейтинг';

  @override
  String get aboutRatingIntro =>
      'Рейтинг — це не відгуки людей. Він складається з відкритих даних про вакансії та компанію.';

  @override
  String get aboutWeight => 'Вага';

  @override
  String settingsVersion(String version) {
    return 'Версія $version';
  }

  @override
  String get settingsCheckUpdates => 'Перевірити оновлення';

  @override
  String get updateChecking => 'Перевіряємо…';

  @override
  String updateAvailableTitle(String version) {
    return 'Доступна версія $version';
  }

  @override
  String get updateChangelog => 'Що нового';

  @override
  String get updateDownload => 'Завантажити';

  @override
  String get updateLater => 'Пізніше';

  @override
  String get updateUpToDate => 'У вас остання версія';

  @override
  String get updateFailed =>
      'Не вдалося перевірити оновлення. Перевірте підключення до інтернету.';

  @override
  String get updateNoAsset => 'У цьому релізі немає файлу для вашого пристрою.';

  @override
  String get updateOpenPage => 'Відкрити сторінку релізу';

  @override
  String get errorNetwork => 'Немає підключення до інтернету';

  @override
  String get errorTimeout => 'Сервер не відповів вчасно';

  @override
  String get errorGeneric => 'Щось пішло не так. Спробуйте ще раз.';

  @override
  String get insight_uebernahme => 'Übernahme після навчання';

  @override
  String get insight_tarif => 'Оплата за Tarif';

  @override
  String get insight_bonus_pay => 'Weihnachtsgeld або 13-та зарплата';

  @override
  String get insight_vacation => '28+ днів відпустки';

  @override
  String get insight_ticket => 'Jobticket або Deutschlandticket';

  @override
  String get insight_training => 'Навчання та семінари';

  @override
  String get insight_canteen => 'Їдальня або доплата на харчування';

  @override
  String get insight_homeoffice => 'Homeoffice';

  @override
  String get insight_device => 'Ноутбук або планшет від компанії';

  @override
  String get insight_pension => 'Корпоративна пенсія';

  @override
  String get insight_fitness => 'Спорт і фітнес';

  @override
  String get insight_mentor => 'Наставник і зустрічі Azubi';

  @override
  String get insight_pay_given => 'Оплату вказано';

  @override
  String get insight_shifts => 'Зміни, вихідні або ночі';

  @override
  String get insight_no_pay => 'Оплату не вказано';

  @override
  String get insight_temp_agency => 'Zeitarbeit';

  @override
  String get insight_private_agency => 'Через посередника';

  @override
  String get insight_far => 'Далеко від центру пошуку';

  @override
  String get insight_no_contact => 'Немає контактів';

  @override
  String get insight_stale => 'Вакансія старша за 60 днів';

  @override
  String get osm_craft_bakery => 'Пекарня';

  @override
  String get osm_shop_bakery => 'Пекарня';

  @override
  String get osm_craft_confectionery => 'Кондитерська';

  @override
  String get osm_shop_confectionery => 'Кондитерська';

  @override
  String get osm_shop_pastry => 'Кондитерська';

  @override
  String get osm_craft_butcher => 'М\'ясна крамниця';

  @override
  String get osm_shop_butcher => 'М\'ясна крамниця';

  @override
  String get osm_craft_brewery => 'Пивоварня';

  @override
  String get osm_craft_carpenter => 'Столярна майстерня';

  @override
  String get osm_craft_electrician => 'Електромонтаж';

  @override
  String get osm_craft_plumber => 'Сантехніка';

  @override
  String get osm_craft_hvac => 'Опалення та клімат';

  @override
  String get osm_craft_painter => 'Малярна майстерня';

  @override
  String get osm_craft_roofer => 'Покрівельні роботи';

  @override
  String get osm_craft_tiler => 'Плиткові роботи';

  @override
  String get osm_craft_metal_construction => 'Металоконструкції';

  @override
  String get osm_craft_builder => 'Будівельна фірма';

  @override
  String get osm_craft_gardener => 'Озеленення та сади';

  @override
  String get osm_craft_glaziery => 'Склярська майстерня';

  @override
  String get osm_craft_stonemason => 'Каменярська майстерня';

  @override
  String get osm_craft_dental_technician => 'Зуботехнічна лабораторія';

  @override
  String get osm_craft_photographer => 'Фотостудія';

  @override
  String get osm_craft_printer => 'Друкарня';

  @override
  String get osm_craft_tailor => 'Ательє';

  @override
  String get osm_craft_jeweller => 'Ювелірна майстерня';

  @override
  String get osm_craft_yes => 'Ремісницька майстерня';

  @override
  String get osm_shop_hairdresser => 'Перукарня';

  @override
  String get osm_shop_beauty => 'Салон краси';

  @override
  String get osm_shop_optician => 'Оптика';

  @override
  String get osm_shop_hearing_aids => 'Слухові апарати';

  @override
  String get osm_shop_medical_supply => 'Медтехніка';

  @override
  String get osm_shop_car_repair => 'Автосервіс';

  @override
  String get osm_shop_car => 'Автосалон';

  @override
  String get osm_shop_bicycle => 'Веломагазин';

  @override
  String get osm_shop_supermarket => 'Супермаркет';

  @override
  String get osm_shop_convenience => 'Продуктова крамниця';

  @override
  String get osm_shop_department_store => 'Універмаг';

  @override
  String get osm_shop_clothes => 'Магазин одягу';

  @override
  String get osm_shop_florist => 'Квітковий магазин';

  @override
  String get osm_shop_books => 'Книгарня';

  @override
  String get osm_office_it => 'IT-компанія';

  @override
  String get osm_office_company => 'Офіс компанії';

  @override
  String get osm_office_lawyer => 'Адвокатська контора';

  @override
  String get osm_office_notary => 'Нотаріус';

  @override
  String get osm_office_tax_advisor => 'Податковий консультант';

  @override
  String get osm_office_insurance => 'Страхування';

  @override
  String get osm_office_financial => 'Фінансові послуги';

  @override
  String get osm_office_architect => 'Архітектурне бюро';

  @override
  String get osm_office_engineer => 'Інженерне бюро';

  @override
  String get osm_office_estate_agent => 'Агентство нерухомості';

  @override
  String get osm_office_advertising_agency => 'Рекламне агентство';

  @override
  String get osm_office_logistics => 'Логістика';

  @override
  String get osm_office_employment_agency => 'Кадрове агентство';

  @override
  String get osm_office_government => 'Державна установа';

  @override
  String get osm_office_yes => 'Офіс';

  @override
  String get osm_industrial_factory => 'Завод';

  @override
  String get osm_industrial_warehouse => 'Склад';

  @override
  String get osm_industrial_yes => 'Промислове підприємство';

  @override
  String get osm_amenity_restaurant => 'Ресторан';

  @override
  String get osm_amenity_cafe => 'Кафе';

  @override
  String get osm_amenity_fast_food => 'Фастфуд';

  @override
  String get osm_amenity_doctors => 'Лікарська практика';

  @override
  String get osm_amenity_dentist => 'Стоматологія';

  @override
  String get osm_amenity_clinic => 'Клініка';

  @override
  String get osm_amenity_hospital => 'Лікарня';

  @override
  String get osm_amenity_pharmacy => 'Аптека';

  @override
  String get osm_amenity_kindergarten => 'Дитячий садок';

  @override
  String get osm_amenity_nursing_home => 'Будинок для літніх людей';

  @override
  String get osm_amenity_veterinary => 'Ветеринарна клініка';

  @override
  String get osm_amenity_bank => 'Банк';

  @override
  String get osm_healthcare_doctor => 'Лікарська практика';

  @override
  String get osm_healthcare_dentist => 'Стоматологія';

  @override
  String get osm_healthcare_clinic => 'Клініка';

  @override
  String get osm_healthcare_hospital => 'Лікарня';

  @override
  String get osm_healthcare_pharmacy => 'Аптека';

  @override
  String get osm_healthcare_physiotherapist => 'Фізіотерапія';

  @override
  String get osm_healthcare_occupational_therapist => 'Ерготерапія';

  @override
  String get osm_healthcare_speech_therapist => 'Логопедія';

  @override
  String get osm_tourism_hotel => 'Готель';

  @override
  String get osm_tourism_guest_house => 'Гостьовий будинок';

  @override
  String get updateNotConfigured => 'Оновлення поки не налаштовано';

  @override
  String get updateNoReleases => 'Опублікованих версій поки немає';

  @override
  String get updateRateLimited =>
      'GitHub тимчасово обмежив запити. Спробуйте пізніше.';

  @override
  String get aboutRule_hiring =>
      'Скільки в компанії вакансій: що більше (до 5), то вищий бал.';

  @override
  String get aboutRule_pay =>
      'Чи вказано оплату. Додаткові бали за суму в € або тарифну сітку (Tarif, TVöD, IG Metall).';

  @override
  String get aboutRule_perspective =>
      'Чи є в тексті вакансії Übernahme, unbefristet або Übernahmegarantie.';

  @override
  String get aboutRule_transparency =>
      'Є сайт, є принаймні один контакт, опис довший за 600 символів.';

  @override
  String get aboutRule_freshness =>
      'Найсвіжіша вакансія: до 14 днів — повний бал, до 45 днів — половина.';

  @override
  String get aboutRule_known => 'Компанію знайдено у Wikidata.';

  @override
  String get aboutRatingNoVacancies =>
      'Для компаній без вакансій враховуються лише прозорість і відомість, підсумок перераховується до 100.';

  @override
  String get aboutRatingPreliminary =>
      'Попередня оцінка рахується за даними списку. Уточнена з\'являється після відкриття картки.';

  @override
  String get aboutSourcesIntro =>
      'Застосунок звертається до інтернету лише за вашою дією: під час пошуку, відкриття картки та перевірки оновлень.';

  @override
  String get aboutSrcBa =>
      'Bundesagentur für Arbeit — основні вакансії Ausbildung і Praktikum.';

  @override
  String get aboutSrcArbeitnow => 'Arbeitnow — додаткові вакансії.';

  @override
  String get aboutSrcOsm =>
      'OpenStreetMap — компанії без вакансій: адреси та контакти.';

  @override
  String get aboutSrcPhoton =>
      'Photon — підказки міст і координати. Якщо Photon не відповідає: Open-Meteo (назви міст) і Nominatim/OpenStreetMap (поштові індекси та «моє місцезнаходження»).';

  @override
  String get aboutSrcWikidata =>
      'Wikidata і Wikipedia — чим займається компанія.';

  @override
  String get aboutSrcWebsite =>
      'Сайти компаній — контакти з розділів Impressum і Kontakt.';

  @override
  String get aboutSrcIhk =>
      'IHK Azubi-Stellenmarkt — вакансії Ausbildung і Praktikum від торгово-промислових палат (зчитуються зі сторінок сайту).';

  @override
  String get aboutSrcAusbildungde =>
      'ausbildung.de — додаткові вакансії Ausbildung (зчитуються зі сторінок сайту).';

  @override
  String get aboutSrcCareers =>
      'Кар\'єрні сторінки компаній — вакансії з сайту компанії під час відкриття картки.';

  @override
  String get aboutNoAi =>
      'Жодного ШІ й особистих ключів API: рейтинг рахується за фіксованими правилами.';

  @override
  String get filterTitle => 'Фільтри';

  @override
  String get filterStartLabel => 'Початок навчання';

  @override
  String get filterStartAny => 'Будь-який';

  @override
  String get filterSchoolLabel => 'Мій атестат';

  @override
  String get filterSchoolAny => 'Не важливо';

  @override
  String get filterHint => 'Вакансії без цих даних не приховуються';

  @override
  String get savedSave => 'Зберегти пошук';

  @override
  String get savedSaved => 'Збережено';

  @override
  String get savedRemoveTooltip => 'Видалити зі збережених';

  @override
  String get savedListTitle => 'Збережені пошуки';

  @override
  String savedLastRun(String date) {
    return 'Останній запуск: $date';
  }

  @override
  String get savedNeverRun => 'Ще не запускався';

  @override
  String get savedRemove => 'Видалити';

  @override
  String savedNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нових',
      many: '$count нових',
      few: '$count нові',
      one: '$count нова',
    );
    return '$_temp0';
  }

  @override
  String get savedNewBadge => 'нове';

  @override
  String get profAbout => 'Про професію';

  @override
  String get profDuration => 'Тривалість навчання';

  @override
  String get profKind => 'Форма навчання';

  @override
  String get profWhat => 'Чим займаються в цій професії';

  @override
  String get profRequirements => 'Вимоги для вступу';

  @override
  String get profSchool => 'Яку освіту мають початківці';

  @override
  String get profPay => 'Оплата під час навчання (Німеччина)';

  @override
  String profPayState(String state) {
    return 'Оплата під час навчання ($state)';
  }

  @override
  String get profGermanTexts =>
      'Тексти німецькою — так їх публікує BERUFENET (Bundesagentur für Arbeit).';

  @override
  String get profOpenBerufenet => 'BERUFENET';

  @override
  String profNoInfo(String name) {
    return 'У BERUFENET немає відомостей про професію «$name».';
  }

  @override
  String get profFailed => 'Не вдалося завантажити відомості про професію';

  @override
  String get profLoading => 'Завантаження відомостей про професію';

  @override
  String get letterTitle => 'Anschreiben';

  @override
  String get letterKindAusbildung => 'Ausbildung';

  @override
  String get letterKindPraktikum => 'Praktikum';

  @override
  String get letterKindInitiativ => 'Initiativbewerbung';

  @override
  String get letterHint =>
      'Лист німецькою. Замініть текст у [дужках] своїми словами — чернетка зберігається для цієї компанії.';

  @override
  String get letterVacancy => 'Вакансія';

  @override
  String get letterNoVacancy => 'Без вакансії';

  @override
  String get letterReplaceTitle => 'Замінити текст?';

  @override
  String get letterReplaceBody => 'Ваші правки в листі буде втрачено.';

  @override
  String get letterReplace => 'Замінити';

  @override
  String get letterReset => 'Заново із шаблону';

  @override
  String get letterNoSender =>
      'Вкажіть свої дані — ім\'я та адреса підставляться в лист.';

  @override
  String get letterSenderTitle => 'Мої дані для листів';

  @override
  String get letterSenderHint =>
      'Зберігаються лише на цьому пристрої та підставляються в Anschreiben.';

  @override
  String get letterSenderName => 'Ім\'я та прізвище';

  @override
  String get letterSenderStreet => 'Вулиця та будинок';

  @override
  String get letterSenderPlzCity => 'Індекс і місто';

  @override
  String get letterSenderPhone => 'Телефон';

  @override
  String get letterSenderEmail => 'E-mail';

  @override
  String get letterSenderEmpty => 'Не заповнено';

  @override
  String get shareAction => 'Поділитися';

  @override
  String get shareFooter => 'Знайдено в Jobstellen';

  @override
  String get shareCopied => 'Поділитися не вдалося — текст скопійовано';

  @override
  String get savedSavedSnack => 'Пошук збережено';

  @override
  String get savedRemovedSnack => 'Пошук видалено зі збережених';

  @override
  String get typeDualesStudium => 'Duales Studium';

  @override
  String get typeAll => 'Усі типи';

  @override
  String get searchTypeHint => 'Можна обрати кілька.';

  @override
  String vacancyCountDual(int count) {
    return '$count Duales Studium';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUkrainian => 'Українська';

  @override
  String get hideAction => 'Приховати';

  @override
  String get hiddenTitle => 'Приховані компанії';

  @override
  String hiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count компаній',
      few: '$count компанії',
      one: '$count компанія',
      zero: 'Немає прихованих',
    );
    return '$_temp0';
  }

  @override
  String get hiddenEmpty =>
      'Прихованих компаній немає. Приховати компанію можна кнопкою «Приховати» на її сторінці або довгим натисканням на картку в результатах.';

  @override
  String get hiddenHint => 'Ці компанії не показуються в результатах пошуку.';

  @override
  String hiddenSince(String date) {
    return 'Прихована $date';
  }

  @override
  String get hiddenShowAgain => 'Показати';

  @override
  String hiddenDone(String name) {
    return '«$name» приховано';
  }

  @override
  String hiddenRestored(String name) {
    return '«$name» знову показується';
  }

  @override
  String hiddenInResults(int count) {
    return 'Приховано компаній: $count';
  }

  @override
  String get commuteTitle => 'Дорога';

  @override
  String get commuteLoading => 'Шукаю маршрут…';

  @override
  String get commuteNoOrigin =>
      'Вкажіть свою адресу в «Мої дані для листів» у налаштуваннях — тоді порахую дорогу.';

  @override
  String get commuteFailed => 'Не вдалося розрахувати маршрут.';

  @override
  String get commuteNone => 'Поїздок громадським транспортом не знайдено.';

  @override
  String commuteMinutes(int minutes) {
    return '$minutes хв';
  }

  @override
  String commuteHours(int hours, String minutes) {
    return '$hours год $minutes хв';
  }

  @override
  String commuteWalk(String duration) {
    return '$duration пішки';
  }

  @override
  String get commuteDirect => 'без пересадок';

  @override
  String commuteTransfers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count пересадок',
      few: '$count пересадки',
      one: '$count пересадка',
    );
    return '$_temp0';
  }

  @override
  String commuteFromHome(String address) {
    return 'Від вашої адреси: $address';
  }

  @override
  String commuteFromCenter(String city) {
    return 'Від центру пошуку ($city). Для точного розрахунку вкажіть свою адресу в налаштуваннях.';
  }

  @override
  String get commuteArrival =>
      'Прибуття до 8:00 найближчого робочого дня · Transitous';

  @override
  String get commuteOpenRoute => 'Маршрут на карті';

  @override
  String get aboutSrcTransit =>
      'Transitous — час у дорозі громадським транспортом; передаються лише координати початку й кінця поїздки.';

  @override
  String get sourceAzubi => 'azubi.de';

  @override
  String get sourceAzubiyo => 'AZUBIYO';

  @override
  String get sourceFailedAzubi => 'Вакансії azubi.de зараз недоступні.';

  @override
  String get sourceFailedAzubiyo => 'Вакансії AZUBIYO зараз недоступні.';

  @override
  String get openVacancyAzubi => 'На azubi.de';

  @override
  String get openVacancyAzubiyo => 'На AZUBIYO';

  @override
  String get aboutSrcAzubi =>
      'azubi.de — додаткові вакансії Ausbildung, Duales Studium і Praktikum (читаються зі сторінок сайту).';

  @override
  String get aboutSrcAzubiyo =>
      'AZUBIYO — додаткові вакансії Ausbildung і Duales Studium (читаються зі сторінок сайту).';

  @override
  String get syncTitle => 'Перенесення даних';

  @override
  String get syncSettingsHint => 'Між телефоном і ПК за QR-кодом, без сервера';

  @override
  String get syncIntro =>
      'Обране зі статусами й нотатками, збережені пошуки, приховані компанії, чернетки листів і ваші дані для листів передаються напряму між пристроями через Wi‑Fi, зашифрованими. Дані обох пристроїв об’єднуються, нічого не видаляється.';

  @override
  String get syncShowCode => 'Показати QR-код';

  @override
  String get syncShowCodeHint => 'Відскануйте його іншим пристроєм';

  @override
  String get syncScan => 'Сканувати QR-код';

  @override
  String get syncScanHint => 'Код, відкритий на іншому пристрої';

  @override
  String get syncPaste => 'Вставити код';

  @override
  String get syncPasteHint =>
      'Скопійований на іншому пристрої (тут немає камери для QR)';

  @override
  String get syncPasteHelp =>
      'Відкрийте QR-код на іншому пристрої, натисніть «Копіювати код» і вставте текст сюди.';

  @override
  String get syncPasteLabel => 'Код (jobstellen-sync:…)';

  @override
  String get syncPasteInvalid => 'Це не код перенесення Jobstellen.';

  @override
  String get syncConnect => 'Підключитися';

  @override
  String get syncSameWifi =>
      'Обидва пристрої мають бути в одній мережі Wi‑Fi. Гостьові мережі часто не дають пристроям бачити один одного.';

  @override
  String get syncHostHint =>
      'Відкрийте «Перенесення даних» на іншому пристрої та відскануйте цей код. Код одноразовий.';

  @override
  String get syncWaiting => 'Чекаємо на інший пристрій…';

  @override
  String get syncCopyCode => 'Копіювати код';

  @override
  String get syncCodeCopied => 'Код скопійовано';

  @override
  String get syncFirewallHint =>
      'Windows пускає телефон до ПК лише в приватній мережі. Якщо мережу позначено як «Загальнодоступна», відкрийте Параметри → Мережа й Інтернет → ваше підключення (Ethernet або Wi‑Fi) → Тип мережевого профілю → «Приватна мережа». Якщо Windows запитає про доступ до мережі, дозвольте його.';

  @override
  String get syncScanAim => 'Наведіть камеру на QR-код іншого пристрою.';

  @override
  String get syncCameraDenied =>
      'Немає доступу до камери. Дозвольте його в налаштуваннях телефона.';

  @override
  String get syncCameraFailed => 'Камера не запустилася.';

  @override
  String get syncWorking => 'Обмін даними…';

  @override
  String get syncDone => 'Готово';

  @override
  String get syncReceived => 'Додано або оновлено на цьому пристрої:';

  @override
  String get syncNothingNew =>
      'Нового для цього пристрою не було — дані вже збігалися.';

  @override
  String get syncBothHint => 'Інший пристрій теж отримав ваші дані.';

  @override
  String syncStatFavorites(int count) {
    return 'Обране: $count';
  }

  @override
  String syncStatSearches(int count) {
    return 'Збережені пошуки: $count';
  }

  @override
  String syncStatHidden(int count) {
    return 'Приховані компанії: $count';
  }

  @override
  String syncStatLetters(int count) {
    return 'Чернетки листів: $count';
  }

  @override
  String get syncStatSender => 'Дані для листів доповнено';

  @override
  String get syncClose => 'Закрити';

  @override
  String get syncTryAgain => 'Ще раз';

  @override
  String get syncNoNetwork =>
      'Немає підключення до локальної мережі. Підключіться до Wi‑Fi.';

  @override
  String get syncFailedUnreachable =>
      'Не вдалося зв’язатися з іншим пристроєм. Перевірте, що обидва в одній мережі і QR-код на ньому ще відкритий. Якщо код показує ПК з Windows, мережа на ньому має бути «Приватною» (Параметри → Мережа й Інтернет). Або навпаки: покажіть код на телефоні, натисніть «Копіювати код» і вставте його на ПК.';

  @override
  String get syncFailedRejected => 'Код застарів. Відкрийте QR-код заново.';

  @override
  String get syncFailedIncompatible =>
      'На пристроях різні версії Jobstellen. Оновіть застосунок на обох.';

  @override
  String get syncFailedBroken => 'З’єднання перервалося. Спробуйте ще раз.';

  @override
  String get syncFailedTimeout =>
      'Час очікування минув — другий пристрій не підключився.';
}
