// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Jobstellen';

  @override
  String get navSearch => 'Поиск';

  @override
  String get navFavorites => 'Избранное';

  @override
  String get navSettings => 'Настройки';

  @override
  String get placeholderNote => 'Этот экран ещё в работе.';

  @override
  String get actionRetry => 'Повторить';

  @override
  String get actionCancel => 'Отмена';

  @override
  String get actionClose => 'Закрыть';

  @override
  String get actionCopy => 'Копировать';

  @override
  String get actionCopied => 'Скопировано';

  @override
  String get actionUndo => 'Отменить';

  @override
  String get actionDelete => 'Удалить';

  @override
  String get actionSave => 'Сохранить';

  @override
  String get actionShowMore => 'Показать больше';

  @override
  String get actionShowLess => 'Свернуть';

  @override
  String get actionOpenWebsite => 'Открыть сайт';

  @override
  String get noData => 'Нет данных';

  @override
  String get linkOpenFailed => 'Не удалось открыть ссылку';

  @override
  String get searchTitle => 'Ausbildung и практика рядом';

  @override
  String get searchProfessionLabel => 'Желаемая вакансия или профессия';

  @override
  String get searchProfessionHint => 'Например, Koch или повар';

  @override
  String get searchProfessionHelper =>
      'Можно оставить пустым, тогда покажем всё';

  @override
  String get searchRecentQuery => 'Недавний запрос';

  @override
  String get searchCityLabel => 'Город или PLZ';

  @override
  String get searchCityHint => 'Hamburg или 20095';

  @override
  String get searchCityNotFound =>
      'Город не найден. Проверьте написание или введите PLZ.';

  @override
  String get searchCityError => 'Не удалось загрузить подсказки городов.';

  @override
  String get searchMyLocation => 'Моё местоположение';

  @override
  String get searchLocating => 'Определяем местоположение…';

  @override
  String get searchLocationFailed => 'Не удалось определить местоположение.';

  @override
  String get searchRadiusLabel => 'Радиус';

  @override
  String radiusKm(int km) {
    return '$km км';
  }

  @override
  String distanceKm(String distance) {
    return '$distance км';
  }

  @override
  String get searchTypeLabel => 'Тип места';

  @override
  String get typeAusbildung => 'Ausbildung';

  @override
  String get typePraktikum => 'Praktikum';

  @override
  String get searchIncludeInitiative => 'Компании без вакансий';

  @override
  String get searchIncludeInitiativeHint =>
      'Для инициативной заявки (Initiativbewerbung)';

  @override
  String get searchSubmit => 'Найти';

  @override
  String get searchNeedCity => 'Сначала выберите город';

  @override
  String get searchRecentCities => 'Недавние города';

  @override
  String get searchSubtitle =>
      'Вакансии Bundesagentur für Arbeit и Arbeitnow, а также компании рядом из OpenStreetMap';

  @override
  String searchProfessionQueryAs(String query) {
    return 'В запрос уйдёт: $query';
  }

  @override
  String get actionClear => 'Очистить';

  @override
  String get resultsTitle => 'Результаты';

  @override
  String get resultsAnyProfession => 'Все профессии';

  @override
  String resultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count компании',
      many: '$count компаний',
      few: '$count компании',
      one: '$count компания',
    );
    return '$_temp0';
  }

  @override
  String get resultsNoSearch =>
      'Выберите город на вкладке «Поиск», и здесь появятся компании.';

  @override
  String get resultsLoading => 'Ищем компании…';

  @override
  String get sortLabel => 'Сортировка';

  @override
  String get sortRating => 'По рейтингу';

  @override
  String get sortDistance => 'По расстоянию';

  @override
  String get sortDate => 'По дате';

  @override
  String get viewList => 'Список';

  @override
  String get viewMap => 'Карта';

  @override
  String mapNoCoords(int count) {
    return '$count без координат';
  }

  @override
  String get initiativeTitle => 'Инициативная заявка';

  @override
  String initiativeHeader(int count) {
    return 'Инициативная заявка ($count)';
  }

  @override
  String get initiativeExplain =>
      'Вакансий сейчас нет, но можно отправить инициативную заявку.';

  @override
  String get initiativeUnmatched =>
      'Не подобрано по профессии, показаны все компании рядом';

  @override
  String get initiativeSearching => 'Ищем компании поблизости…';

  @override
  String get loadMore => 'Загрузить ещё';

  @override
  String get loadMoreFailed => 'Не удалось загрузить ещё. Попробуйте снова.';

  @override
  String vacancyCountAusbildung(int count) {
    return '$count Ausbildung';
  }

  @override
  String vacancyCountPraktikum(int count) {
    return '$count Praktikum';
  }

  @override
  String get emptyResultsTitle => 'Ничего не найдено';

  @override
  String get emptyResultsBody =>
      'Увеличьте радиус или уберите профессию из запроса.';

  @override
  String get emptyResultsAction => 'Изменить поиск';

  @override
  String get searchFailedTitle => 'Поиск не удался';

  @override
  String get searchFailedBody =>
      'Ни один источник не ответил. Проверьте подключение к интернету.';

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
  String get sourceCareers => 'Сайт компании';

  @override
  String get sourceFailedBa =>
      'Вакансии Bundesagentur für Arbeit сейчас недоступны.';

  @override
  String get sourceFailedArbeitnow => 'Вакансии Arbeitnow сейчас недоступны.';

  @override
  String get sourceFailedOsm => 'Компании без вакансий временно недоступны.';

  @override
  String get sourceFailedIhk =>
      'Вакансии IHK Azubi-Stellenmarkt сейчас недоступны.';

  @override
  String get sourceFailedAusbildungde =>
      'Вакансии ausbildung.de сейчас недоступны.';

  @override
  String get sourceFailedCareers =>
      'Вакансии с сайта компании сейчас недоступны.';

  @override
  String get mapAttribution => '© OpenStreetMap';

  @override
  String mapMissingCoordinates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count компании без координат не показаны',
      many: '$count компаний без координат не показаны',
      few: '$count компании без координат не показаны',
      one: '$count компания без координат не показана',
    );
    return '$_temp0';
  }

  @override
  String get ratingCaption => 'Оценка по открытым данным';

  @override
  String get ratingPreliminary => 'предварительная';

  @override
  String ratingValue(String value) {
    return '$value из 5';
  }

  @override
  String get ratingWhy => 'Почему такая оценка';

  @override
  String get ratingFewerData =>
      'Мало данных: учтены только прозрачность и известность.';

  @override
  String ratingPoints(int points, int max) {
    return '$points из $max';
  }

  @override
  String get ratingNotApplicable => 'не учитывается';

  @override
  String get score_hiring => 'Активность найма';

  @override
  String get score_pay => 'Оплата';

  @override
  String get score_perspective => 'Перспектива';

  @override
  String get score_transparency => 'Прозрачность';

  @override
  String get score_freshness => 'Свежесть';

  @override
  String get score_known => 'Известность';

  @override
  String get companyAbout => 'О компании';

  @override
  String companyEmployees(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Сотрудников: $countString';
  }

  @override
  String get companyIndustry => 'Отрасль';

  @override
  String companyVacancies(int count) {
    return 'Вакансии ($count)';
  }

  @override
  String get companyPros => 'Плюсы';

  @override
  String get companyCons => 'Минусы';

  @override
  String insightCount(int count, int total) {
    return '$count из $total';
  }

  @override
  String get companyContacts => 'Контакты';

  @override
  String get contactsNone => 'Контакты не найдены';

  @override
  String get contactCall => 'Позвонить';

  @override
  String get contactWrite => 'Написать';

  @override
  String get contactWebsite => 'Сайт';

  @override
  String get contactSourceVacancy => 'из текста вакансии';

  @override
  String get contactSourceOsm => 'из OpenStreetMap';

  @override
  String get contactSourceWebsite => 'с сайта компании';

  @override
  String get contactSourceWikidata => 'из Wikidata';

  @override
  String get openVacancyBa => 'На arbeitsagentur.de';

  @override
  String get openVacancy => 'Открыть вакансию';

  @override
  String get openVacancyIhk => 'На IHK';

  @override
  String get openVacancyAusbildungde => 'На ausbildung.de';

  @override
  String get openVacancyCareers => 'На сайте компании';

  @override
  String get openVacancyArbeitnow => 'На Arbeitnow';

  @override
  String get vacancyAlsoOn => 'Также на:';

  @override
  String get contactVacancy => 'Вакансия';

  @override
  String get contactAddress => 'Адрес';

  @override
  String get actionBack => 'Назад';

  @override
  String get companyAttributionWikipedia =>
      'Текст: Wikipedia (CC BY-SA 4.0) · данные: Wikidata';

  @override
  String get companyAttributionWikidata => 'Данные: Wikidata';

  @override
  String vacancyPublished(String date) {
    return 'Опубликовано $date';
  }

  @override
  String vacancyStart(String date) {
    return 'Начало: $date';
  }

  @override
  String get vacancyShowDescription => 'Показать описание';

  @override
  String get vacancyHideDescription => 'Скрыть описание';

  @override
  String get vacancyOriginalText =>
      'Текст вакансии на немецком, как в оригинале.';

  @override
  String get companyLoadingDetails => 'Загружаем подробности…';

  @override
  String get companyNotFound => 'Компания не найдена. Повторите поиск.';

  @override
  String get companyDetailsFailed =>
      'Не удалось загрузить подробности. Показаны данные из списка.';

  @override
  String get favoriteAdd => 'В избранное';

  @override
  String get favoriteRemove => 'Убрать из избранного';

  @override
  String get favoriteAdded => 'Добавлено в избранное';

  @override
  String get favoritesTitle => 'Избранное';

  @override
  String get favoritesEmptyTitle => 'Пока пусто';

  @override
  String get favoritesEmptyBody =>
      'Нажмите ♡ на странице компании, чтобы сохранить её здесь.';

  @override
  String get favoritesRefreshing => 'Обновляем устаревшие данные…';

  @override
  String get statusLabel => 'Статус';

  @override
  String get statusInterested => 'Интересно';

  @override
  String get statusApplied => 'Отправил';

  @override
  String get statusInterview => 'Собеседование';

  @override
  String get statusAccepted => 'Принят';

  @override
  String get statusRejected => 'Отказ';

  @override
  String statusChangedOn(String date) {
    return 'Статус изменён $date';
  }

  @override
  String get favoriteNote => 'Заметка';

  @override
  String get favoriteNoteHint =>
      'Например, кому вы писали и когда напомнить о себе';

  @override
  String favoriteRemoved(String name) {
    return 'Удалено из избранного: $name';
  }

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get settingsLanguage => 'Язык';

  @override
  String get settingsLanguageSystem => 'Как в системе';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get settingsTheme => 'Тема';

  @override
  String get themeSystem => 'Как в системе';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get settingsReduceMotion => 'Меньше анимаций';

  @override
  String get settingsReduceMotionHint => 'Остаются только короткие затухания';

  @override
  String get settingsSourcesTitle => 'Источники поиска';

  @override
  String get settingsSourceNoteScraped =>
      'Читает страницы сайта, может временно не работать';

  @override
  String get settingsSourceLastHint =>
      'Должен остаться хотя бы один источник вакансий';

  @override
  String get settingsSourceOsmNote =>
      'Компании без вакансий, адреса и контакты';

  @override
  String get settingsSourceCareersNote =>
      'Вакансии с сайта компании, при открытии карточки';

  @override
  String get settingsClearCache => 'Очистить кэш';

  @override
  String get settingsClearCacheHint => 'Избранное сохранится';

  @override
  String get settingsClearCacheConfirmTitle => 'Очистить кэш?';

  @override
  String get settingsClearCacheConfirmBody =>
      'Кэш результатов поиска и данные компаний будут удалены. Избранное, сохранённые поиски и черновики писем останутся.';

  @override
  String get settingsCacheCleared => 'Кэш очищен';

  @override
  String get settingsAbout => 'Источники данных и как считается рейтинг';

  @override
  String get aboutSourcesTitle => 'Источники данных';

  @override
  String get aboutRatingTitle => 'Как считается рейтинг';

  @override
  String get aboutRatingIntro =>
      'Рейтинг — это не отзывы людей. Он собирается из открытых данных о вакансиях и компании.';

  @override
  String get aboutWeight => 'Вес';

  @override
  String settingsVersion(String version) {
    return 'Версия $version';
  }

  @override
  String get settingsCheckUpdates => 'Проверить обновления';

  @override
  String get updateChecking => 'Проверяем…';

  @override
  String updateAvailableTitle(String version) {
    return 'Доступна версия $version';
  }

  @override
  String get updateChangelog => 'Что нового';

  @override
  String get updateDownload => 'Скачать';

  @override
  String get updateLater => 'Позже';

  @override
  String get updateUpToDate => 'У вас последняя версия';

  @override
  String get updateFailed =>
      'Не удалось проверить обновления. Проверьте подключение к интернету.';

  @override
  String get updateNoAsset => 'В этом релизе нет файла для вашего устройства.';

  @override
  String get updateOpenPage => 'Открыть страницу релиза';

  @override
  String get errorNetwork => 'Нет подключения к интернету';

  @override
  String get errorTimeout => 'Сервер не ответил вовремя';

  @override
  String get errorGeneric => 'Что-то пошло не так. Попробуйте ещё раз.';

  @override
  String get insight_uebernahme => 'Übernahme после обучения';

  @override
  String get insight_tarif => 'Оплата по Tarif';

  @override
  String get insight_bonus_pay => 'Weihnachtsgeld или 13-я зарплата';

  @override
  String get insight_vacation => '28+ дней отпуска';

  @override
  String get insight_ticket => 'Jobticket или Deutschlandticket';

  @override
  String get insight_training => 'Обучение и семинары';

  @override
  String get insight_canteen => 'Столовая или доплата на еду';

  @override
  String get insight_homeoffice => 'Homeoffice';

  @override
  String get insight_device => 'Ноутбук или планшет от компании';

  @override
  String get insight_pension => 'Корпоративная пенсия';

  @override
  String get insight_fitness => 'Спорт и фитнес';

  @override
  String get insight_mentor => 'Наставник и Azubi-встречи';

  @override
  String get insight_pay_given => 'Оплата указана';

  @override
  String get insight_shifts => 'Смены, выходные или ночи';

  @override
  String get insight_no_pay => 'Оплата не указана';

  @override
  String get insight_temp_agency => 'Zeitarbeit';

  @override
  String get insight_private_agency => 'Через посредника';

  @override
  String get insight_far => 'Далеко от центра поиска';

  @override
  String get insight_no_contact => 'Нет контактов';

  @override
  String get insight_stale => 'Вакансия старше 60 дней';

  @override
  String get osm_craft_bakery => 'Пекарня';

  @override
  String get osm_shop_bakery => 'Пекарня';

  @override
  String get osm_craft_confectionery => 'Кондитерская';

  @override
  String get osm_shop_confectionery => 'Кондитерская';

  @override
  String get osm_shop_pastry => 'Кондитерская';

  @override
  String get osm_craft_butcher => 'Мясная лавка';

  @override
  String get osm_shop_butcher => 'Мясная лавка';

  @override
  String get osm_craft_brewery => 'Пивоварня';

  @override
  String get osm_craft_carpenter => 'Столярная мастерская';

  @override
  String get osm_craft_electrician => 'Электромонтаж';

  @override
  String get osm_craft_plumber => 'Сантехника';

  @override
  String get osm_craft_hvac => 'Отопление и климат';

  @override
  String get osm_craft_painter => 'Малярная мастерская';

  @override
  String get osm_craft_roofer => 'Кровельные работы';

  @override
  String get osm_craft_tiler => 'Плиточные работы';

  @override
  String get osm_craft_metal_construction => 'Металлоконструкции';

  @override
  String get osm_craft_builder => 'Строительная фирма';

  @override
  String get osm_craft_gardener => 'Озеленение и сады';

  @override
  String get osm_craft_glaziery => 'Стекольная мастерская';

  @override
  String get osm_craft_stonemason => 'Каменная мастерская';

  @override
  String get osm_craft_dental_technician => 'Зуботехническая лаборатория';

  @override
  String get osm_craft_photographer => 'Фотостудия';

  @override
  String get osm_craft_printer => 'Типография';

  @override
  String get osm_craft_tailor => 'Ателье';

  @override
  String get osm_craft_jeweller => 'Ювелирная мастерская';

  @override
  String get osm_craft_yes => 'Ремесленная мастерская';

  @override
  String get osm_shop_hairdresser => 'Парикмахерская';

  @override
  String get osm_shop_beauty => 'Салон красоты';

  @override
  String get osm_shop_optician => 'Оптика';

  @override
  String get osm_shop_hearing_aids => 'Слуховые аппараты';

  @override
  String get osm_shop_medical_supply => 'Медтехника';

  @override
  String get osm_shop_car_repair => 'Автосервис';

  @override
  String get osm_shop_car => 'Автосалон';

  @override
  String get osm_shop_bicycle => 'Веломагазин';

  @override
  String get osm_shop_supermarket => 'Супермаркет';

  @override
  String get osm_shop_convenience => 'Продуктовый магазин';

  @override
  String get osm_shop_department_store => 'Универмаг';

  @override
  String get osm_shop_clothes => 'Магазин одежды';

  @override
  String get osm_shop_florist => 'Цветочный магазин';

  @override
  String get osm_shop_books => 'Книжный магазин';

  @override
  String get osm_office_it => 'IT-компания';

  @override
  String get osm_office_company => 'Офис компании';

  @override
  String get osm_office_lawyer => 'Адвокатская контора';

  @override
  String get osm_office_notary => 'Нотариус';

  @override
  String get osm_office_tax_advisor => 'Налоговый консультант';

  @override
  String get osm_office_insurance => 'Страхование';

  @override
  String get osm_office_financial => 'Финансовые услуги';

  @override
  String get osm_office_architect => 'Архитектурное бюро';

  @override
  String get osm_office_engineer => 'Инженерное бюро';

  @override
  String get osm_office_estate_agent => 'Агентство недвижимости';

  @override
  String get osm_office_advertising_agency => 'Рекламное агентство';

  @override
  String get osm_office_logistics => 'Логистика';

  @override
  String get osm_office_employment_agency => 'Кадровое агентство';

  @override
  String get osm_office_government => 'Госучреждение';

  @override
  String get osm_office_yes => 'Офис';

  @override
  String get osm_industrial_factory => 'Завод';

  @override
  String get osm_industrial_warehouse => 'Склад';

  @override
  String get osm_industrial_yes => 'Промышленное предприятие';

  @override
  String get osm_amenity_restaurant => 'Ресторан';

  @override
  String get osm_amenity_cafe => 'Кафе';

  @override
  String get osm_amenity_fast_food => 'Фастфуд';

  @override
  String get osm_amenity_doctors => 'Врачебная практика';

  @override
  String get osm_amenity_dentist => 'Стоматология';

  @override
  String get osm_amenity_clinic => 'Клиника';

  @override
  String get osm_amenity_hospital => 'Больница';

  @override
  String get osm_amenity_pharmacy => 'Аптека';

  @override
  String get osm_amenity_kindergarten => 'Детский сад';

  @override
  String get osm_amenity_nursing_home => 'Дом престарелых';

  @override
  String get osm_amenity_veterinary => 'Ветеринарная клиника';

  @override
  String get osm_amenity_bank => 'Банк';

  @override
  String get osm_healthcare_doctor => 'Врачебная практика';

  @override
  String get osm_healthcare_dentist => 'Стоматология';

  @override
  String get osm_healthcare_clinic => 'Клиника';

  @override
  String get osm_healthcare_hospital => 'Больница';

  @override
  String get osm_healthcare_pharmacy => 'Аптека';

  @override
  String get osm_healthcare_physiotherapist => 'Физиотерапия';

  @override
  String get osm_healthcare_occupational_therapist => 'Эрготерапия';

  @override
  String get osm_healthcare_speech_therapist => 'Логопедия';

  @override
  String get osm_tourism_hotel => 'Отель';

  @override
  String get osm_tourism_guest_house => 'Гостевой дом';

  @override
  String get updateNotConfigured => 'Обновления пока не настроены';

  @override
  String get updateNoReleases => 'Опубликованных версий пока нет';

  @override
  String get updateRateLimited =>
      'GitHub временно ограничил запросы. Попробуйте позже.';

  @override
  String get aboutRule_hiring =>
      'Сколько у компании вакансий: чем больше (до 5), тем выше балл.';

  @override
  String get aboutRule_pay =>
      'Указана ли оплата. Дополнительные баллы за сумму в € или тарифную сетку (Tarif, TVöD, IG Metall).';

  @override
  String get aboutRule_perspective =>
      'Есть ли в тексте вакансии Übernahme, unbefristet или Übernahmegarantie.';

  @override
  String get aboutRule_transparency =>
      'Есть сайт, есть хотя бы один контакт, описание длиннее 600 символов.';

  @override
  String get aboutRule_freshness =>
      'Самая свежая вакансия: до 14 дней — полный балл, до 45 дней — половина.';

  @override
  String get aboutRule_known => 'Компания найдена в Wikidata.';

  @override
  String get aboutRatingNoVacancies =>
      'Для компаний без вакансий учитываются только прозрачность и известность, итог пересчитывается к 100.';

  @override
  String get aboutRatingPreliminary =>
      'Предварительная оценка считается по данным списка. Уточнённая появляется после открытия карточки.';

  @override
  String get aboutSourcesIntro =>
      'Приложение обращается в интернет только по вашему действию: при поиске, открытии карточки и проверке обновлений.';

  @override
  String get aboutSrcBa =>
      'Bundesagentur für Arbeit — основные вакансии Ausbildung и Praktikum.';

  @override
  String get aboutSrcArbeitnow => 'Arbeitnow — дополнительные вакансии.';

  @override
  String get aboutSrcOsm =>
      'OpenStreetMap — компании без вакансий: адреса и контакты.';

  @override
  String get aboutSrcPhoton =>
      'Photon — подсказки городов и координаты. Если Photon не отвечает: Open-Meteo (названия городов) и Nominatim/OpenStreetMap (почтовые индексы и «моё местоположение»).';

  @override
  String get aboutSrcWikidata =>
      'Wikidata и Wikipedia — чем занимается компания.';

  @override
  String get aboutSrcWebsite =>
      'Сайты компаний — контакты из разделов Impressum и Kontakt.';

  @override
  String get aboutSrcIhk =>
      'IHK Azubi-Stellenmarkt — вакансии Ausbildung и Praktikum от торгово-промышленных палат (читаются со страниц сайта).';

  @override
  String get aboutSrcAusbildungde =>
      'ausbildung.de — дополнительные вакансии Ausbildung (читаются со страниц сайта).';

  @override
  String get aboutSrcCareers =>
      'Карьерные страницы компаний — вакансии с сайта компании при открытии карточки.';

  @override
  String get aboutNoAi =>
      'Нет ИИ и личных ключей API: рейтинг считается по фиксированным правилам.';

  @override
  String get filterTitle => 'Фильтры';

  @override
  String get filterStartLabel => 'Начало обучения';

  @override
  String get filterStartAny => 'Любое';

  @override
  String get filterSchoolLabel => 'Мой аттестат';

  @override
  String get filterSchoolAny => 'Не важно';

  @override
  String get filterHint => 'Вакансии без этих данных не скрываются';

  @override
  String get savedSave => 'Сохранить поиск';

  @override
  String get savedSaved => 'Сохранено';

  @override
  String get savedRemoveTooltip => 'Удалить из сохранённых';

  @override
  String get savedListTitle => 'Сохранённые поиски';

  @override
  String savedLastRun(String date) {
    return 'Последний запуск: $date';
  }

  @override
  String get savedNeverRun => 'Ещё не запускался';

  @override
  String get savedRemove => 'Удалить';

  @override
  String savedNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых',
      one: '$count новая',
    );
    return '$_temp0';
  }

  @override
  String get savedNewBadge => 'новое';

  @override
  String get profAbout => 'О профессии';

  @override
  String get profDuration => 'Длительность обучения';

  @override
  String get profKind => 'Форма обучения';

  @override
  String get profWhat => 'Что делают в этой профессии';

  @override
  String get profRequirements => 'Требования для поступления';

  @override
  String get profSchool => 'Какое образование у начинающих';

  @override
  String get profPay => 'Оплата во время обучения (Германия)';

  @override
  String profPayState(String state) {
    return 'Оплата во время обучения ($state)';
  }

  @override
  String get profGermanTexts =>
      'Тексты на немецком — так их публикует BERUFENET (Bundesagentur für Arbeit).';

  @override
  String get profOpenBerufenet => 'BERUFENET';

  @override
  String profNoInfo(String name) {
    return 'В BERUFENET нет сведений о профессии «$name».';
  }

  @override
  String get profFailed => 'Не удалось загрузить сведения о профессии';

  @override
  String get profLoading => 'Загрузка сведений о профессии';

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
      'Письмо на немецком. Замените текст в [скобках] своими словами — черновик сохраняется для этой компании.';

  @override
  String get letterVacancy => 'Вакансия';

  @override
  String get letterNoVacancy => 'Без вакансии';

  @override
  String get letterReplaceTitle => 'Заменить текст?';

  @override
  String get letterReplaceBody => 'Ваши правки в письме будут потеряны.';

  @override
  String get letterReplace => 'Заменить';

  @override
  String get letterReset => 'Заново из шаблона';

  @override
  String get letterNoSender =>
      'Укажите свои данные — имя и адрес подставятся в письмо.';

  @override
  String get letterSenderTitle => 'Мои данные для писем';

  @override
  String get letterSenderHint =>
      'Хранятся только на этом устройстве и подставляются в Anschreiben.';

  @override
  String get letterSenderName => 'Имя и фамилия';

  @override
  String get letterSenderStreet => 'Улица и дом';

  @override
  String get letterSenderPlzCity => 'Индекс и город';

  @override
  String get letterSenderPhone => 'Телефон';

  @override
  String get letterSenderEmail => 'E-mail';

  @override
  String get letterSenderEmpty => 'Не заполнено';

  @override
  String get shareAction => 'Поделиться';

  @override
  String get shareFooter => 'Найдено в Jobstellen';

  @override
  String get shareCopied => 'Поделиться не удалось — текст скопирован';

  @override
  String get savedSavedSnack => 'Поиск сохранён';

  @override
  String get savedRemovedSnack => 'Поиск удалён из сохранённых';

  @override
  String get typeDualesStudium => 'Duales Studium';

  @override
  String get typeAll => 'Все типы';

  @override
  String get searchTypeHint => 'Можно выбрать несколько.';

  @override
  String vacancyCountDual(int count) {
    return '$count Duales Studium';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUkrainian => 'Українська';

  @override
  String get hideAction => 'Скрыть';

  @override
  String get hiddenTitle => 'Скрытые компании';

  @override
  String hiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count компаний',
      few: '$count компании',
      one: '$count компания',
      zero: 'Нет скрытых',
    );
    return '$_temp0';
  }

  @override
  String get hiddenEmpty =>
      'Скрытых компаний нет. Скрыть компанию можно кнопкой «Скрыть» на её странице или долгим нажатием на карточку в результатах.';

  @override
  String get hiddenHint => 'Эти компании не показываются в результатах поиска.';

  @override
  String hiddenSince(String date) {
    return 'Скрыта $date';
  }

  @override
  String get hiddenShowAgain => 'Показать';

  @override
  String hiddenDone(String name) {
    return '«$name» скрыта';
  }

  @override
  String hiddenRestored(String name) {
    return '«$name» снова показывается';
  }

  @override
  String hiddenInResults(int count) {
    return 'Скрыто компаний: $count';
  }

  @override
  String get commuteTitle => 'Дорога';

  @override
  String get commuteLoading => 'Считаю маршрут…';

  @override
  String get commuteNoOrigin =>
      'Укажите свой адрес в «Мои данные для писем» в настройках — тогда посчитаю дорогу.';

  @override
  String get commuteFailed => 'Не удалось рассчитать маршрут.';

  @override
  String get commuteNone => 'Поездок на общественном транспорте не найдено.';

  @override
  String commuteMinutes(int minutes) {
    return '$minutes мин';
  }

  @override
  String commuteHours(int hours, String minutes) {
    return '$hours ч $minutes мин';
  }

  @override
  String commuteWalk(String duration) {
    return '$duration пешком';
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
    return 'От вашего адреса: $address';
  }

  @override
  String commuteFromCenter(String city) {
    return 'От центра поиска ($city). Для точного расчёта укажите свой адрес в настройках.';
  }

  @override
  String get commuteArrival =>
      'Прибытие к 8:00 в ближайший будний день · Transitous';

  @override
  String get commuteOpenRoute => 'Маршрут на карте';

  @override
  String get aboutSrcTransit =>
      'Transitous — время в пути на общественном транспорте; передаются только координаты начала и конца поездки.';

  @override
  String get sourceAzubi => 'azubi.de';

  @override
  String get sourceAzubiyo => 'AZUBIYO';

  @override
  String get sourceFailedAzubi => 'Вакансии azubi.de сейчас недоступны.';

  @override
  String get sourceFailedAzubiyo => 'Вакансии AZUBIYO сейчас недоступны.';

  @override
  String get openVacancyAzubi => 'На azubi.de';

  @override
  String get openVacancyAzubiyo => 'На AZUBIYO';

  @override
  String get aboutSrcAzubi =>
      'azubi.de — дополнительные вакансии Ausbildung, Duales Studium и Praktikum (читаются со страниц сайта).';

  @override
  String get aboutSrcAzubiyo =>
      'AZUBIYO — дополнительные вакансии Ausbildung и Duales Studium (читаются со страниц сайта).';

  @override
  String get syncTitle => 'Перенос данных';

  @override
  String get syncSettingsHint => 'Между телефоном и ПК по QR-коду, без сервера';

  @override
  String get syncIntro =>
      'Избранное со статусами и заметками, сохранённые поиски, скрытые компании, черновики писем и ваши данные для писем передаются напрямую между устройствами по Wi‑Fi, зашифрованными. Данные обоих устройств объединяются, ничего не удаляется.';

  @override
  String get syncShowCode => 'Показать QR-код';

  @override
  String get syncShowCodeHint => 'Отсканируйте его другим устройством';

  @override
  String get syncScan => 'Сканировать QR-код';

  @override
  String get syncScanHint => 'Код, открытый на другом устройстве';

  @override
  String get syncPaste => 'Вставить код';

  @override
  String get syncPasteHint =>
      'Скопированный на другом устройстве (здесь нет камеры для QR)';

  @override
  String get syncPasteHelp =>
      'Откройте QR-код на другом устройстве, нажмите «Копировать код» и передайте текст сюда.';

  @override
  String get syncPasteLabel => 'Код (jobstellen-sync:…)';

  @override
  String get syncPasteInvalid => 'Это не код переноса Jobstellen.';

  @override
  String get syncConnect => 'Подключиться';

  @override
  String get syncSameWifi =>
      'Оба устройства должны быть в одной сети Wi‑Fi. Гостевые сети часто не дают устройствам видеть друг друга.';

  @override
  String get syncHostHint =>
      'Откройте «Перенос данных» на другом устройстве и отсканируйте этот код. Код одноразовый.';

  @override
  String get syncWaiting => 'Ждём другое устройство…';

  @override
  String get syncCopyCode => 'Копировать код';

  @override
  String get syncCodeCopied => 'Код скопирован';

  @override
  String get syncFirewallHint =>
      'Windows пускает телефон к ПК только в частной сети. Если сеть отмечена как «Общедоступная», откройте Параметры → Сеть и Интернет → ваше подключение (Ethernet или Wi‑Fi) → Тип сетевого профиля → «Частная сеть». Если Windows спросит про доступ к сети, разрешите его.';

  @override
  String get syncScanAim => 'Наведите камеру на QR-код другого устройства.';

  @override
  String get syncCameraDenied =>
      'Нет доступа к камере. Разрешите его в настройках телефона.';

  @override
  String get syncCameraFailed => 'Камера не запустилась.';

  @override
  String get syncWorking => 'Обмен данными…';

  @override
  String get syncDone => 'Готово';

  @override
  String get syncReceived => 'Добавлено или обновлено на этом устройстве:';

  @override
  String get syncNothingNew =>
      'Нового для этого устройства не было — данные уже совпадали.';

  @override
  String get syncBothHint => 'Другое устройство тоже получило ваши данные.';

  @override
  String syncStatFavorites(int count) {
    return 'Избранное: $count';
  }

  @override
  String syncStatSearches(int count) {
    return 'Сохранённые поиски: $count';
  }

  @override
  String syncStatHidden(int count) {
    return 'Скрытые компании: $count';
  }

  @override
  String syncStatLetters(int count) {
    return 'Черновики писем: $count';
  }

  @override
  String get syncStatSender => 'Данные для писем дополнены';

  @override
  String get syncClose => 'Закрыть';

  @override
  String get syncTryAgain => 'Ещё раз';

  @override
  String get syncNoNetwork =>
      'Нет подключения к локальной сети. Подключитесь к Wi‑Fi.';

  @override
  String get syncFailedUnreachable =>
      'Не удалось связаться с другим устройством. Проверьте, что оба в одной сети и QR-код на нём ещё открыт. Если код показывает ПК с Windows, сеть на нём должна быть «Частной» (Параметры → Сеть и Интернет). Или наоборот: покажите код на телефоне, нажмите «Копировать код» и вставьте его на ПК.';

  @override
  String get syncFailedRejected => 'Код устарел. Откройте QR-код заново.';

  @override
  String get syncFailedIncompatible =>
      'На устройствах разные версии Jobstellen. Обновите приложение на обоих.';

  @override
  String get syncFailedBroken => 'Соединение прервалось. Попробуйте ещё раз.';

  @override
  String get syncFailedTimeout =>
      'Время ожидания истекло — второе устройство не подключилось.';
}
