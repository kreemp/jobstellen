// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_uk.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('ru'),
    Locale('uk'),
  ];

  /// App name; not translated
  ///
  /// In ru, this message translates to:
  /// **'Jobstellen'**
  String get appTitle;

  /// Navigation tab
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get navSearch;

  /// Navigation tab
  ///
  /// In ru, this message translates to:
  /// **'Избранное'**
  String get navFavorites;

  /// Navigation tab
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get navSettings;

  /// Temporary placeholder screens
  ///
  /// In ru, this message translates to:
  /// **'Этот экран ещё в работе.'**
  String get placeholderNote;

  /// No description provided for @actionRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get actionRetry;

  /// No description provided for @actionCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get actionCancel;

  /// No description provided for @actionClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get actionClose;

  /// No description provided for @actionCopy.
  ///
  /// In ru, this message translates to:
  /// **'Копировать'**
  String get actionCopy;

  /// Snackbar after copying
  ///
  /// In ru, this message translates to:
  /// **'Скопировано'**
  String get actionCopied;

  /// No description provided for @actionUndo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get actionUndo;

  /// No description provided for @actionDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get actionDelete;

  /// No description provided for @actionSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get actionSave;

  /// No description provided for @actionShowMore.
  ///
  /// In ru, this message translates to:
  /// **'Показать больше'**
  String get actionShowMore;

  /// No description provided for @actionShowLess.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть'**
  String get actionShowLess;

  /// No description provided for @actionOpenWebsite.
  ///
  /// In ru, this message translates to:
  /// **'Открыть сайт'**
  String get actionOpenWebsite;

  /// No description provided for @noData.
  ///
  /// In ru, this message translates to:
  /// **'Нет данных'**
  String get noData;

  /// No description provided for @linkOpenFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть ссылку'**
  String get linkOpenFailed;

  /// Search screen heading
  ///
  /// In ru, this message translates to:
  /// **'Ausbildung и практика рядом'**
  String get searchTitle;

  /// No description provided for @searchProfessionLabel.
  ///
  /// In ru, this message translates to:
  /// **'Желаемая вакансия или профессия'**
  String get searchProfessionLabel;

  /// No description provided for @searchProfessionHint.
  ///
  /// In ru, this message translates to:
  /// **'Например, Koch или повар'**
  String get searchProfessionHint;

  /// No description provided for @searchProfessionHelper.
  ///
  /// In ru, this message translates to:
  /// **'Можно оставить пустым, тогда покажем всё'**
  String get searchProfessionHelper;

  /// Marks a recent query in suggestions
  ///
  /// In ru, this message translates to:
  /// **'Недавний запрос'**
  String get searchRecentQuery;

  /// No description provided for @searchCityLabel.
  ///
  /// In ru, this message translates to:
  /// **'Город или PLZ'**
  String get searchCityLabel;

  /// No description provided for @searchCityHint.
  ///
  /// In ru, this message translates to:
  /// **'Hamburg или 20095'**
  String get searchCityHint;

  /// No description provided for @searchCityNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Город не найден. Проверьте написание или введите PLZ.'**
  String get searchCityNotFound;

  /// No description provided for @searchCityError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить подсказки городов.'**
  String get searchCityError;

  /// No description provided for @searchMyLocation.
  ///
  /// In ru, this message translates to:
  /// **'Моё местоположение'**
  String get searchMyLocation;

  /// No description provided for @searchLocating.
  ///
  /// In ru, this message translates to:
  /// **'Определяем местоположение…'**
  String get searchLocating;

  /// No description provided for @searchLocationFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось определить местоположение.'**
  String get searchLocationFailed;

  /// No description provided for @searchRadiusLabel.
  ///
  /// In ru, this message translates to:
  /// **'Радиус'**
  String get searchRadiusLabel;

  /// Search radius in kilometres
  ///
  /// In ru, this message translates to:
  /// **'{km} км'**
  String radiusKm(int km);

  /// Distance, already formatted with locale decimals
  ///
  /// In ru, this message translates to:
  /// **'{distance} км'**
  String distanceKm(String distance);

  /// No description provided for @searchTypeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Тип места'**
  String get searchTypeLabel;

  /// No description provided for @typeAusbildung.
  ///
  /// In ru, this message translates to:
  /// **'Ausbildung'**
  String get typeAusbildung;

  /// No description provided for @typePraktikum.
  ///
  /// In ru, this message translates to:
  /// **'Praktikum'**
  String get typePraktikum;

  /// No description provided for @searchIncludeInitiative.
  ///
  /// In ru, this message translates to:
  /// **'Компании без вакансий'**
  String get searchIncludeInitiative;

  /// No description provided for @searchIncludeInitiativeHint.
  ///
  /// In ru, this message translates to:
  /// **'Для инициативной заявки (Initiativbewerbung)'**
  String get searchIncludeInitiativeHint;

  /// No description provided for @searchSubmit.
  ///
  /// In ru, this message translates to:
  /// **'Найти'**
  String get searchSubmit;

  /// No description provided for @searchNeedCity.
  ///
  /// In ru, this message translates to:
  /// **'Сначала выберите город'**
  String get searchNeedCity;

  /// No description provided for @searchRecentCities.
  ///
  /// In ru, this message translates to:
  /// **'Недавние города'**
  String get searchRecentCities;

  /// Line under the search screen heading
  ///
  /// In ru, this message translates to:
  /// **'Вакансии Bundesagentur für Arbeit и Arbeitnow, а также компании рядом из OpenStreetMap'**
  String get searchSubtitle;

  /// Helper under the profession field when the German search term differs from the shown label
  ///
  /// In ru, this message translates to:
  /// **'В запрос уйдёт: {query}'**
  String searchProfessionQueryAs(String query);

  /// Tooltip of the button that clears a text field
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get actionClear;

  /// No description provided for @resultsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Результаты'**
  String get resultsTitle;

  /// Header when no profession was entered
  ///
  /// In ru, this message translates to:
  /// **'Все профессии'**
  String get resultsAnyProfession;

  /// No description provided for @resultsCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} компания} few{{count} компании} many{{count} компаний} other{{count} компании}}'**
  String resultsCount(int count);

  /// No description provided for @resultsNoSearch.
  ///
  /// In ru, this message translates to:
  /// **'Выберите город на вкладке «Поиск», и здесь появятся компании.'**
  String get resultsNoSearch;

  /// Shown above the skeleton cards while a search runs
  ///
  /// In ru, this message translates to:
  /// **'Ищем компании…'**
  String get resultsLoading;

  /// No description provided for @sortLabel.
  ///
  /// In ru, this message translates to:
  /// **'Сортировка'**
  String get sortLabel;

  /// No description provided for @sortRating.
  ///
  /// In ru, this message translates to:
  /// **'По рейтингу'**
  String get sortRating;

  /// No description provided for @sortDistance.
  ///
  /// In ru, this message translates to:
  /// **'По расстоянию'**
  String get sortDistance;

  /// No description provided for @sortDate.
  ///
  /// In ru, this message translates to:
  /// **'По дате'**
  String get sortDate;

  /// No description provided for @viewList.
  ///
  /// In ru, this message translates to:
  /// **'Список'**
  String get viewList;

  /// No description provided for @viewMap.
  ///
  /// In ru, this message translates to:
  /// **'Карта'**
  String get viewMap;

  /// Chip on the map: companies that cannot be placed
  ///
  /// In ru, this message translates to:
  /// **'{count} без координат'**
  String mapNoCoords(int count);

  /// Badge and section title for companies without vacancies
  ///
  /// In ru, this message translates to:
  /// **'Инициативная заявка'**
  String get initiativeTitle;

  /// No description provided for @initiativeHeader.
  ///
  /// In ru, this message translates to:
  /// **'Инициативная заявка ({count})'**
  String initiativeHeader(int count);

  /// No description provided for @initiativeExplain.
  ///
  /// In ru, this message translates to:
  /// **'Вакансий сейчас нет, но можно отправить инициативную заявку.'**
  String get initiativeExplain;

  /// No description provided for @initiativeUnmatched.
  ///
  /// In ru, this message translates to:
  /// **'Не подобрано по профессии, показаны все компании рядом'**
  String get initiativeUnmatched;

  /// No description provided for @initiativeSearching.
  ///
  /// In ru, this message translates to:
  /// **'Ищем компании поблизости…'**
  String get initiativeSearching;

  /// No description provided for @loadMore.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить ещё'**
  String get loadMore;

  /// No description provided for @loadMoreFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить ещё. Попробуйте снова.'**
  String get loadMoreFailed;

  /// No description provided for @vacancyCountAusbildung.
  ///
  /// In ru, this message translates to:
  /// **'{count} Ausbildung'**
  String vacancyCountAusbildung(int count);

  /// No description provided for @vacancyCountPraktikum.
  ///
  /// In ru, this message translates to:
  /// **'{count} Praktikum'**
  String vacancyCountPraktikum(int count);

  /// No description provided for @emptyResultsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get emptyResultsTitle;

  /// No description provided for @emptyResultsBody.
  ///
  /// In ru, this message translates to:
  /// **'Увеличьте радиус или уберите профессию из запроса.'**
  String get emptyResultsBody;

  /// No description provided for @emptyResultsAction.
  ///
  /// In ru, this message translates to:
  /// **'Изменить поиск'**
  String get emptyResultsAction;

  /// No description provided for @searchFailedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Поиск не удался'**
  String get searchFailedTitle;

  /// No description provided for @searchFailedBody.
  ///
  /// In ru, this message translates to:
  /// **'Ни один источник не ответил. Проверьте подключение к интернету.'**
  String get searchFailedBody;

  /// No description provided for @sourceBa.
  ///
  /// In ru, this message translates to:
  /// **'Bundesagentur für Arbeit'**
  String get sourceBa;

  /// No description provided for @sourceArbeitnow.
  ///
  /// In ru, this message translates to:
  /// **'Arbeitnow'**
  String get sourceArbeitnow;

  /// No description provided for @sourceOsm.
  ///
  /// In ru, this message translates to:
  /// **'OpenStreetMap'**
  String get sourceOsm;

  /// No description provided for @sourceIhk.
  ///
  /// In ru, this message translates to:
  /// **'IHK Azubi-Stellenmarkt'**
  String get sourceIhk;

  /// No description provided for @sourceAusbildungde.
  ///
  /// In ru, this message translates to:
  /// **'ausbildung.de'**
  String get sourceAusbildungde;

  /// No description provided for @sourceCareers.
  ///
  /// In ru, this message translates to:
  /// **'Сайт компании'**
  String get sourceCareers;

  /// No description provided for @sourceFailedBa.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии Bundesagentur für Arbeit сейчас недоступны.'**
  String get sourceFailedBa;

  /// No description provided for @sourceFailedArbeitnow.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии Arbeitnow сейчас недоступны.'**
  String get sourceFailedArbeitnow;

  /// No description provided for @sourceFailedOsm.
  ///
  /// In ru, this message translates to:
  /// **'Компании без вакансий временно недоступны.'**
  String get sourceFailedOsm;

  /// No description provided for @sourceFailedIhk.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии IHK Azubi-Stellenmarkt сейчас недоступны.'**
  String get sourceFailedIhk;

  /// No description provided for @sourceFailedAusbildungde.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии ausbildung.de сейчас недоступны.'**
  String get sourceFailedAusbildungde;

  /// No description provided for @sourceFailedCareers.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии с сайта компании сейчас недоступны.'**
  String get sourceFailedCareers;

  /// No description provided for @mapAttribution.
  ///
  /// In ru, this message translates to:
  /// **'© OpenStreetMap'**
  String get mapAttribution;

  /// No description provided for @mapMissingCoordinates.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} компания без координат не показана} few{{count} компании без координат не показаны} many{{count} компаний без координат не показаны} other{{count} компании без координат не показаны}}'**
  String mapMissingCoordinates(int count);

  /// No description provided for @ratingCaption.
  ///
  /// In ru, this message translates to:
  /// **'Оценка по открытым данным'**
  String get ratingCaption;

  /// Shown next to a rating computed from list data only
  ///
  /// In ru, this message translates to:
  /// **'предварительная'**
  String get ratingPreliminary;

  /// Star rating, value already formatted
  ///
  /// In ru, this message translates to:
  /// **'{value} из 5'**
  String ratingValue(String value);

  /// No description provided for @ratingWhy.
  ///
  /// In ru, this message translates to:
  /// **'Почему такая оценка'**
  String get ratingWhy;

  /// No description provided for @ratingFewerData.
  ///
  /// In ru, this message translates to:
  /// **'Мало данных: учтены только прозрачность и известность.'**
  String get ratingFewerData;

  /// No description provided for @ratingPoints.
  ///
  /// In ru, this message translates to:
  /// **'{points} из {max}'**
  String ratingPoints(int points, int max);

  /// No description provided for @ratingNotApplicable.
  ///
  /// In ru, this message translates to:
  /// **'не учитывается'**
  String get ratingNotApplicable;

  /// No description provided for @score_hiring.
  ///
  /// In ru, this message translates to:
  /// **'Активность найма'**
  String get score_hiring;

  /// No description provided for @score_pay.
  ///
  /// In ru, this message translates to:
  /// **'Оплата'**
  String get score_pay;

  /// No description provided for @score_perspective.
  ///
  /// In ru, this message translates to:
  /// **'Перспектива'**
  String get score_perspective;

  /// No description provided for @score_transparency.
  ///
  /// In ru, this message translates to:
  /// **'Прозрачность'**
  String get score_transparency;

  /// No description provided for @score_freshness.
  ///
  /// In ru, this message translates to:
  /// **'Свежесть'**
  String get score_freshness;

  /// No description provided for @score_known.
  ///
  /// In ru, this message translates to:
  /// **'Известность'**
  String get score_known;

  /// No description provided for @companyAbout.
  ///
  /// In ru, this message translates to:
  /// **'О компании'**
  String get companyAbout;

  /// No description provided for @companyEmployees.
  ///
  /// In ru, this message translates to:
  /// **'Сотрудников: {count}'**
  String companyEmployees(int count);

  /// No description provided for @companyIndustry.
  ///
  /// In ru, this message translates to:
  /// **'Отрасль'**
  String get companyIndustry;

  /// No description provided for @companyVacancies.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии ({count})'**
  String companyVacancies(int count);

  /// No description provided for @companyPros.
  ///
  /// In ru, this message translates to:
  /// **'Плюсы'**
  String get companyPros;

  /// No description provided for @companyCons.
  ///
  /// In ru, this message translates to:
  /// **'Минусы'**
  String get companyCons;

  /// For example: Zeitarbeit, 1 of 3 vacancies
  ///
  /// In ru, this message translates to:
  /// **'{count} из {total}'**
  String insightCount(int count, int total);

  /// No description provided for @companyContacts.
  ///
  /// In ru, this message translates to:
  /// **'Контакты'**
  String get companyContacts;

  /// No description provided for @contactsNone.
  ///
  /// In ru, this message translates to:
  /// **'Контакты не найдены'**
  String get contactsNone;

  /// No description provided for @contactCall.
  ///
  /// In ru, this message translates to:
  /// **'Позвонить'**
  String get contactCall;

  /// No description provided for @contactWrite.
  ///
  /// In ru, this message translates to:
  /// **'Написать'**
  String get contactWrite;

  /// No description provided for @contactWebsite.
  ///
  /// In ru, this message translates to:
  /// **'Сайт'**
  String get contactWebsite;

  /// No description provided for @contactSourceVacancy.
  ///
  /// In ru, this message translates to:
  /// **'из текста вакансии'**
  String get contactSourceVacancy;

  /// No description provided for @contactSourceOsm.
  ///
  /// In ru, this message translates to:
  /// **'из OpenStreetMap'**
  String get contactSourceOsm;

  /// No description provided for @contactSourceWebsite.
  ///
  /// In ru, this message translates to:
  /// **'с сайта компании'**
  String get contactSourceWebsite;

  /// No description provided for @contactSourceWikidata.
  ///
  /// In ru, this message translates to:
  /// **'из Wikidata'**
  String get contactSourceWikidata;

  /// No description provided for @openVacancyBa.
  ///
  /// In ru, this message translates to:
  /// **'На arbeitsagentur.de'**
  String get openVacancyBa;

  /// No description provided for @openVacancy.
  ///
  /// In ru, this message translates to:
  /// **'Открыть вакансию'**
  String get openVacancy;

  /// No description provided for @openVacancyIhk.
  ///
  /// In ru, this message translates to:
  /// **'На IHK'**
  String get openVacancyIhk;

  /// No description provided for @openVacancyAusbildungde.
  ///
  /// In ru, this message translates to:
  /// **'На ausbildung.de'**
  String get openVacancyAusbildungde;

  /// No description provided for @openVacancyCareers.
  ///
  /// In ru, this message translates to:
  /// **'На сайте компании'**
  String get openVacancyCareers;

  /// No description provided for @openVacancyArbeitnow.
  ///
  /// In ru, this message translates to:
  /// **'На Arbeitnow'**
  String get openVacancyArbeitnow;

  /// No description provided for @vacancyAlsoOn.
  ///
  /// In ru, this message translates to:
  /// **'Также на:'**
  String get vacancyAlsoOn;

  /// No description provided for @contactVacancy.
  ///
  /// In ru, this message translates to:
  /// **'Вакансия'**
  String get contactVacancy;

  /// No description provided for @contactAddress.
  ///
  /// In ru, this message translates to:
  /// **'Адрес'**
  String get contactAddress;

  /// No description provided for @actionBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get actionBack;

  /// No description provided for @companyAttributionWikipedia.
  ///
  /// In ru, this message translates to:
  /// **'Текст: Wikipedia (CC BY-SA 4.0) · данные: Wikidata'**
  String get companyAttributionWikipedia;

  /// No description provided for @companyAttributionWikidata.
  ///
  /// In ru, this message translates to:
  /// **'Данные: Wikidata'**
  String get companyAttributionWikidata;

  /// No description provided for @vacancyPublished.
  ///
  /// In ru, this message translates to:
  /// **'Опубликовано {date}'**
  String vacancyPublished(String date);

  /// No description provided for @vacancyStart.
  ///
  /// In ru, this message translates to:
  /// **'Начало: {date}'**
  String vacancyStart(String date);

  /// No description provided for @vacancyShowDescription.
  ///
  /// In ru, this message translates to:
  /// **'Показать описание'**
  String get vacancyShowDescription;

  /// No description provided for @vacancyHideDescription.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть описание'**
  String get vacancyHideDescription;

  /// No description provided for @vacancyOriginalText.
  ///
  /// In ru, this message translates to:
  /// **'Текст вакансии на немецком, как в оригинале.'**
  String get vacancyOriginalText;

  /// No description provided for @companyLoadingDetails.
  ///
  /// In ru, this message translates to:
  /// **'Загружаем подробности…'**
  String get companyLoadingDetails;

  /// No description provided for @companyNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Компания не найдена. Повторите поиск.'**
  String get companyNotFound;

  /// No description provided for @companyDetailsFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить подробности. Показаны данные из списка.'**
  String get companyDetailsFailed;

  /// No description provided for @favoriteAdd.
  ///
  /// In ru, this message translates to:
  /// **'В избранное'**
  String get favoriteAdd;

  /// No description provided for @favoriteRemove.
  ///
  /// In ru, this message translates to:
  /// **'Убрать из избранного'**
  String get favoriteRemove;

  /// No description provided for @favoriteAdded.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено в избранное'**
  String get favoriteAdded;

  /// No description provided for @favoritesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Избранное'**
  String get favoritesTitle;

  /// No description provided for @favoritesEmptyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Пока пусто'**
  String get favoritesEmptyTitle;

  /// No description provided for @favoritesEmptyBody.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите ♡ на странице компании, чтобы сохранить её здесь.'**
  String get favoritesEmptyBody;

  /// No description provided for @favoritesRefreshing.
  ///
  /// In ru, this message translates to:
  /// **'Обновляем устаревшие данные…'**
  String get favoritesRefreshing;

  /// No description provided for @statusLabel.
  ///
  /// In ru, this message translates to:
  /// **'Статус'**
  String get statusLabel;

  /// No description provided for @statusInterested.
  ///
  /// In ru, this message translates to:
  /// **'Интересно'**
  String get statusInterested;

  /// No description provided for @statusApplied.
  ///
  /// In ru, this message translates to:
  /// **'Отправил'**
  String get statusApplied;

  /// No description provided for @statusInterview.
  ///
  /// In ru, this message translates to:
  /// **'Собеседование'**
  String get statusInterview;

  /// No description provided for @statusAccepted.
  ///
  /// In ru, this message translates to:
  /// **'Принят'**
  String get statusAccepted;

  /// No description provided for @statusRejected.
  ///
  /// In ru, this message translates to:
  /// **'Отказ'**
  String get statusRejected;

  /// No description provided for @statusChangedOn.
  ///
  /// In ru, this message translates to:
  /// **'Статус изменён {date}'**
  String statusChangedOn(String date);

  /// No description provided for @favoriteNote.
  ///
  /// In ru, this message translates to:
  /// **'Заметка'**
  String get favoriteNote;

  /// No description provided for @favoriteNoteHint.
  ///
  /// In ru, this message translates to:
  /// **'Например, кому вы писали и когда напомнить о себе'**
  String get favoriteNoteHint;

  /// No description provided for @favoriteRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Удалено из избранного: {name}'**
  String favoriteRemoved(String name);

  /// No description provided for @settingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In ru, this message translates to:
  /// **'Как в системе'**
  String get settingsLanguageSystem;

  /// Language name in its own language
  ///
  /// In ru, this message translates to:
  /// **'Русский'**
  String get languageRussian;

  /// Language name in its own language
  ///
  /// In ru, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// No description provided for @settingsTheme.
  ///
  /// In ru, this message translates to:
  /// **'Тема'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In ru, this message translates to:
  /// **'Как в системе'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeDark;

  /// No description provided for @settingsReduceMotion.
  ///
  /// In ru, this message translates to:
  /// **'Меньше анимаций'**
  String get settingsReduceMotion;

  /// No description provided for @settingsReduceMotionHint.
  ///
  /// In ru, this message translates to:
  /// **'Остаются только короткие затухания'**
  String get settingsReduceMotionHint;

  /// No description provided for @settingsSourcesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Источники поиска'**
  String get settingsSourcesTitle;

  /// No description provided for @settingsSourceNoteScraped.
  ///
  /// In ru, this message translates to:
  /// **'Читает страницы сайта, может временно не работать'**
  String get settingsSourceNoteScraped;

  /// No description provided for @settingsSourceLastHint.
  ///
  /// In ru, this message translates to:
  /// **'Должен остаться хотя бы один источник вакансий'**
  String get settingsSourceLastHint;

  /// No description provided for @settingsSourceOsmNote.
  ///
  /// In ru, this message translates to:
  /// **'Компании без вакансий, адреса и контакты'**
  String get settingsSourceOsmNote;

  /// No description provided for @settingsSourceCareersNote.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии с сайта компании, при открытии карточки'**
  String get settingsSourceCareersNote;

  /// No description provided for @settingsClearCache.
  ///
  /// In ru, this message translates to:
  /// **'Очистить кэш'**
  String get settingsClearCache;

  /// No description provided for @settingsClearCacheHint.
  ///
  /// In ru, this message translates to:
  /// **'Избранное сохранится'**
  String get settingsClearCacheHint;

  /// No description provided for @settingsClearCacheConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Очистить кэш?'**
  String get settingsClearCacheConfirmTitle;

  /// No description provided for @settingsClearCacheConfirmBody.
  ///
  /// In ru, this message translates to:
  /// **'Кэш результатов поиска и данные компаний будут удалены. Избранное, сохранённые поиски и черновики писем останутся.'**
  String get settingsClearCacheConfirmBody;

  /// No description provided for @settingsCacheCleared.
  ///
  /// In ru, this message translates to:
  /// **'Кэш очищен'**
  String get settingsCacheCleared;

  /// No description provided for @settingsAbout.
  ///
  /// In ru, this message translates to:
  /// **'Источники данных и как считается рейтинг'**
  String get settingsAbout;

  /// No description provided for @aboutSourcesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Источники данных'**
  String get aboutSourcesTitle;

  /// No description provided for @aboutRatingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Как считается рейтинг'**
  String get aboutRatingTitle;

  /// No description provided for @aboutRatingIntro.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг — это не отзывы людей. Он собирается из открытых данных о вакансиях и компании.'**
  String get aboutRatingIntro;

  /// No description provided for @aboutWeight.
  ///
  /// In ru, this message translates to:
  /// **'Вес'**
  String get aboutWeight;

  /// No description provided for @settingsVersion.
  ///
  /// In ru, this message translates to:
  /// **'Версия {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsCheckUpdates.
  ///
  /// In ru, this message translates to:
  /// **'Проверить обновления'**
  String get settingsCheckUpdates;

  /// No description provided for @updateChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем…'**
  String get updateChecking;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доступна версия {version}'**
  String updateAvailableTitle(String version);

  /// No description provided for @updateChangelog.
  ///
  /// In ru, this message translates to:
  /// **'Что нового'**
  String get updateChangelog;

  /// No description provided for @updateDownload.
  ///
  /// In ru, this message translates to:
  /// **'Скачать'**
  String get updateDownload;

  /// No description provided for @updateLater.
  ///
  /// In ru, this message translates to:
  /// **'Позже'**
  String get updateLater;

  /// No description provided for @updateUpToDate.
  ///
  /// In ru, this message translates to:
  /// **'У вас последняя версия'**
  String get updateUpToDate;

  /// No description provided for @updateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить обновления. Проверьте подключение к интернету.'**
  String get updateFailed;

  /// No description provided for @updateNoAsset.
  ///
  /// In ru, this message translates to:
  /// **'В этом релизе нет файла для вашего устройства.'**
  String get updateNoAsset;

  /// No description provided for @updateOpenPage.
  ///
  /// In ru, this message translates to:
  /// **'Открыть страницу релиза'**
  String get updateOpenPage;

  /// No description provided for @errorNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Нет подключения к интернету'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не ответил вовремя'**
  String get errorTimeout;

  /// No description provided for @errorGeneric.
  ///
  /// In ru, this message translates to:
  /// **'Что-то пошло не так. Попробуйте ещё раз.'**
  String get errorGeneric;

  /// No description provided for @insight_uebernahme.
  ///
  /// In ru, this message translates to:
  /// **'Übernahme после обучения'**
  String get insight_uebernahme;

  /// No description provided for @insight_tarif.
  ///
  /// In ru, this message translates to:
  /// **'Оплата по Tarif'**
  String get insight_tarif;

  /// No description provided for @insight_bonus_pay.
  ///
  /// In ru, this message translates to:
  /// **'Weihnachtsgeld или 13-я зарплата'**
  String get insight_bonus_pay;

  /// No description provided for @insight_vacation.
  ///
  /// In ru, this message translates to:
  /// **'28+ дней отпуска'**
  String get insight_vacation;

  /// No description provided for @insight_ticket.
  ///
  /// In ru, this message translates to:
  /// **'Jobticket или Deutschlandticket'**
  String get insight_ticket;

  /// No description provided for @insight_training.
  ///
  /// In ru, this message translates to:
  /// **'Обучение и семинары'**
  String get insight_training;

  /// No description provided for @insight_canteen.
  ///
  /// In ru, this message translates to:
  /// **'Столовая или доплата на еду'**
  String get insight_canteen;

  /// No description provided for @insight_homeoffice.
  ///
  /// In ru, this message translates to:
  /// **'Homeoffice'**
  String get insight_homeoffice;

  /// No description provided for @insight_device.
  ///
  /// In ru, this message translates to:
  /// **'Ноутбук или планшет от компании'**
  String get insight_device;

  /// No description provided for @insight_pension.
  ///
  /// In ru, this message translates to:
  /// **'Корпоративная пенсия'**
  String get insight_pension;

  /// No description provided for @insight_fitness.
  ///
  /// In ru, this message translates to:
  /// **'Спорт и фитнес'**
  String get insight_fitness;

  /// No description provided for @insight_mentor.
  ///
  /// In ru, this message translates to:
  /// **'Наставник и Azubi-встречи'**
  String get insight_mentor;

  /// No description provided for @insight_pay_given.
  ///
  /// In ru, this message translates to:
  /// **'Оплата указана'**
  String get insight_pay_given;

  /// No description provided for @insight_shifts.
  ///
  /// In ru, this message translates to:
  /// **'Смены, выходные или ночи'**
  String get insight_shifts;

  /// No description provided for @insight_no_pay.
  ///
  /// In ru, this message translates to:
  /// **'Оплата не указана'**
  String get insight_no_pay;

  /// No description provided for @insight_temp_agency.
  ///
  /// In ru, this message translates to:
  /// **'Zeitarbeit'**
  String get insight_temp_agency;

  /// No description provided for @insight_private_agency.
  ///
  /// In ru, this message translates to:
  /// **'Через посредника'**
  String get insight_private_agency;

  /// No description provided for @insight_far.
  ///
  /// In ru, this message translates to:
  /// **'Далеко от центра поиска'**
  String get insight_far;

  /// No description provided for @insight_no_contact.
  ///
  /// In ru, this message translates to:
  /// **'Нет контактов'**
  String get insight_no_contact;

  /// No description provided for @insight_stale.
  ///
  /// In ru, this message translates to:
  /// **'Вакансия старше 60 дней'**
  String get insight_stale;

  /// No description provided for @osm_craft_bakery.
  ///
  /// In ru, this message translates to:
  /// **'Пекарня'**
  String get osm_craft_bakery;

  /// No description provided for @osm_shop_bakery.
  ///
  /// In ru, this message translates to:
  /// **'Пекарня'**
  String get osm_shop_bakery;

  /// No description provided for @osm_craft_confectionery.
  ///
  /// In ru, this message translates to:
  /// **'Кондитерская'**
  String get osm_craft_confectionery;

  /// No description provided for @osm_shop_confectionery.
  ///
  /// In ru, this message translates to:
  /// **'Кондитерская'**
  String get osm_shop_confectionery;

  /// No description provided for @osm_shop_pastry.
  ///
  /// In ru, this message translates to:
  /// **'Кондитерская'**
  String get osm_shop_pastry;

  /// No description provided for @osm_craft_butcher.
  ///
  /// In ru, this message translates to:
  /// **'Мясная лавка'**
  String get osm_craft_butcher;

  /// No description provided for @osm_shop_butcher.
  ///
  /// In ru, this message translates to:
  /// **'Мясная лавка'**
  String get osm_shop_butcher;

  /// No description provided for @osm_craft_brewery.
  ///
  /// In ru, this message translates to:
  /// **'Пивоварня'**
  String get osm_craft_brewery;

  /// No description provided for @osm_craft_carpenter.
  ///
  /// In ru, this message translates to:
  /// **'Столярная мастерская'**
  String get osm_craft_carpenter;

  /// No description provided for @osm_craft_electrician.
  ///
  /// In ru, this message translates to:
  /// **'Электромонтаж'**
  String get osm_craft_electrician;

  /// No description provided for @osm_craft_plumber.
  ///
  /// In ru, this message translates to:
  /// **'Сантехника'**
  String get osm_craft_plumber;

  /// No description provided for @osm_craft_hvac.
  ///
  /// In ru, this message translates to:
  /// **'Отопление и климат'**
  String get osm_craft_hvac;

  /// No description provided for @osm_craft_painter.
  ///
  /// In ru, this message translates to:
  /// **'Малярная мастерская'**
  String get osm_craft_painter;

  /// No description provided for @osm_craft_roofer.
  ///
  /// In ru, this message translates to:
  /// **'Кровельные работы'**
  String get osm_craft_roofer;

  /// No description provided for @osm_craft_tiler.
  ///
  /// In ru, this message translates to:
  /// **'Плиточные работы'**
  String get osm_craft_tiler;

  /// No description provided for @osm_craft_metal_construction.
  ///
  /// In ru, this message translates to:
  /// **'Металлоконструкции'**
  String get osm_craft_metal_construction;

  /// No description provided for @osm_craft_builder.
  ///
  /// In ru, this message translates to:
  /// **'Строительная фирма'**
  String get osm_craft_builder;

  /// No description provided for @osm_craft_gardener.
  ///
  /// In ru, this message translates to:
  /// **'Озеленение и сады'**
  String get osm_craft_gardener;

  /// No description provided for @osm_craft_glaziery.
  ///
  /// In ru, this message translates to:
  /// **'Стекольная мастерская'**
  String get osm_craft_glaziery;

  /// No description provided for @osm_craft_stonemason.
  ///
  /// In ru, this message translates to:
  /// **'Каменная мастерская'**
  String get osm_craft_stonemason;

  /// No description provided for @osm_craft_dental_technician.
  ///
  /// In ru, this message translates to:
  /// **'Зуботехническая лаборатория'**
  String get osm_craft_dental_technician;

  /// No description provided for @osm_craft_photographer.
  ///
  /// In ru, this message translates to:
  /// **'Фотостудия'**
  String get osm_craft_photographer;

  /// No description provided for @osm_craft_printer.
  ///
  /// In ru, this message translates to:
  /// **'Типография'**
  String get osm_craft_printer;

  /// No description provided for @osm_craft_tailor.
  ///
  /// In ru, this message translates to:
  /// **'Ателье'**
  String get osm_craft_tailor;

  /// No description provided for @osm_craft_jeweller.
  ///
  /// In ru, this message translates to:
  /// **'Ювелирная мастерская'**
  String get osm_craft_jeweller;

  /// No description provided for @osm_craft_yes.
  ///
  /// In ru, this message translates to:
  /// **'Ремесленная мастерская'**
  String get osm_craft_yes;

  /// No description provided for @osm_shop_hairdresser.
  ///
  /// In ru, this message translates to:
  /// **'Парикмахерская'**
  String get osm_shop_hairdresser;

  /// No description provided for @osm_shop_beauty.
  ///
  /// In ru, this message translates to:
  /// **'Салон красоты'**
  String get osm_shop_beauty;

  /// No description provided for @osm_shop_optician.
  ///
  /// In ru, this message translates to:
  /// **'Оптика'**
  String get osm_shop_optician;

  /// No description provided for @osm_shop_hearing_aids.
  ///
  /// In ru, this message translates to:
  /// **'Слуховые аппараты'**
  String get osm_shop_hearing_aids;

  /// No description provided for @osm_shop_medical_supply.
  ///
  /// In ru, this message translates to:
  /// **'Медтехника'**
  String get osm_shop_medical_supply;

  /// No description provided for @osm_shop_car_repair.
  ///
  /// In ru, this message translates to:
  /// **'Автосервис'**
  String get osm_shop_car_repair;

  /// No description provided for @osm_shop_car.
  ///
  /// In ru, this message translates to:
  /// **'Автосалон'**
  String get osm_shop_car;

  /// No description provided for @osm_shop_bicycle.
  ///
  /// In ru, this message translates to:
  /// **'Веломагазин'**
  String get osm_shop_bicycle;

  /// No description provided for @osm_shop_supermarket.
  ///
  /// In ru, this message translates to:
  /// **'Супермаркет'**
  String get osm_shop_supermarket;

  /// No description provided for @osm_shop_convenience.
  ///
  /// In ru, this message translates to:
  /// **'Продуктовый магазин'**
  String get osm_shop_convenience;

  /// No description provided for @osm_shop_department_store.
  ///
  /// In ru, this message translates to:
  /// **'Универмаг'**
  String get osm_shop_department_store;

  /// No description provided for @osm_shop_clothes.
  ///
  /// In ru, this message translates to:
  /// **'Магазин одежды'**
  String get osm_shop_clothes;

  /// No description provided for @osm_shop_florist.
  ///
  /// In ru, this message translates to:
  /// **'Цветочный магазин'**
  String get osm_shop_florist;

  /// No description provided for @osm_shop_books.
  ///
  /// In ru, this message translates to:
  /// **'Книжный магазин'**
  String get osm_shop_books;

  /// No description provided for @osm_office_it.
  ///
  /// In ru, this message translates to:
  /// **'IT-компания'**
  String get osm_office_it;

  /// No description provided for @osm_office_company.
  ///
  /// In ru, this message translates to:
  /// **'Офис компании'**
  String get osm_office_company;

  /// No description provided for @osm_office_lawyer.
  ///
  /// In ru, this message translates to:
  /// **'Адвокатская контора'**
  String get osm_office_lawyer;

  /// No description provided for @osm_office_notary.
  ///
  /// In ru, this message translates to:
  /// **'Нотариус'**
  String get osm_office_notary;

  /// No description provided for @osm_office_tax_advisor.
  ///
  /// In ru, this message translates to:
  /// **'Налоговый консультант'**
  String get osm_office_tax_advisor;

  /// No description provided for @osm_office_insurance.
  ///
  /// In ru, this message translates to:
  /// **'Страхование'**
  String get osm_office_insurance;

  /// No description provided for @osm_office_financial.
  ///
  /// In ru, this message translates to:
  /// **'Финансовые услуги'**
  String get osm_office_financial;

  /// No description provided for @osm_office_architect.
  ///
  /// In ru, this message translates to:
  /// **'Архитектурное бюро'**
  String get osm_office_architect;

  /// No description provided for @osm_office_engineer.
  ///
  /// In ru, this message translates to:
  /// **'Инженерное бюро'**
  String get osm_office_engineer;

  /// No description provided for @osm_office_estate_agent.
  ///
  /// In ru, this message translates to:
  /// **'Агентство недвижимости'**
  String get osm_office_estate_agent;

  /// No description provided for @osm_office_advertising_agency.
  ///
  /// In ru, this message translates to:
  /// **'Рекламное агентство'**
  String get osm_office_advertising_agency;

  /// No description provided for @osm_office_logistics.
  ///
  /// In ru, this message translates to:
  /// **'Логистика'**
  String get osm_office_logistics;

  /// No description provided for @osm_office_employment_agency.
  ///
  /// In ru, this message translates to:
  /// **'Кадровое агентство'**
  String get osm_office_employment_agency;

  /// No description provided for @osm_office_government.
  ///
  /// In ru, this message translates to:
  /// **'Госучреждение'**
  String get osm_office_government;

  /// No description provided for @osm_office_yes.
  ///
  /// In ru, this message translates to:
  /// **'Офис'**
  String get osm_office_yes;

  /// No description provided for @osm_industrial_factory.
  ///
  /// In ru, this message translates to:
  /// **'Завод'**
  String get osm_industrial_factory;

  /// No description provided for @osm_industrial_warehouse.
  ///
  /// In ru, this message translates to:
  /// **'Склад'**
  String get osm_industrial_warehouse;

  /// No description provided for @osm_industrial_yes.
  ///
  /// In ru, this message translates to:
  /// **'Промышленное предприятие'**
  String get osm_industrial_yes;

  /// No description provided for @osm_amenity_restaurant.
  ///
  /// In ru, this message translates to:
  /// **'Ресторан'**
  String get osm_amenity_restaurant;

  /// No description provided for @osm_amenity_cafe.
  ///
  /// In ru, this message translates to:
  /// **'Кафе'**
  String get osm_amenity_cafe;

  /// No description provided for @osm_amenity_fast_food.
  ///
  /// In ru, this message translates to:
  /// **'Фастфуд'**
  String get osm_amenity_fast_food;

  /// No description provided for @osm_amenity_doctors.
  ///
  /// In ru, this message translates to:
  /// **'Врачебная практика'**
  String get osm_amenity_doctors;

  /// No description provided for @osm_amenity_dentist.
  ///
  /// In ru, this message translates to:
  /// **'Стоматология'**
  String get osm_amenity_dentist;

  /// No description provided for @osm_amenity_clinic.
  ///
  /// In ru, this message translates to:
  /// **'Клиника'**
  String get osm_amenity_clinic;

  /// No description provided for @osm_amenity_hospital.
  ///
  /// In ru, this message translates to:
  /// **'Больница'**
  String get osm_amenity_hospital;

  /// No description provided for @osm_amenity_pharmacy.
  ///
  /// In ru, this message translates to:
  /// **'Аптека'**
  String get osm_amenity_pharmacy;

  /// No description provided for @osm_amenity_kindergarten.
  ///
  /// In ru, this message translates to:
  /// **'Детский сад'**
  String get osm_amenity_kindergarten;

  /// No description provided for @osm_amenity_nursing_home.
  ///
  /// In ru, this message translates to:
  /// **'Дом престарелых'**
  String get osm_amenity_nursing_home;

  /// No description provided for @osm_amenity_veterinary.
  ///
  /// In ru, this message translates to:
  /// **'Ветеринарная клиника'**
  String get osm_amenity_veterinary;

  /// No description provided for @osm_amenity_bank.
  ///
  /// In ru, this message translates to:
  /// **'Банк'**
  String get osm_amenity_bank;

  /// No description provided for @osm_healthcare_doctor.
  ///
  /// In ru, this message translates to:
  /// **'Врачебная практика'**
  String get osm_healthcare_doctor;

  /// No description provided for @osm_healthcare_dentist.
  ///
  /// In ru, this message translates to:
  /// **'Стоматология'**
  String get osm_healthcare_dentist;

  /// No description provided for @osm_healthcare_clinic.
  ///
  /// In ru, this message translates to:
  /// **'Клиника'**
  String get osm_healthcare_clinic;

  /// No description provided for @osm_healthcare_hospital.
  ///
  /// In ru, this message translates to:
  /// **'Больница'**
  String get osm_healthcare_hospital;

  /// No description provided for @osm_healthcare_pharmacy.
  ///
  /// In ru, this message translates to:
  /// **'Аптека'**
  String get osm_healthcare_pharmacy;

  /// No description provided for @osm_healthcare_physiotherapist.
  ///
  /// In ru, this message translates to:
  /// **'Физиотерапия'**
  String get osm_healthcare_physiotherapist;

  /// No description provided for @osm_healthcare_occupational_therapist.
  ///
  /// In ru, this message translates to:
  /// **'Эрготерапия'**
  String get osm_healthcare_occupational_therapist;

  /// No description provided for @osm_healthcare_speech_therapist.
  ///
  /// In ru, this message translates to:
  /// **'Логопедия'**
  String get osm_healthcare_speech_therapist;

  /// No description provided for @osm_tourism_hotel.
  ///
  /// In ru, this message translates to:
  /// **'Отель'**
  String get osm_tourism_hotel;

  /// No description provided for @osm_tourism_guest_house.
  ///
  /// In ru, this message translates to:
  /// **'Гостевой дом'**
  String get osm_tourism_guest_house;

  /// No description provided for @updateNotConfigured.
  ///
  /// In ru, this message translates to:
  /// **'Обновления пока не настроены'**
  String get updateNotConfigured;

  /// No description provided for @updateNoReleases.
  ///
  /// In ru, this message translates to:
  /// **'Опубликованных версий пока нет'**
  String get updateNoReleases;

  /// No description provided for @updateRateLimited.
  ///
  /// In ru, this message translates to:
  /// **'GitHub временно ограничил запросы. Попробуйте позже.'**
  String get updateRateLimited;

  /// No description provided for @aboutRule_hiring.
  ///
  /// In ru, this message translates to:
  /// **'Сколько у компании вакансий: чем больше (до 5), тем выше балл.'**
  String get aboutRule_hiring;

  /// No description provided for @aboutRule_pay.
  ///
  /// In ru, this message translates to:
  /// **'Указана ли оплата. Дополнительные баллы за сумму в € или тарифную сетку (Tarif, TVöD, IG Metall).'**
  String get aboutRule_pay;

  /// No description provided for @aboutRule_perspective.
  ///
  /// In ru, this message translates to:
  /// **'Есть ли в тексте вакансии Übernahme, unbefristet или Übernahmegarantie.'**
  String get aboutRule_perspective;

  /// No description provided for @aboutRule_transparency.
  ///
  /// In ru, this message translates to:
  /// **'Есть сайт, есть хотя бы один контакт, описание длиннее 600 символов.'**
  String get aboutRule_transparency;

  /// No description provided for @aboutRule_freshness.
  ///
  /// In ru, this message translates to:
  /// **'Самая свежая вакансия: до 14 дней — полный балл, до 45 дней — половина.'**
  String get aboutRule_freshness;

  /// No description provided for @aboutRule_known.
  ///
  /// In ru, this message translates to:
  /// **'Компания найдена в Wikidata.'**
  String get aboutRule_known;

  /// No description provided for @aboutRatingNoVacancies.
  ///
  /// In ru, this message translates to:
  /// **'Для компаний без вакансий учитываются только прозрачность и известность, итог пересчитывается к 100.'**
  String get aboutRatingNoVacancies;

  /// No description provided for @aboutRatingPreliminary.
  ///
  /// In ru, this message translates to:
  /// **'Предварительная оценка считается по данным списка. Уточнённая появляется после открытия карточки.'**
  String get aboutRatingPreliminary;

  /// No description provided for @aboutSourcesIntro.
  ///
  /// In ru, this message translates to:
  /// **'Приложение обращается в интернет только по вашему действию: при поиске, открытии карточки и проверке обновлений.'**
  String get aboutSourcesIntro;

  /// No description provided for @aboutSrcBa.
  ///
  /// In ru, this message translates to:
  /// **'Bundesagentur für Arbeit — основные вакансии Ausbildung и Praktikum.'**
  String get aboutSrcBa;

  /// No description provided for @aboutSrcArbeitnow.
  ///
  /// In ru, this message translates to:
  /// **'Arbeitnow — дополнительные вакансии.'**
  String get aboutSrcArbeitnow;

  /// No description provided for @aboutSrcOsm.
  ///
  /// In ru, this message translates to:
  /// **'OpenStreetMap — компании без вакансий: адреса и контакты.'**
  String get aboutSrcOsm;

  /// No description provided for @aboutSrcPhoton.
  ///
  /// In ru, this message translates to:
  /// **'Photon — подсказки городов и координаты. Если Photon не отвечает: Open-Meteo (названия городов) и Nominatim/OpenStreetMap (почтовые индексы и «моё местоположение»).'**
  String get aboutSrcPhoton;

  /// No description provided for @aboutSrcWikidata.
  ///
  /// In ru, this message translates to:
  /// **'Wikidata и Wikipedia — чем занимается компания.'**
  String get aboutSrcWikidata;

  /// No description provided for @aboutSrcWebsite.
  ///
  /// In ru, this message translates to:
  /// **'Сайты компаний — контакты из разделов Impressum и Kontakt.'**
  String get aboutSrcWebsite;

  /// No description provided for @aboutSrcIhk.
  ///
  /// In ru, this message translates to:
  /// **'IHK Azubi-Stellenmarkt — вакансии Ausbildung и Praktikum от торгово-промышленных палат (читаются со страниц сайта).'**
  String get aboutSrcIhk;

  /// No description provided for @aboutSrcAusbildungde.
  ///
  /// In ru, this message translates to:
  /// **'ausbildung.de — дополнительные вакансии Ausbildung (читаются со страниц сайта).'**
  String get aboutSrcAusbildungde;

  /// No description provided for @aboutSrcCareers.
  ///
  /// In ru, this message translates to:
  /// **'Карьерные страницы компаний — вакансии с сайта компании при открытии карточки.'**
  String get aboutSrcCareers;

  /// No description provided for @aboutNoAi.
  ///
  /// In ru, this message translates to:
  /// **'Нет ИИ и личных ключей API: рейтинг считается по фиксированным правилам.'**
  String get aboutNoAi;

  /// No description provided for @filterTitle.
  ///
  /// In ru, this message translates to:
  /// **'Фильтры'**
  String get filterTitle;

  /// No description provided for @filterStartLabel.
  ///
  /// In ru, this message translates to:
  /// **'Начало обучения'**
  String get filterStartLabel;

  /// No description provided for @filterStartAny.
  ///
  /// In ru, this message translates to:
  /// **'Любое'**
  String get filterStartAny;

  /// No description provided for @filterSchoolLabel.
  ///
  /// In ru, this message translates to:
  /// **'Мой аттестат'**
  String get filterSchoolLabel;

  /// No description provided for @filterSchoolAny.
  ///
  /// In ru, this message translates to:
  /// **'Не важно'**
  String get filterSchoolAny;

  /// No description provided for @filterHint.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии без этих данных не скрываются'**
  String get filterHint;

  /// No description provided for @savedSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить поиск'**
  String get savedSave;

  /// No description provided for @savedSaved.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено'**
  String get savedSaved;

  /// No description provided for @savedRemoveTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Удалить из сохранённых'**
  String get savedRemoveTooltip;

  /// No description provided for @savedListTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённые поиски'**
  String get savedListTitle;

  /// No description provided for @savedLastRun.
  ///
  /// In ru, this message translates to:
  /// **'Последний запуск: {date}'**
  String savedLastRun(String date);

  /// No description provided for @savedNeverRun.
  ///
  /// In ru, this message translates to:
  /// **'Ещё не запускался'**
  String get savedNeverRun;

  /// No description provided for @savedRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get savedRemove;

  /// No description provided for @savedNewCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} новая} other{{count} новых}}'**
  String savedNewCount(int count);

  /// No description provided for @savedNewBadge.
  ///
  /// In ru, this message translates to:
  /// **'новое'**
  String get savedNewBadge;

  /// No description provided for @profAbout.
  ///
  /// In ru, this message translates to:
  /// **'О профессии'**
  String get profAbout;

  /// No description provided for @profDuration.
  ///
  /// In ru, this message translates to:
  /// **'Длительность обучения'**
  String get profDuration;

  /// No description provided for @profKind.
  ///
  /// In ru, this message translates to:
  /// **'Форма обучения'**
  String get profKind;

  /// No description provided for @profWhat.
  ///
  /// In ru, this message translates to:
  /// **'Что делают в этой профессии'**
  String get profWhat;

  /// No description provided for @profRequirements.
  ///
  /// In ru, this message translates to:
  /// **'Требования для поступления'**
  String get profRequirements;

  /// No description provided for @profSchool.
  ///
  /// In ru, this message translates to:
  /// **'Какое образование у начинающих'**
  String get profSchool;

  /// No description provided for @profPay.
  ///
  /// In ru, this message translates to:
  /// **'Оплата во время обучения (Германия)'**
  String get profPay;

  /// No description provided for @profPayState.
  ///
  /// In ru, this message translates to:
  /// **'Оплата во время обучения ({state})'**
  String profPayState(String state);

  /// No description provided for @profGermanTexts.
  ///
  /// In ru, this message translates to:
  /// **'Тексты на немецком — так их публикует BERUFENET (Bundesagentur für Arbeit).'**
  String get profGermanTexts;

  /// No description provided for @profOpenBerufenet.
  ///
  /// In ru, this message translates to:
  /// **'BERUFENET'**
  String get profOpenBerufenet;

  /// No description provided for @profNoInfo.
  ///
  /// In ru, this message translates to:
  /// **'В BERUFENET нет сведений о профессии «{name}».'**
  String profNoInfo(String name);

  /// No description provided for @profFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить сведения о профессии'**
  String get profFailed;

  /// No description provided for @profLoading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка сведений о профессии'**
  String get profLoading;

  /// German term, not translated
  ///
  /// In ru, this message translates to:
  /// **'Anschreiben'**
  String get letterTitle;

  /// No description provided for @letterKindAusbildung.
  ///
  /// In ru, this message translates to:
  /// **'Ausbildung'**
  String get letterKindAusbildung;

  /// No description provided for @letterKindPraktikum.
  ///
  /// In ru, this message translates to:
  /// **'Praktikum'**
  String get letterKindPraktikum;

  /// No description provided for @letterKindInitiativ.
  ///
  /// In ru, this message translates to:
  /// **'Initiativbewerbung'**
  String get letterKindInitiativ;

  /// No description provided for @letterHint.
  ///
  /// In ru, this message translates to:
  /// **'Письмо на немецком. Замените текст в [скобках] своими словами — черновик сохраняется для этой компании.'**
  String get letterHint;

  /// No description provided for @letterVacancy.
  ///
  /// In ru, this message translates to:
  /// **'Вакансия'**
  String get letterVacancy;

  /// No description provided for @letterNoVacancy.
  ///
  /// In ru, this message translates to:
  /// **'Без вакансии'**
  String get letterNoVacancy;

  /// No description provided for @letterReplaceTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заменить текст?'**
  String get letterReplaceTitle;

  /// No description provided for @letterReplaceBody.
  ///
  /// In ru, this message translates to:
  /// **'Ваши правки в письме будут потеряны.'**
  String get letterReplaceBody;

  /// No description provided for @letterReplace.
  ///
  /// In ru, this message translates to:
  /// **'Заменить'**
  String get letterReplace;

  /// No description provided for @letterReset.
  ///
  /// In ru, this message translates to:
  /// **'Заново из шаблона'**
  String get letterReset;

  /// No description provided for @letterNoSender.
  ///
  /// In ru, this message translates to:
  /// **'Укажите свои данные — имя и адрес подставятся в письмо.'**
  String get letterNoSender;

  /// No description provided for @letterSenderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Мои данные для писем'**
  String get letterSenderTitle;

  /// No description provided for @letterSenderHint.
  ///
  /// In ru, this message translates to:
  /// **'Хранятся только на этом устройстве и подставляются в Anschreiben.'**
  String get letterSenderHint;

  /// No description provided for @letterSenderName.
  ///
  /// In ru, this message translates to:
  /// **'Имя и фамилия'**
  String get letterSenderName;

  /// No description provided for @letterSenderStreet.
  ///
  /// In ru, this message translates to:
  /// **'Улица и дом'**
  String get letterSenderStreet;

  /// No description provided for @letterSenderPlzCity.
  ///
  /// In ru, this message translates to:
  /// **'Индекс и город'**
  String get letterSenderPlzCity;

  /// No description provided for @letterSenderPhone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон'**
  String get letterSenderPhone;

  /// No description provided for @letterSenderEmail.
  ///
  /// In ru, this message translates to:
  /// **'E-mail'**
  String get letterSenderEmail;

  /// No description provided for @letterSenderEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Не заполнено'**
  String get letterSenderEmpty;

  /// No description provided for @shareAction.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get shareAction;

  /// No description provided for @shareFooter.
  ///
  /// In ru, this message translates to:
  /// **'Найдено в Jobstellen'**
  String get shareFooter;

  /// No description provided for @shareCopied.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться не удалось — текст скопирован'**
  String get shareCopied;

  /// No description provided for @savedSavedSnack.
  ///
  /// In ru, this message translates to:
  /// **'Поиск сохранён'**
  String get savedSavedSnack;

  /// No description provided for @savedRemovedSnack.
  ///
  /// In ru, this message translates to:
  /// **'Поиск удалён из сохранённых'**
  String get savedRemovedSnack;

  /// No description provided for @typeDualesStudium.
  ///
  /// In ru, this message translates to:
  /// **'Duales Studium'**
  String get typeDualesStudium;

  /// No description provided for @typeAll.
  ///
  /// In ru, this message translates to:
  /// **'Все типы'**
  String get typeAll;

  /// No description provided for @searchTypeHint.
  ///
  /// In ru, this message translates to:
  /// **'Можно выбрать несколько.'**
  String get searchTypeHint;

  /// No description provided for @vacancyCountDual.
  ///
  /// In ru, this message translates to:
  /// **'{count} Duales Studium'**
  String vacancyCountDual(int count);

  /// No description provided for @languageEnglish.
  ///
  /// In ru, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageUkrainian.
  ///
  /// In ru, this message translates to:
  /// **'Українська'**
  String get languageUkrainian;

  /// No description provided for @hideAction.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть'**
  String get hideAction;

  /// No description provided for @hiddenTitle.
  ///
  /// In ru, this message translates to:
  /// **'Скрытые компании'**
  String get hiddenTitle;

  /// No description provided for @hiddenCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =0{Нет скрытых} one{{count} компания} few{{count} компании} other{{count} компаний}}'**
  String hiddenCount(int count);

  /// No description provided for @hiddenEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Скрытых компаний нет. Скрыть компанию можно кнопкой «Скрыть» на её странице или долгим нажатием на карточку в результатах.'**
  String get hiddenEmpty;

  /// No description provided for @hiddenHint.
  ///
  /// In ru, this message translates to:
  /// **'Эти компании не показываются в результатах поиска.'**
  String get hiddenHint;

  /// No description provided for @hiddenSince.
  ///
  /// In ru, this message translates to:
  /// **'Скрыта {date}'**
  String hiddenSince(String date);

  /// No description provided for @hiddenShowAgain.
  ///
  /// In ru, this message translates to:
  /// **'Показать'**
  String get hiddenShowAgain;

  /// No description provided for @hiddenDone.
  ///
  /// In ru, this message translates to:
  /// **'«{name}» скрыта'**
  String hiddenDone(String name);

  /// No description provided for @hiddenRestored.
  ///
  /// In ru, this message translates to:
  /// **'«{name}» снова показывается'**
  String hiddenRestored(String name);

  /// No description provided for @hiddenInResults.
  ///
  /// In ru, this message translates to:
  /// **'Скрыто компаний: {count}'**
  String hiddenInResults(int count);

  /// No description provided for @commuteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Дорога'**
  String get commuteTitle;

  /// No description provided for @commuteLoading.
  ///
  /// In ru, this message translates to:
  /// **'Считаю маршрут…'**
  String get commuteLoading;

  /// No description provided for @commuteNoOrigin.
  ///
  /// In ru, this message translates to:
  /// **'Укажите свой адрес в «Мои данные для писем» в настройках — тогда посчитаю дорогу.'**
  String get commuteNoOrigin;

  /// No description provided for @commuteFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось рассчитать маршрут.'**
  String get commuteFailed;

  /// No description provided for @commuteNone.
  ///
  /// In ru, this message translates to:
  /// **'Поездок на общественном транспорте не найдено.'**
  String get commuteNone;

  /// No description provided for @commuteMinutes.
  ///
  /// In ru, this message translates to:
  /// **'{minutes} мин'**
  String commuteMinutes(int minutes);

  /// No description provided for @commuteHours.
  ///
  /// In ru, this message translates to:
  /// **'{hours} ч {minutes} мин'**
  String commuteHours(int hours, String minutes);

  /// No description provided for @commuteWalk.
  ///
  /// In ru, this message translates to:
  /// **'{duration} пешком'**
  String commuteWalk(String duration);

  /// No description provided for @commuteDirect.
  ///
  /// In ru, this message translates to:
  /// **'без пересадок'**
  String get commuteDirect;

  /// No description provided for @commuteTransfers.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} пересадка} few{{count} пересадки} other{{count} пересадок}}'**
  String commuteTransfers(int count);

  /// No description provided for @commuteFromHome.
  ///
  /// In ru, this message translates to:
  /// **'От вашего адреса: {address}'**
  String commuteFromHome(String address);

  /// No description provided for @commuteFromCenter.
  ///
  /// In ru, this message translates to:
  /// **'От центра поиска ({city}). Для точного расчёта укажите свой адрес в настройках.'**
  String commuteFromCenter(String city);

  /// No description provided for @commuteArrival.
  ///
  /// In ru, this message translates to:
  /// **'Прибытие к 8:00 в ближайший будний день · Transitous'**
  String get commuteArrival;

  /// No description provided for @commuteOpenRoute.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут на карте'**
  String get commuteOpenRoute;

  /// No description provided for @aboutSrcTransit.
  ///
  /// In ru, this message translates to:
  /// **'Transitous — время в пути на общественном транспорте; передаются только координаты начала и конца поездки.'**
  String get aboutSrcTransit;

  /// No description provided for @sourceAzubi.
  ///
  /// In ru, this message translates to:
  /// **'azubi.de'**
  String get sourceAzubi;

  /// No description provided for @sourceAzubiyo.
  ///
  /// In ru, this message translates to:
  /// **'AZUBIYO'**
  String get sourceAzubiyo;

  /// No description provided for @sourceFailedAzubi.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии azubi.de сейчас недоступны.'**
  String get sourceFailedAzubi;

  /// No description provided for @sourceFailedAzubiyo.
  ///
  /// In ru, this message translates to:
  /// **'Вакансии AZUBIYO сейчас недоступны.'**
  String get sourceFailedAzubiyo;

  /// No description provided for @openVacancyAzubi.
  ///
  /// In ru, this message translates to:
  /// **'На azubi.de'**
  String get openVacancyAzubi;

  /// No description provided for @openVacancyAzubiyo.
  ///
  /// In ru, this message translates to:
  /// **'На AZUBIYO'**
  String get openVacancyAzubiyo;

  /// No description provided for @aboutSrcAzubi.
  ///
  /// In ru, this message translates to:
  /// **'azubi.de — дополнительные вакансии Ausbildung, Duales Studium и Praktikum (читаются со страниц сайта).'**
  String get aboutSrcAzubi;

  /// No description provided for @aboutSrcAzubiyo.
  ///
  /// In ru, this message translates to:
  /// **'AZUBIYO — дополнительные вакансии Ausbildung и Duales Studium (читаются со страниц сайта).'**
  String get aboutSrcAzubiyo;

  /// No description provided for @syncTitle.
  ///
  /// In ru, this message translates to:
  /// **'Перенос данных'**
  String get syncTitle;

  /// No description provided for @syncSettingsHint.
  ///
  /// In ru, this message translates to:
  /// **'Между телефоном и ПК по QR-коду, без сервера'**
  String get syncSettingsHint;

  /// No description provided for @syncIntro.
  ///
  /// In ru, this message translates to:
  /// **'Избранное со статусами и заметками, сохранённые поиски, скрытые компании, черновики писем и ваши данные для писем передаются напрямую между устройствами по Wi‑Fi, зашифрованными. Данные обоих устройств объединяются, ничего не удаляется.'**
  String get syncIntro;

  /// No description provided for @syncShowCode.
  ///
  /// In ru, this message translates to:
  /// **'Показать QR-код'**
  String get syncShowCode;

  /// No description provided for @syncShowCodeHint.
  ///
  /// In ru, this message translates to:
  /// **'Отсканируйте его другим устройством'**
  String get syncShowCodeHint;

  /// No description provided for @syncScan.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать QR-код'**
  String get syncScan;

  /// No description provided for @syncScanHint.
  ///
  /// In ru, this message translates to:
  /// **'Код, открытый на другом устройстве'**
  String get syncScanHint;

  /// No description provided for @syncPaste.
  ///
  /// In ru, this message translates to:
  /// **'Вставить код'**
  String get syncPaste;

  /// No description provided for @syncPasteHint.
  ///
  /// In ru, this message translates to:
  /// **'Скопированный на другом устройстве (здесь нет камеры для QR)'**
  String get syncPasteHint;

  /// No description provided for @syncPasteHelp.
  ///
  /// In ru, this message translates to:
  /// **'Откройте QR-код на другом устройстве, нажмите «Копировать код» и передайте текст сюда.'**
  String get syncPasteHelp;

  /// No description provided for @syncPasteLabel.
  ///
  /// In ru, this message translates to:
  /// **'Код (jobstellen-sync:…)'**
  String get syncPasteLabel;

  /// No description provided for @syncPasteInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Это не код переноса Jobstellen.'**
  String get syncPasteInvalid;

  /// No description provided for @syncConnect.
  ///
  /// In ru, this message translates to:
  /// **'Подключиться'**
  String get syncConnect;

  /// No description provided for @syncSameWifi.
  ///
  /// In ru, this message translates to:
  /// **'Оба устройства должны быть в одной сети Wi‑Fi. Гостевые сети часто не дают устройствам видеть друг друга.'**
  String get syncSameWifi;

  /// No description provided for @syncHostHint.
  ///
  /// In ru, this message translates to:
  /// **'Откройте «Перенос данных» на другом устройстве и отсканируйте этот код. Код одноразовый.'**
  String get syncHostHint;

  /// No description provided for @syncWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Ждём другое устройство…'**
  String get syncWaiting;

  /// No description provided for @syncCopyCode.
  ///
  /// In ru, this message translates to:
  /// **'Копировать код'**
  String get syncCopyCode;

  /// No description provided for @syncCodeCopied.
  ///
  /// In ru, this message translates to:
  /// **'Код скопирован'**
  String get syncCodeCopied;

  /// No description provided for @syncFirewallHint.
  ///
  /// In ru, this message translates to:
  /// **'Windows пускает телефон к ПК только в частной сети. Если сеть отмечена как «Общедоступная», откройте Параметры → Сеть и Интернет → ваше подключение (Ethernet или Wi‑Fi) → Тип сетевого профиля → «Частная сеть». Если Windows спросит про доступ к сети, разрешите его.'**
  String get syncFirewallHint;

  /// No description provided for @syncScanAim.
  ///
  /// In ru, this message translates to:
  /// **'Наведите камеру на QR-код другого устройства.'**
  String get syncScanAim;

  /// No description provided for @syncCameraDenied.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа к камере. Разрешите его в настройках телефона.'**
  String get syncCameraDenied;

  /// No description provided for @syncCameraFailed.
  ///
  /// In ru, this message translates to:
  /// **'Камера не запустилась.'**
  String get syncCameraFailed;

  /// No description provided for @syncWorking.
  ///
  /// In ru, this message translates to:
  /// **'Обмен данными…'**
  String get syncWorking;

  /// No description provided for @syncDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get syncDone;

  /// No description provided for @syncReceived.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено или обновлено на этом устройстве:'**
  String get syncReceived;

  /// No description provided for @syncNothingNew.
  ///
  /// In ru, this message translates to:
  /// **'Нового для этого устройства не было — данные уже совпадали.'**
  String get syncNothingNew;

  /// No description provided for @syncBothHint.
  ///
  /// In ru, this message translates to:
  /// **'Другое устройство тоже получило ваши данные.'**
  String get syncBothHint;

  /// No description provided for @syncStatFavorites.
  ///
  /// In ru, this message translates to:
  /// **'Избранное: {count}'**
  String syncStatFavorites(int count);

  /// No description provided for @syncStatSearches.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённые поиски: {count}'**
  String syncStatSearches(int count);

  /// No description provided for @syncStatHidden.
  ///
  /// In ru, this message translates to:
  /// **'Скрытые компании: {count}'**
  String syncStatHidden(int count);

  /// No description provided for @syncStatLetters.
  ///
  /// In ru, this message translates to:
  /// **'Черновики писем: {count}'**
  String syncStatLetters(int count);

  /// No description provided for @syncStatSender.
  ///
  /// In ru, this message translates to:
  /// **'Данные для писем дополнены'**
  String get syncStatSender;

  /// No description provided for @syncClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get syncClose;

  /// No description provided for @syncTryAgain.
  ///
  /// In ru, this message translates to:
  /// **'Ещё раз'**
  String get syncTryAgain;

  /// No description provided for @syncNoNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Нет подключения к локальной сети. Подключитесь к Wi‑Fi.'**
  String get syncNoNetwork;

  /// No description provided for @syncFailedUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось связаться с другим устройством. Проверьте, что оба в одной сети и QR-код на нём ещё открыт. Если код показывает ПК с Windows, сеть на нём должна быть «Частной» (Параметры → Сеть и Интернет). Или наоборот: покажите код на телефоне, нажмите «Копировать код» и вставьте его на ПК.'**
  String get syncFailedUnreachable;

  /// No description provided for @syncFailedRejected.
  ///
  /// In ru, this message translates to:
  /// **'Код устарел. Откройте QR-код заново.'**
  String get syncFailedRejected;

  /// No description provided for @syncFailedIncompatible.
  ///
  /// In ru, this message translates to:
  /// **'На устройствах разные версии Jobstellen. Обновите приложение на обоих.'**
  String get syncFailedIncompatible;

  /// No description provided for @syncFailedBroken.
  ///
  /// In ru, this message translates to:
  /// **'Соединение прервалось. Попробуйте ещё раз.'**
  String get syncFailedBroken;

  /// No description provided for @syncFailedTimeout.
  ///
  /// In ru, this message translates to:
  /// **'Время ожидания истекло — второе устройство не подключилось.'**
  String get syncFailedTimeout;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'ru', 'uk'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
