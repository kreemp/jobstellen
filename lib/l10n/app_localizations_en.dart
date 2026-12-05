// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Jobstellen';

  @override
  String get navSearch => 'Search';

  @override
  String get navFavorites => 'Favorites';

  @override
  String get navSettings => 'Settings';

  @override
  String get placeholderNote => 'This screen is still in progress.';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionClose => 'Close';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionCopied => 'Copied';

  @override
  String get actionUndo => 'Undo';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionSave => 'Save';

  @override
  String get actionShowMore => 'Show more';

  @override
  String get actionShowLess => 'Show less';

  @override
  String get actionOpenWebsite => 'Open website';

  @override
  String get noData => 'No data';

  @override
  String get linkOpenFailed => 'Couldn\'t open the link';

  @override
  String get searchTitle => 'Ausbildung and internships nearby';

  @override
  String get searchProfessionLabel => 'Desired position or profession';

  @override
  String get searchProfessionHint => 'For example, Koch or cook';

  @override
  String get searchProfessionHelper =>
      'You can leave it empty to see everything';

  @override
  String get searchRecentQuery => 'Recent search';

  @override
  String get searchCityLabel => 'City or PLZ';

  @override
  String get searchCityHint => 'Hamburg or 20095';

  @override
  String get searchCityNotFound =>
      'City not found. Check the spelling or enter a PLZ.';

  @override
  String get searchCityError => 'Couldn\'t load city suggestions.';

  @override
  String get searchMyLocation => 'My location';

  @override
  String get searchLocating => 'Finding your location…';

  @override
  String get searchLocationFailed => 'Couldn\'t determine your location.';

  @override
  String get searchRadiusLabel => 'Radius';

  @override
  String radiusKm(int km) {
    return '$km km';
  }

  @override
  String distanceKm(String distance) {
    return '$distance km';
  }

  @override
  String get searchTypeLabel => 'Type of place';

  @override
  String get typeAusbildung => 'Ausbildung';

  @override
  String get typePraktikum => 'Praktikum';

  @override
  String get searchIncludeInitiative => 'Companies without vacancies';

  @override
  String get searchIncludeInitiativeHint =>
      'For an unsolicited application (Initiativbewerbung)';

  @override
  String get searchSubmit => 'Search';

  @override
  String get searchNeedCity => 'Choose a city first';

  @override
  String get searchRecentCities => 'Recent cities';

  @override
  String get searchSubtitle =>
      'Vacancies from Bundesagentur für Arbeit and Arbeitnow, plus nearby companies from OpenStreetMap';

  @override
  String searchProfessionQueryAs(String query) {
    return 'Will search for: $query';
  }

  @override
  String get actionClear => 'Clear';

  @override
  String get resultsTitle => 'Results';

  @override
  String get resultsAnyProfession => 'All professions';

  @override
  String resultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count companies',
      one: '$count company',
    );
    return '$_temp0';
  }

  @override
  String get resultsNoSearch =>
      'Choose a city on the Search tab and companies will appear here.';

  @override
  String get resultsLoading => 'Searching for companies…';

  @override
  String get sortLabel => 'Sort';

  @override
  String get sortRating => 'By rating';

  @override
  String get sortDistance => 'By distance';

  @override
  String get sortDate => 'By date';

  @override
  String get viewList => 'List';

  @override
  String get viewMap => 'Map';

  @override
  String mapNoCoords(int count) {
    return '$count without coordinates';
  }

  @override
  String get initiativeTitle => 'Unsolicited application';

  @override
  String initiativeHeader(int count) {
    return 'Unsolicited application ($count)';
  }

  @override
  String get initiativeExplain =>
      'No vacancies right now, but you can send an unsolicited application.';

  @override
  String get initiativeUnmatched =>
      'No match for the profession, showing all nearby companies';

  @override
  String get initiativeSearching => 'Searching for nearby companies…';

  @override
  String get loadMore => 'Load more';

  @override
  String get loadMoreFailed => 'Couldn\'t load more. Please try again.';

  @override
  String vacancyCountAusbildung(int count) {
    return '$count Ausbildung';
  }

  @override
  String vacancyCountPraktikum(int count) {
    return '$count Praktikum';
  }

  @override
  String get emptyResultsTitle => 'Nothing found';

  @override
  String get emptyResultsBody =>
      'Increase the radius or remove the profession from your search.';

  @override
  String get emptyResultsAction => 'Edit search';

  @override
  String get searchFailedTitle => 'Search failed';

  @override
  String get searchFailedBody =>
      'No source responded. Check your internet connection.';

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
  String get sourceCareers => 'Company website';

  @override
  String get sourceFailedBa =>
      'Bundesagentur für Arbeit vacancies are unavailable right now.';

  @override
  String get sourceFailedArbeitnow =>
      'Arbeitnow vacancies are unavailable right now.';

  @override
  String get sourceFailedOsm =>
      'Companies without vacancies are temporarily unavailable.';

  @override
  String get sourceFailedIhk =>
      'IHK Azubi-Stellenmarkt vacancies are unavailable right now.';

  @override
  String get sourceFailedAusbildungde =>
      'ausbildung.de vacancies are unavailable right now.';

  @override
  String get sourceFailedCareers =>
      'Vacancies from company websites are unavailable right now.';

  @override
  String get mapAttribution => '© OpenStreetMap';

  @override
  String mapMissingCoordinates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count companies without coordinates are not shown',
      one: '$count company without coordinates is not shown',
    );
    return '$_temp0';
  }

  @override
  String get ratingCaption => 'Rating based on open data';

  @override
  String get ratingPreliminary => 'preliminary';

  @override
  String ratingValue(String value) {
    return '$value out of 5';
  }

  @override
  String get ratingWhy => 'Why this rating';

  @override
  String get ratingFewerData =>
      'Little data: only transparency and recognition were counted.';

  @override
  String ratingPoints(int points, int max) {
    return '$points of $max';
  }

  @override
  String get ratingNotApplicable => 'not counted';

  @override
  String get score_hiring => 'Hiring activity';

  @override
  String get score_pay => 'Pay';

  @override
  String get score_perspective => 'Prospects';

  @override
  String get score_transparency => 'Transparency';

  @override
  String get score_freshness => 'Freshness';

  @override
  String get score_known => 'Recognition';

  @override
  String get companyAbout => 'About the company';

  @override
  String companyEmployees(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Employees: $countString';
  }

  @override
  String get companyIndustry => 'Industry';

  @override
  String companyVacancies(int count) {
    return 'Vacancies ($count)';
  }

  @override
  String get companyPros => 'Pros';

  @override
  String get companyCons => 'Cons';

  @override
  String insightCount(int count, int total) {
    return '$count of $total';
  }

  @override
  String get companyContacts => 'Contacts';

  @override
  String get contactsNone => 'No contacts found';

  @override
  String get contactCall => 'Call';

  @override
  String get contactWrite => 'Write';

  @override
  String get contactWebsite => 'Website';

  @override
  String get contactSourceVacancy => 'from the vacancy text';

  @override
  String get contactSourceOsm => 'from OpenStreetMap';

  @override
  String get contactSourceWebsite => 'from the company website';

  @override
  String get contactSourceWikidata => 'from Wikidata';

  @override
  String get openVacancyBa => 'On arbeitsagentur.de';

  @override
  String get openVacancy => 'Open vacancy';

  @override
  String get openVacancyIhk => 'On IHK';

  @override
  String get openVacancyAusbildungde => 'On ausbildung.de';

  @override
  String get openVacancyCareers => 'On the company website';

  @override
  String get openVacancyArbeitnow => 'On Arbeitnow';

  @override
  String get vacancyAlsoOn => 'Also on:';

  @override
  String get contactVacancy => 'Vacancy';

  @override
  String get contactAddress => 'Address';

  @override
  String get actionBack => 'Back';

  @override
  String get companyAttributionWikipedia =>
      'Text: Wikipedia (CC BY-SA 4.0) · data: Wikidata';

  @override
  String get companyAttributionWikidata => 'Data: Wikidata';

  @override
  String vacancyPublished(String date) {
    return 'Published $date';
  }

  @override
  String vacancyStart(String date) {
    return 'Start: $date';
  }

  @override
  String get vacancyShowDescription => 'Show description';

  @override
  String get vacancyHideDescription => 'Hide description';

  @override
  String get vacancyOriginalText =>
      'Vacancy text in German, as in the original.';

  @override
  String get companyLoadingDetails => 'Loading details…';

  @override
  String get companyNotFound => 'Company not found. Run the search again.';

  @override
  String get companyDetailsFailed =>
      'Couldn\'t load details. Showing data from the list.';

  @override
  String get favoriteAdd => 'Add to favorites';

  @override
  String get favoriteRemove => 'Remove from favorites';

  @override
  String get favoriteAdded => 'Added to favorites';

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get favoritesEmptyTitle => 'Nothing here yet';

  @override
  String get favoritesEmptyBody => 'Tap ♡ on a company page to save it here.';

  @override
  String get favoritesRefreshing => 'Refreshing outdated data…';

  @override
  String get statusLabel => 'Status';

  @override
  String get statusInterested => 'Interested';

  @override
  String get statusApplied => 'Applied';

  @override
  String get statusInterview => 'Interview';

  @override
  String get statusAccepted => 'Accepted';

  @override
  String get statusRejected => 'Rejected';

  @override
  String statusChangedOn(String date) {
    return 'Status changed $date';
  }

  @override
  String get favoriteNote => 'Note';

  @override
  String get favoriteNoteHint =>
      'For example, who you wrote to and when to follow up';

  @override
  String favoriteRemoved(String name) {
    return 'Removed from favorites: $name';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System default';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get themeSystem => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsReduceMotion => 'Reduce motion';

  @override
  String get settingsReduceMotionHint => 'Only short fades remain';

  @override
  String get settingsSourcesTitle => 'Search sources';

  @override
  String get settingsSourceNoteScraped =>
      'Reads website pages, may stop working temporarily';

  @override
  String get settingsSourceLastHint =>
      'At least one vacancy source must stay enabled';

  @override
  String get settingsSourceOsmNote =>
      'Companies without vacancies, addresses and contacts';

  @override
  String get settingsSourceCareersNote =>
      'Vacancies from the company website, when opening a company';

  @override
  String get settingsClearCache => 'Clear cache';

  @override
  String get settingsClearCacheHint => 'Favorites will be kept';

  @override
  String get settingsClearCacheConfirmTitle => 'Clear cache?';

  @override
  String get settingsClearCacheConfirmBody =>
      'Cached search results and company data will be deleted. Favorites, saved searches and letter drafts will stay.';

  @override
  String get settingsCacheCleared => 'Cache cleared';

  @override
  String get settingsAbout => 'Data sources and how the rating is calculated';

  @override
  String get aboutSourcesTitle => 'Data sources';

  @override
  String get aboutRatingTitle => 'How the rating is calculated';

  @override
  String get aboutRatingIntro =>
      'The rating is not based on people\'s reviews. It is built from open data about the vacancies and the company.';

  @override
  String get aboutWeight => 'Weight';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsCheckUpdates => 'Check for updates';

  @override
  String get updateChecking => 'Checking…';

  @override
  String updateAvailableTitle(String version) {
    return 'Version $version is available';
  }

  @override
  String get updateChangelog => 'What\'s new';

  @override
  String get updateDownload => 'Download';

  @override
  String get updateLater => 'Later';

  @override
  String get updateUpToDate => 'You have the latest version';

  @override
  String get updateFailed =>
      'Couldn\'t check for updates. Check your internet connection.';

  @override
  String get updateNoAsset => 'This release has no file for your device.';

  @override
  String get updateOpenPage => 'Open release page';

  @override
  String get errorNetwork => 'No internet connection';

  @override
  String get errorTimeout => 'The server didn\'t respond in time';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get insight_uebernahme => 'Übernahme after training';

  @override
  String get insight_tarif => 'Pay according to Tarif';

  @override
  String get insight_bonus_pay => 'Weihnachtsgeld or 13th-month salary';

  @override
  String get insight_vacation => '28+ days of vacation';

  @override
  String get insight_ticket => 'Jobticket or Deutschlandticket';

  @override
  String get insight_training => 'Training and seminars';

  @override
  String get insight_canteen => 'Canteen or meal allowance';

  @override
  String get insight_homeoffice => 'Homeoffice';

  @override
  String get insight_device => 'Laptop or tablet from the company';

  @override
  String get insight_pension => 'Company pension';

  @override
  String get insight_fitness => 'Sports and fitness';

  @override
  String get insight_mentor => 'Mentor and Azubi meetups';

  @override
  String get insight_pay_given => 'Pay stated';

  @override
  String get insight_shifts => 'Shifts, weekends or nights';

  @override
  String get insight_no_pay => 'Pay not stated';

  @override
  String get insight_temp_agency => 'Zeitarbeit';

  @override
  String get insight_private_agency => 'Via an intermediary';

  @override
  String get insight_far => 'Far from the search center';

  @override
  String get insight_no_contact => 'No contacts';

  @override
  String get insight_stale => 'Vacancy older than 60 days';

  @override
  String get osm_craft_bakery => 'Bakery';

  @override
  String get osm_shop_bakery => 'Bakery';

  @override
  String get osm_craft_confectionery => 'Confectionery';

  @override
  String get osm_shop_confectionery => 'Confectionery';

  @override
  String get osm_shop_pastry => 'Confectionery';

  @override
  String get osm_craft_butcher => 'Butcher shop';

  @override
  String get osm_shop_butcher => 'Butcher shop';

  @override
  String get osm_craft_brewery => 'Brewery';

  @override
  String get osm_craft_carpenter => 'Carpentry workshop';

  @override
  String get osm_craft_electrician => 'Electrical installation';

  @override
  String get osm_craft_plumber => 'Plumbing';

  @override
  String get osm_craft_hvac => 'Heating and climate';

  @override
  String get osm_craft_painter => 'Painting workshop';

  @override
  String get osm_craft_roofer => 'Roofing';

  @override
  String get osm_craft_tiler => 'Tiling';

  @override
  String get osm_craft_metal_construction => 'Metalwork';

  @override
  String get osm_craft_builder => 'Construction company';

  @override
  String get osm_craft_gardener => 'Landscaping and gardens';

  @override
  String get osm_craft_glaziery => 'Glazing workshop';

  @override
  String get osm_craft_stonemason => 'Stonemasonry';

  @override
  String get osm_craft_dental_technician => 'Dental laboratory';

  @override
  String get osm_craft_photographer => 'Photo studio';

  @override
  String get osm_craft_printer => 'Print shop';

  @override
  String get osm_craft_tailor => 'Tailor';

  @override
  String get osm_craft_jeweller => 'Jewelry workshop';

  @override
  String get osm_craft_yes => 'Craft workshop';

  @override
  String get osm_shop_hairdresser => 'Hair salon';

  @override
  String get osm_shop_beauty => 'Beauty salon';

  @override
  String get osm_shop_optician => 'Optician';

  @override
  String get osm_shop_hearing_aids => 'Hearing aids';

  @override
  String get osm_shop_medical_supply => 'Medical supplies';

  @override
  String get osm_shop_car_repair => 'Car repair shop';

  @override
  String get osm_shop_car => 'Car dealership';

  @override
  String get osm_shop_bicycle => 'Bicycle shop';

  @override
  String get osm_shop_supermarket => 'Supermarket';

  @override
  String get osm_shop_convenience => 'Grocery store';

  @override
  String get osm_shop_department_store => 'Department store';

  @override
  String get osm_shop_clothes => 'Clothing store';

  @override
  String get osm_shop_florist => 'Flower shop';

  @override
  String get osm_shop_books => 'Bookstore';

  @override
  String get osm_office_it => 'IT company';

  @override
  String get osm_office_company => 'Company office';

  @override
  String get osm_office_lawyer => 'Law firm';

  @override
  String get osm_office_notary => 'Notary';

  @override
  String get osm_office_tax_advisor => 'Tax advisor';

  @override
  String get osm_office_insurance => 'Insurance';

  @override
  String get osm_office_financial => 'Financial services';

  @override
  String get osm_office_architect => 'Architecture firm';

  @override
  String get osm_office_engineer => 'Engineering firm';

  @override
  String get osm_office_estate_agent => 'Real estate agency';

  @override
  String get osm_office_advertising_agency => 'Advertising agency';

  @override
  String get osm_office_logistics => 'Logistics';

  @override
  String get osm_office_employment_agency => 'Staffing agency';

  @override
  String get osm_office_government => 'Government office';

  @override
  String get osm_office_yes => 'Office';

  @override
  String get osm_industrial_factory => 'Factory';

  @override
  String get osm_industrial_warehouse => 'Warehouse';

  @override
  String get osm_industrial_yes => 'Industrial company';

  @override
  String get osm_amenity_restaurant => 'Restaurant';

  @override
  String get osm_amenity_cafe => 'Café';

  @override
  String get osm_amenity_fast_food => 'Fast food';

  @override
  String get osm_amenity_doctors => 'Medical practice';

  @override
  String get osm_amenity_dentist => 'Dental practice';

  @override
  String get osm_amenity_clinic => 'Clinic';

  @override
  String get osm_amenity_hospital => 'Hospital';

  @override
  String get osm_amenity_pharmacy => 'Pharmacy';

  @override
  String get osm_amenity_kindergarten => 'Kindergarten';

  @override
  String get osm_amenity_nursing_home => 'Nursing home';

  @override
  String get osm_amenity_veterinary => 'Veterinary clinic';

  @override
  String get osm_amenity_bank => 'Bank';

  @override
  String get osm_healthcare_doctor => 'Medical practice';

  @override
  String get osm_healthcare_dentist => 'Dental practice';

  @override
  String get osm_healthcare_clinic => 'Clinic';

  @override
  String get osm_healthcare_hospital => 'Hospital';

  @override
  String get osm_healthcare_pharmacy => 'Pharmacy';

  @override
  String get osm_healthcare_physiotherapist => 'Physiotherapy';

  @override
  String get osm_healthcare_occupational_therapist => 'Occupational therapy';

  @override
  String get osm_healthcare_speech_therapist => 'Speech therapy';

  @override
  String get osm_tourism_hotel => 'Hotel';

  @override
  String get osm_tourism_guest_house => 'Guest house';

  @override
  String get updateNotConfigured => 'Updates are not set up yet';

  @override
  String get updateNoReleases => 'No published versions yet';

  @override
  String get updateRateLimited =>
      'GitHub has temporarily limited requests. Try again later.';

  @override
  String get aboutRule_hiring =>
      'How many vacancies the company has: the more (up to 5), the higher the score.';

  @override
  String get aboutRule_pay =>
      'Whether pay is stated. Extra points for an amount in € or a pay scale (Tarif, TVöD, IG Metall).';

  @override
  String get aboutRule_perspective =>
      'Whether the vacancy text mentions Übernahme, unbefristet or Übernahmegarantie.';

  @override
  String get aboutRule_transparency =>
      'Has a website, at least one contact, and a description longer than 600 characters.';

  @override
  String get aboutRule_freshness =>
      'The newest vacancy: up to 14 days old gets full points, up to 45 days gets half.';

  @override
  String get aboutRule_known => 'The company is found in Wikidata.';

  @override
  String get aboutRatingNoVacancies =>
      'For companies without vacancies, only transparency and recognition count, and the total is rescaled to 100.';

  @override
  String get aboutRatingPreliminary =>
      'The preliminary rating is based on list data. A refined one appears after you open the company.';

  @override
  String get aboutSourcesIntro =>
      'The app goes online only when you act: when searching, opening a company and checking for updates.';

  @override
  String get aboutSrcBa =>
      'Bundesagentur für Arbeit — the main Ausbildung and Praktikum vacancies.';

  @override
  String get aboutSrcArbeitnow => 'Arbeitnow — additional vacancies.';

  @override
  String get aboutSrcOsm =>
      'OpenStreetMap — companies without vacancies: addresses and contacts.';

  @override
  String get aboutSrcPhoton =>
      'Photon — city suggestions and coordinates. If Photon does not answer: Open-Meteo (place names) and Nominatim/OpenStreetMap (postcodes and “My location”).';

  @override
  String get aboutSrcWikidata =>
      'Wikidata and Wikipedia — what the company does.';

  @override
  String get aboutSrcWebsite =>
      'Company websites — contacts from the Impressum and Kontakt pages.';

  @override
  String get aboutSrcIhk =>
      'IHK Azubi-Stellenmarkt — Ausbildung and Praktikum vacancies from the chambers of commerce and industry (read from website pages).';

  @override
  String get aboutSrcAusbildungde =>
      'ausbildung.de — additional Ausbildung vacancies (read from website pages).';

  @override
  String get aboutSrcCareers =>
      'Company career pages — vacancies from the company website, when opening a company.';

  @override
  String get aboutNoAi =>
      'No AI and no personal API keys: the rating is calculated by fixed rules.';

  @override
  String get filterTitle => 'Filters';

  @override
  String get filterStartLabel => 'Training start';

  @override
  String get filterStartAny => 'Any';

  @override
  String get filterSchoolLabel => 'My school certificate';

  @override
  String get filterSchoolAny => 'Doesn\'t matter';

  @override
  String get filterHint => 'Vacancies without this information are not hidden';

  @override
  String get savedSave => 'Save search';

  @override
  String get savedSaved => 'Saved';

  @override
  String get savedRemoveTooltip => 'Remove from saved';

  @override
  String get savedListTitle => 'Saved searches';

  @override
  String savedLastRun(String date) {
    return 'Last run: $date';
  }

  @override
  String get savedNeverRun => 'Not run yet';

  @override
  String get savedRemove => 'Delete';

  @override
  String savedNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new',
      one: '$count new',
    );
    return '$_temp0';
  }

  @override
  String get savedNewBadge => 'new';

  @override
  String get profAbout => 'About the profession';

  @override
  String get profDuration => 'Training duration';

  @override
  String get profKind => 'Type of training';

  @override
  String get profWhat => 'What people do in this profession';

  @override
  String get profRequirements => 'Entry requirements';

  @override
  String get profSchool => 'Typical education of beginners';

  @override
  String get profPay => 'Pay during training (Germany)';

  @override
  String profPayState(String state) {
    return 'Pay during training ($state)';
  }

  @override
  String get profGermanTexts =>
      'Texts are in German, as published by BERUFENET (Bundesagentur für Arbeit).';

  @override
  String get profOpenBerufenet => 'BERUFENET';

  @override
  String profNoInfo(String name) {
    return 'BERUFENET has no information on the profession “$name”.';
  }

  @override
  String get profFailed => 'Couldn\'t load the profession information';

  @override
  String get profLoading => 'Loading profession information';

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
      'The letter is in German. Replace the text in [brackets] with your own words — the draft is saved for this company.';

  @override
  String get letterVacancy => 'Vacancy';

  @override
  String get letterNoVacancy => 'No vacancy';

  @override
  String get letterReplaceTitle => 'Replace the text?';

  @override
  String get letterReplaceBody => 'Your edits to the letter will be lost.';

  @override
  String get letterReplace => 'Replace';

  @override
  String get letterReset => 'Reset to template';

  @override
  String get letterNoSender =>
      'Enter your details — your name and address will be filled into the letter.';

  @override
  String get letterSenderTitle => 'My details for letters';

  @override
  String get letterSenderHint =>
      'Stored only on this device and filled into the Anschreiben.';

  @override
  String get letterSenderName => 'Full name';

  @override
  String get letterSenderStreet => 'Street and number';

  @override
  String get letterSenderPlzCity => 'Postcode and city';

  @override
  String get letterSenderPhone => 'Phone';

  @override
  String get letterSenderEmail => 'E-mail';

  @override
  String get letterSenderEmpty => 'Not filled in';

  @override
  String get shareAction => 'Share';

  @override
  String get shareFooter => 'Found in Jobstellen';

  @override
  String get shareCopied => 'Couldn\'t share — the text was copied';

  @override
  String get savedSavedSnack => 'Search saved';

  @override
  String get savedRemovedSnack => 'Search removed from saved';

  @override
  String get typeDualesStudium => 'Duales Studium';

  @override
  String get typeAll => 'All types';

  @override
  String get searchTypeHint => 'You can pick several.';

  @override
  String vacancyCountDual(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dual study places',
      one: '$count dual study place',
    );
    return '$_temp0';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUkrainian => 'Українська';

  @override
  String get hideAction => 'Hide';

  @override
  String get hiddenTitle => 'Hidden companies';

  @override
  String hiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count companies',
      one: '$count company',
      zero: 'No companies',
    );
    return '$_temp0';
  }

  @override
  String get hiddenEmpty =>
      'No hidden companies. Hide one with “Hide” on its page or by long-pressing its card in the results.';

  @override
  String get hiddenHint => 'These companies do not appear in search results.';

  @override
  String hiddenSince(String date) {
    return 'Hidden on $date';
  }

  @override
  String get hiddenShowAgain => 'Show again';

  @override
  String hiddenDone(String name) {
    return '“$name” hidden';
  }

  @override
  String hiddenRestored(String name) {
    return '“$name” is shown again';
  }

  @override
  String hiddenInResults(int count) {
    return 'Hidden companies: $count';
  }

  @override
  String get commuteTitle => 'Getting there';

  @override
  String get commuteLoading => 'Finding a connection…';

  @override
  String get commuteNoOrigin =>
      'Enter your address under “My details for letters” in Settings to get the travel time.';

  @override
  String get commuteFailed => 'Could not calculate the route.';

  @override
  String get commuteNone => 'No public transport connection found.';

  @override
  String commuteMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String commuteHours(int hours, String minutes) {
    return '$hours h $minutes min';
  }

  @override
  String commuteWalk(String duration) {
    return '$duration on foot';
  }

  @override
  String get commuteDirect => 'no changes';

  @override
  String commuteTransfers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '$count change',
    );
    return '$_temp0';
  }

  @override
  String commuteFromHome(String address) {
    return 'From your address: $address';
  }

  @override
  String commuteFromCenter(String city) {
    return 'From the search centre ($city). Enter your address in Settings for an exact route.';
  }

  @override
  String get commuteArrival =>
      'Arriving by 8:00 on the next weekday · Transitous';

  @override
  String get commuteOpenRoute => 'Route on the map';

  @override
  String get aboutSrcTransit =>
      'Transitous — public transport travel times; only the start and end coordinates are sent.';

  @override
  String get sourceAzubi => 'azubi.de';

  @override
  String get sourceAzubiyo => 'AZUBIYO';

  @override
  String get sourceFailedAzubi =>
      'Vacancies from azubi.de are unavailable right now.';

  @override
  String get sourceFailedAzubiyo =>
      'Vacancies from AZUBIYO are unavailable right now.';

  @override
  String get openVacancyAzubi => 'On azubi.de';

  @override
  String get openVacancyAzubiyo => 'On AZUBIYO';

  @override
  String get aboutSrcAzubi =>
      'azubi.de — more Ausbildung, dual study and internship vacancies (read from the website’s pages).';

  @override
  String get aboutSrcAzubiyo =>
      'AZUBIYO — more Ausbildung and dual study vacancies (read from the website’s pages).';

  @override
  String get syncTitle => 'Transfer data';

  @override
  String get syncSettingsHint => 'Between phone and PC via QR code, no server';

  @override
  String get syncIntro =>
      'Favorites with their status and notes, saved searches, hidden companies, letter drafts and your sender details go straight from device to device over Wi‑Fi, encrypted. The data of both devices is merged; nothing is deleted.';

  @override
  String get syncShowCode => 'Show QR code';

  @override
  String get syncShowCodeHint => 'Scan it with the other device';

  @override
  String get syncScan => 'Scan QR code';

  @override
  String get syncScanHint => 'The code shown on the other device';

  @override
  String get syncPaste => 'Paste code';

  @override
  String get syncPasteHint => 'Copied on the other device (no QR scanner here)';

  @override
  String get syncPasteHelp =>
      'Open the QR code on the other device, tap “Copy code” and paste the text here.';

  @override
  String get syncPasteLabel => 'Code (jobstellen-sync:…)';

  @override
  String get syncPasteInvalid => 'This is not a Jobstellen transfer code.';

  @override
  String get syncConnect => 'Connect';

  @override
  String get syncSameWifi =>
      'Both devices must be on the same Wi‑Fi. Guest networks often keep devices from seeing each other.';

  @override
  String get syncHostHint =>
      'Open “Transfer data” on the other device and scan this code. It works only once.';

  @override
  String get syncWaiting => 'Waiting for the other device…';

  @override
  String get syncCopyCode => 'Copy code';

  @override
  String get syncCodeCopied => 'Code copied';

  @override
  String get syncFirewallHint =>
      'Windows lets the phone reach the PC only on a private network. If the network is marked “Public”, open Settings → Network & internet → your connection (Ethernet or Wi‑Fi) → Network profile type → “Private network”. If Windows asks about network access, allow it.';

  @override
  String get syncScanAim => 'Point the camera at the other device’s QR code.';

  @override
  String get syncCameraDenied =>
      'No camera access. Allow it in the phone settings.';

  @override
  String get syncCameraFailed => 'The camera did not start.';

  @override
  String get syncWorking => 'Exchanging data…';

  @override
  String get syncDone => 'Done';

  @override
  String get syncReceived => 'Added or updated on this device:';

  @override
  String get syncNothingNew =>
      'Nothing new for this device — the data already matched.';

  @override
  String get syncBothHint => 'The other device received your data too.';

  @override
  String syncStatFavorites(int count) {
    return 'Favorites: $count';
  }

  @override
  String syncStatSearches(int count) {
    return 'Saved searches: $count';
  }

  @override
  String syncStatHidden(int count) {
    return 'Hidden companies: $count';
  }

  @override
  String syncStatLetters(int count) {
    return 'Letter drafts: $count';
  }

  @override
  String get syncStatSender => 'Sender details filled in';

  @override
  String get syncClose => 'Close';

  @override
  String get syncTryAgain => 'Try again';

  @override
  String get syncNoNetwork => 'No local network connection. Connect to Wi‑Fi.';

  @override
  String get syncFailedUnreachable =>
      'Could not reach the other device. Check that both are on the same network and the QR code is still open there. If a Windows PC shows the code, its network must be “Private” (Settings → Network & internet). Or the other way round: show the code on the phone, tap “Copy code” and paste it on the PC.';

  @override
  String get syncFailedRejected =>
      'The code is no longer valid. Open the QR code again.';

  @override
  String get syncFailedIncompatible =>
      'The devices run different Jobstellen versions. Update the app on both.';

  @override
  String get syncFailedBroken => 'The connection broke off. Please try again.';

  @override
  String get syncFailedTimeout =>
      'Timed out — the other device did not connect.';
}
