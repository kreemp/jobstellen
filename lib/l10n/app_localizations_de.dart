// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Jobstellen';

  @override
  String get navSearch => 'Suche';

  @override
  String get navFavorites => 'Favoriten';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get placeholderNote => 'Dieser Bildschirm ist noch in Arbeit.';

  @override
  String get actionRetry => 'Erneut versuchen';

  @override
  String get actionCancel => 'Abbrechen';

  @override
  String get actionClose => 'Schließen';

  @override
  String get actionCopy => 'Kopieren';

  @override
  String get actionCopied => 'Kopiert';

  @override
  String get actionUndo => 'Rückgängig';

  @override
  String get actionDelete => 'Löschen';

  @override
  String get actionSave => 'Speichern';

  @override
  String get actionShowMore => 'Mehr anzeigen';

  @override
  String get actionShowLess => 'Weniger anzeigen';

  @override
  String get actionOpenWebsite => 'Website öffnen';

  @override
  String get noData => 'Keine Daten';

  @override
  String get linkOpenFailed => 'Link konnte nicht geöffnet werden';

  @override
  String get searchTitle => 'Ausbildung und Praktikum in deiner Nähe';

  @override
  String get searchProfessionLabel => 'Wunschberuf oder Stelle';

  @override
  String get searchProfessionHint => 'Zum Beispiel Koch oder Bäcker';

  @override
  String get searchProfessionHelper => 'Leer lassen, um alle Stellen zu sehen';

  @override
  String get searchRecentQuery => 'Letzte Suche';

  @override
  String get searchCityLabel => 'Ort oder PLZ';

  @override
  String get searchCityHint => 'Hamburg oder 20095';

  @override
  String get searchCityNotFound =>
      'Ort nicht gefunden. Prüfe die Schreibweise oder gib eine PLZ ein.';

  @override
  String get searchCityError => 'Ortsvorschläge konnten nicht geladen werden.';

  @override
  String get searchMyLocation => 'Mein Standort';

  @override
  String get searchLocating => 'Standort wird ermittelt…';

  @override
  String get searchLocationFailed => 'Standort konnte nicht ermittelt werden.';

  @override
  String get searchRadiusLabel => 'Umkreis';

  @override
  String radiusKm(int km) {
    return '$km km';
  }

  @override
  String distanceKm(String distance) {
    return '$distance km';
  }

  @override
  String get searchTypeLabel => 'Art der Stelle';

  @override
  String get typeAusbildung => 'Ausbildung';

  @override
  String get typePraktikum => 'Praktikum';

  @override
  String get searchIncludeInitiative => 'Firmen ohne Stellenangebote';

  @override
  String get searchIncludeInitiativeHint => 'Für eine Initiativbewerbung';

  @override
  String get searchSubmit => 'Suchen';

  @override
  String get searchNeedCity => 'Wähle zuerst einen Ort';

  @override
  String get searchRecentCities => 'Zuletzt gesuchte Orte';

  @override
  String get searchSubtitle =>
      'Stellen der Bundesagentur für Arbeit und von Arbeitnow, dazu Firmen in der Nähe aus OpenStreetMap';

  @override
  String searchProfessionQueryAs(String query) {
    return 'Gesucht wird: $query';
  }

  @override
  String get actionClear => 'Leeren';

  @override
  String get resultsTitle => 'Ergebnisse';

  @override
  String get resultsAnyProfession => 'Alle Berufe';

  @override
  String resultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Firmen',
      one: '$count Firma',
    );
    return '$_temp0';
  }

  @override
  String get resultsNoSearch =>
      'Wähle im Tab „Suche“ einen Ort, dann erscheinen hier die Firmen.';

  @override
  String get resultsLoading => 'Firmen werden gesucht…';

  @override
  String get sortLabel => 'Sortierung';

  @override
  String get sortRating => 'Nach Bewertung';

  @override
  String get sortDistance => 'Nach Entfernung';

  @override
  String get sortDate => 'Nach Datum';

  @override
  String get viewList => 'Liste';

  @override
  String get viewMap => 'Karte';

  @override
  String mapNoCoords(int count) {
    return '$count ohne Koordinaten';
  }

  @override
  String get initiativeTitle => 'Initiativbewerbung';

  @override
  String initiativeHeader(int count) {
    return 'Initiativbewerbung ($count)';
  }

  @override
  String get initiativeExplain =>
      'Gerade keine offenen Stellen, aber eine Initiativbewerbung ist möglich.';

  @override
  String get initiativeUnmatched =>
      'Nicht nach Beruf gefiltert, alle Firmen in der Nähe';

  @override
  String get initiativeSearching => 'Suche Firmen in der Nähe…';

  @override
  String get loadMore => 'Mehr laden';

  @override
  String get loadMoreFailed =>
      'Weitere Ergebnisse konnten nicht geladen werden. Versuch es noch einmal.';

  @override
  String vacancyCountAusbildung(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Ausbildungsplätze',
      one: '$count Ausbildungsplatz',
    );
    return '$_temp0';
  }

  @override
  String vacancyCountPraktikum(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Praktika',
      one: '$count Praktikum',
    );
    return '$_temp0';
  }

  @override
  String get emptyResultsTitle => 'Nichts gefunden';

  @override
  String get emptyResultsBody =>
      'Vergrößere den Umkreis oder lass den Beruf weg.';

  @override
  String get emptyResultsAction => 'Suche ändern';

  @override
  String get searchFailedTitle => 'Suche fehlgeschlagen';

  @override
  String get searchFailedBody =>
      'Keine Quelle hat geantwortet. Prüfe deine Internetverbindung.';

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
  String get sourceCareers => 'Firmenwebsite';

  @override
  String get sourceFailedBa =>
      'Stellen der Bundesagentur für Arbeit sind gerade nicht erreichbar.';

  @override
  String get sourceFailedArbeitnow =>
      'Stellen von Arbeitnow sind gerade nicht erreichbar.';

  @override
  String get sourceFailedOsm =>
      'Firmen ohne Stellenangebote sind vorübergehend nicht verfügbar.';

  @override
  String get sourceFailedIhk =>
      'Stellen des IHK Azubi-Stellenmarkts sind gerade nicht erreichbar.';

  @override
  String get sourceFailedAusbildungde =>
      'Stellen von ausbildung.de sind gerade nicht erreichbar.';

  @override
  String get sourceFailedCareers =>
      'Stellen von der Firmenwebsite sind gerade nicht erreichbar.';

  @override
  String get mapAttribution => '© OpenStreetMap';

  @override
  String mapMissingCoordinates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Firmen ohne Koordinaten werden nicht angezeigt',
      one: '$count Firma ohne Koordinaten wird nicht angezeigt',
    );
    return '$_temp0';
  }

  @override
  String get ratingCaption => 'Bewertung aus offenen Daten';

  @override
  String get ratingPreliminary => 'vorläufig';

  @override
  String ratingValue(String value) {
    return '$value von 5';
  }

  @override
  String get ratingWhy => 'Warum diese Bewertung';

  @override
  String get ratingFewerData =>
      'Wenige Daten: nur Transparenz und Bekanntheit fließen ein.';

  @override
  String ratingPoints(int points, int max) {
    return '$points von $max';
  }

  @override
  String get ratingNotApplicable => 'nicht berücksichtigt';

  @override
  String get score_hiring => 'Einstellungsaktivität';

  @override
  String get score_pay => 'Vergütung';

  @override
  String get score_perspective => 'Perspektive';

  @override
  String get score_transparency => 'Transparenz';

  @override
  String get score_freshness => 'Aktualität';

  @override
  String get score_known => 'Bekanntheit';

  @override
  String get companyAbout => 'Über die Firma';

  @override
  String companyEmployees(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Mitarbeitende';
  }

  @override
  String get companyIndustry => 'Branche';

  @override
  String companyVacancies(int count) {
    return 'Stellen ($count)';
  }

  @override
  String get companyPros => 'Vorteile';

  @override
  String get companyCons => 'Nachteile';

  @override
  String insightCount(int count, int total) {
    return '$count von $total';
  }

  @override
  String get companyContacts => 'Kontakt';

  @override
  String get contactsNone => 'Keine Kontaktdaten gefunden';

  @override
  String get contactCall => 'Anrufen';

  @override
  String get contactWrite => 'E-Mail schreiben';

  @override
  String get contactWebsite => 'Website';

  @override
  String get contactSourceVacancy => 'aus der Stellenanzeige';

  @override
  String get contactSourceOsm => 'aus OpenStreetMap';

  @override
  String get contactSourceWebsite => 'von der Firmenwebsite';

  @override
  String get contactSourceWikidata => 'aus Wikidata';

  @override
  String get openVacancyBa => 'Auf arbeitsagentur.de';

  @override
  String get openVacancy => 'Stelle öffnen';

  @override
  String get openVacancyIhk => 'Zur IHK';

  @override
  String get openVacancyAusbildungde => 'Auf ausbildung.de';

  @override
  String get openVacancyCareers => 'Zur Firmenwebsite';

  @override
  String get openVacancyArbeitnow => 'Auf Arbeitnow';

  @override
  String get vacancyAlsoOn => 'Auch auf:';

  @override
  String get contactVacancy => 'Stellenanzeige';

  @override
  String get contactAddress => 'Adresse';

  @override
  String get actionBack => 'Zurück';

  @override
  String get companyAttributionWikipedia =>
      'Text: Wikipedia (CC BY-SA 4.0) · Daten: Wikidata';

  @override
  String get companyAttributionWikidata => 'Daten: Wikidata';

  @override
  String vacancyPublished(String date) {
    return 'Veröffentlicht am $date';
  }

  @override
  String vacancyStart(String date) {
    return 'Beginn: $date';
  }

  @override
  String get vacancyShowDescription => 'Beschreibung anzeigen';

  @override
  String get vacancyHideDescription => 'Beschreibung ausblenden';

  @override
  String get vacancyOriginalText => 'Originaltext der Stellenanzeige.';

  @override
  String get companyLoadingDetails => 'Details werden geladen…';

  @override
  String get companyNotFound =>
      'Firma nicht gefunden. Starte die Suche erneut.';

  @override
  String get companyDetailsFailed =>
      'Details konnten nicht geladen werden. Angezeigt werden die Daten aus der Liste.';

  @override
  String get favoriteAdd => 'Merken';

  @override
  String get favoriteRemove => 'Nicht mehr merken';

  @override
  String get favoriteAdded => 'Gemerkt';

  @override
  String get favoritesTitle => 'Favoriten';

  @override
  String get favoritesEmptyTitle => 'Noch nichts gemerkt';

  @override
  String get favoritesEmptyBody =>
      'Tippe auf der Firmenseite auf ♡, um sie hier zu speichern.';

  @override
  String get favoritesRefreshing => 'Veraltete Daten werden aktualisiert…';

  @override
  String get statusLabel => 'Status';

  @override
  String get statusInterested => 'Interessant';

  @override
  String get statusApplied => 'Beworben';

  @override
  String get statusInterview => 'Vorstellungsgespräch';

  @override
  String get statusAccepted => 'Zusage';

  @override
  String get statusRejected => 'Absage';

  @override
  String statusChangedOn(String date) {
    return 'Status geändert am $date';
  }

  @override
  String get favoriteNote => 'Notiz';

  @override
  String get favoriteNoteHint =>
      'Zum Beispiel, wem du geschrieben hast und wann du nachfragst';

  @override
  String favoriteRemoved(String name) {
    return '$name entfernt';
  }

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String get settingsLanguageSystem => 'Systemsprache';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get settingsTheme => 'Design';

  @override
  String get themeSystem => 'Wie im System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get settingsReduceMotion => 'Weniger Animationen';

  @override
  String get settingsReduceMotionHint => 'Nur kurze Überblendungen bleiben';

  @override
  String get settingsSourcesTitle => 'Suchquellen';

  @override
  String get settingsSourceNoteScraped =>
      'Liest Webseiten aus, kann zeitweise ausfallen';

  @override
  String get settingsSourceLastHint =>
      'Mindestens eine Stellenquelle muss aktiv bleiben';

  @override
  String get settingsSourceOsmNote =>
      'Firmen ohne Stellen, Adressen und Kontakte';

  @override
  String get settingsSourceCareersNote =>
      'Stellen von der Firmenwebsite, beim Öffnen einer Karte';

  @override
  String get settingsClearCache => 'Cache leeren';

  @override
  String get settingsClearCacheHint => 'Favoriten bleiben erhalten';

  @override
  String get settingsClearCacheConfirmTitle => 'Cache leeren?';

  @override
  String get settingsClearCacheConfirmBody =>
      'Zwischengespeicherte Suchergebnisse und Firmendaten werden gelöscht. Favoriten, gespeicherte Suchen und Anschreiben-Entwürfe bleiben.';

  @override
  String get settingsCacheCleared => 'Cache geleert';

  @override
  String get settingsAbout => 'Datenquellen und Bewertung';

  @override
  String get aboutSourcesTitle => 'Datenquellen';

  @override
  String get aboutRatingTitle => 'So entsteht die Bewertung';

  @override
  String get aboutRatingIntro =>
      'Die Bewertung stammt nicht von Mitarbeitenden. Sie wird aus offenen Daten über Stellen und Firma berechnet.';

  @override
  String get aboutWeight => 'Gewicht';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsCheckUpdates => 'Nach Updates suchen';

  @override
  String get updateChecking => 'Wird geprüft…';

  @override
  String updateAvailableTitle(String version) {
    return 'Version $version ist verfügbar';
  }

  @override
  String get updateChangelog => 'Neuerungen';

  @override
  String get updateDownload => 'Herunterladen';

  @override
  String get updateLater => 'Später';

  @override
  String get updateUpToDate => 'Du hast die neueste Version';

  @override
  String get updateFailed =>
      'Updates konnten nicht geprüft werden. Prüfe deine Internetverbindung.';

  @override
  String get updateNoAsset =>
      'Dieses Release enthält keine Datei für dein Gerät.';

  @override
  String get updateOpenPage => 'Release-Seite öffnen';

  @override
  String get errorNetwork => 'Keine Internetverbindung';

  @override
  String get errorTimeout => 'Der Server hat nicht rechtzeitig geantwortet';

  @override
  String get errorGeneric =>
      'Etwas ist schiefgelaufen. Versuch es noch einmal.';

  @override
  String get insight_uebernahme => 'Übernahmechance';

  @override
  String get insight_tarif => 'Tarifliche Vergütung';

  @override
  String get insight_bonus_pay => 'Weihnachts- oder Urlaubsgeld';

  @override
  String get insight_vacation => '28+ Urlaubstage';

  @override
  String get insight_ticket => 'Jobticket';

  @override
  String get insight_training => 'Weiterbildung';

  @override
  String get insight_canteen => 'Kantine oder Essenszuschuss';

  @override
  String get insight_homeoffice => 'Homeoffice';

  @override
  String get insight_device => 'Laptop oder Tablet gestellt';

  @override
  String get insight_pension => 'Betriebliche Altersvorsorge';

  @override
  String get insight_fitness => 'Fitnessangebot';

  @override
  String get insight_mentor => 'Mentoring und Azubi-Events';

  @override
  String get insight_pay_given => 'Vergütung angegeben';

  @override
  String get insight_shifts => 'Schicht-, Wochenend- oder Nachtarbeit';

  @override
  String get insight_no_pay => 'Keine Angabe zur Vergütung';

  @override
  String get insight_temp_agency => 'Zeitarbeit';

  @override
  String get insight_private_agency => 'Private Arbeitsvermittlung';

  @override
  String get insight_far => 'Weit vom Suchort entfernt';

  @override
  String get insight_no_contact => 'Keine Kontaktdaten';

  @override
  String get insight_stale => 'Anzeige älter als 60 Tage';

  @override
  String get osm_craft_bakery => 'Bäckerei';

  @override
  String get osm_shop_bakery => 'Bäckerei';

  @override
  String get osm_craft_confectionery => 'Konditorei';

  @override
  String get osm_shop_confectionery => 'Konditorei';

  @override
  String get osm_shop_pastry => 'Konditorei';

  @override
  String get osm_craft_butcher => 'Metzgerei';

  @override
  String get osm_shop_butcher => 'Metzgerei';

  @override
  String get osm_craft_brewery => 'Brauerei';

  @override
  String get osm_craft_carpenter => 'Tischlerei';

  @override
  String get osm_craft_electrician => 'Elektrobetrieb';

  @override
  String get osm_craft_plumber => 'Sanitärbetrieb';

  @override
  String get osm_craft_hvac => 'Heizung und Klima';

  @override
  String get osm_craft_painter => 'Malerbetrieb';

  @override
  String get osm_craft_roofer => 'Dachdeckerei';

  @override
  String get osm_craft_tiler => 'Fliesenleger';

  @override
  String get osm_craft_metal_construction => 'Metallbau';

  @override
  String get osm_craft_builder => 'Baufirma';

  @override
  String get osm_craft_gardener => 'Garten- und Landschaftsbau';

  @override
  String get osm_craft_glaziery => 'Glaserei';

  @override
  String get osm_craft_stonemason => 'Steinmetz';

  @override
  String get osm_craft_dental_technician => 'Dentallabor';

  @override
  String get osm_craft_photographer => 'Fotostudio';

  @override
  String get osm_craft_printer => 'Druckerei';

  @override
  String get osm_craft_tailor => 'Schneiderei';

  @override
  String get osm_craft_jeweller => 'Goldschmiede';

  @override
  String get osm_craft_yes => 'Handwerksbetrieb';

  @override
  String get osm_shop_hairdresser => 'Friseursalon';

  @override
  String get osm_shop_beauty => 'Kosmetikstudio';

  @override
  String get osm_shop_optician => 'Optiker';

  @override
  String get osm_shop_hearing_aids => 'Hörakustik';

  @override
  String get osm_shop_medical_supply => 'Sanitätshaus';

  @override
  String get osm_shop_car_repair => 'Kfz-Werkstatt';

  @override
  String get osm_shop_car => 'Autohaus';

  @override
  String get osm_shop_bicycle => 'Fahrradladen';

  @override
  String get osm_shop_supermarket => 'Supermarkt';

  @override
  String get osm_shop_convenience => 'Lebensmittelgeschäft';

  @override
  String get osm_shop_department_store => 'Kaufhaus';

  @override
  String get osm_shop_clothes => 'Modegeschäft';

  @override
  String get osm_shop_florist => 'Blumenladen';

  @override
  String get osm_shop_books => 'Buchhandlung';

  @override
  String get osm_office_it => 'IT-Firma';

  @override
  String get osm_office_company => 'Firmenbüro';

  @override
  String get osm_office_lawyer => 'Anwaltskanzlei';

  @override
  String get osm_office_notary => 'Notariat';

  @override
  String get osm_office_tax_advisor => 'Steuerberatung';

  @override
  String get osm_office_insurance => 'Versicherung';

  @override
  String get osm_office_financial => 'Finanzdienstleister';

  @override
  String get osm_office_architect => 'Architekturbüro';

  @override
  String get osm_office_engineer => 'Ingenieurbüro';

  @override
  String get osm_office_estate_agent => 'Immobilienmakler';

  @override
  String get osm_office_advertising_agency => 'Werbeagentur';

  @override
  String get osm_office_logistics => 'Logistik';

  @override
  String get osm_office_employment_agency => 'Personalvermittlung';

  @override
  String get osm_office_government => 'Behörde';

  @override
  String get osm_office_yes => 'Büro';

  @override
  String get osm_industrial_factory => 'Fabrik';

  @override
  String get osm_industrial_warehouse => 'Lager';

  @override
  String get osm_industrial_yes => 'Industriebetrieb';

  @override
  String get osm_amenity_restaurant => 'Restaurant';

  @override
  String get osm_amenity_cafe => 'Café';

  @override
  String get osm_amenity_fast_food => 'Imbiss';

  @override
  String get osm_amenity_doctors => 'Arztpraxis';

  @override
  String get osm_amenity_dentist => 'Zahnarztpraxis';

  @override
  String get osm_amenity_clinic => 'Klinik';

  @override
  String get osm_amenity_hospital => 'Krankenhaus';

  @override
  String get osm_amenity_pharmacy => 'Apotheke';

  @override
  String get osm_amenity_kindergarten => 'Kita';

  @override
  String get osm_amenity_nursing_home => 'Pflegeheim';

  @override
  String get osm_amenity_veterinary => 'Tierarztpraxis';

  @override
  String get osm_amenity_bank => 'Bank';

  @override
  String get osm_healthcare_doctor => 'Arztpraxis';

  @override
  String get osm_healthcare_dentist => 'Zahnarztpraxis';

  @override
  String get osm_healthcare_clinic => 'Klinik';

  @override
  String get osm_healthcare_hospital => 'Krankenhaus';

  @override
  String get osm_healthcare_pharmacy => 'Apotheke';

  @override
  String get osm_healthcare_physiotherapist => 'Physiotherapie';

  @override
  String get osm_healthcare_occupational_therapist => 'Ergotherapie';

  @override
  String get osm_healthcare_speech_therapist => 'Logopädie';

  @override
  String get osm_tourism_hotel => 'Hotel';

  @override
  String get osm_tourism_guest_house => 'Pension';

  @override
  String get updateNotConfigured => 'Updates sind noch nicht eingerichtet';

  @override
  String get updateNoReleases => 'Es gibt noch keine veröffentlichte Version';

  @override
  String get updateRateLimited =>
      'GitHub hat Anfragen vorübergehend begrenzt. Versuche es später erneut.';

  @override
  String get aboutRule_hiring =>
      'Wie viele Stellen die Firma hat: je mehr (bis 5), desto mehr Punkte.';

  @override
  String get aboutRule_pay =>
      'Ob die Vergütung angegeben ist. Zusatzpunkte für einen Betrag in € oder Tarif (Tarif, TVöD, IG Metall).';

  @override
  String get aboutRule_perspective =>
      'Ob im Stellentext Übernahme, unbefristet oder Übernahmegarantie steht.';

  @override
  String get aboutRule_transparency =>
      'Website vorhanden, mindestens ein Kontakt, Beschreibung über 600 Zeichen.';

  @override
  String get aboutRule_freshness =>
      'Neueste Stelle: bis 14 Tage volle Punkte, bis 45 Tage die Hälfte.';

  @override
  String get aboutRule_known => 'Die Firma ist in Wikidata zu finden.';

  @override
  String get aboutRatingNoVacancies =>
      'Bei Firmen ohne Stellen zählen nur Transparenz und Bekanntheit; das Ergebnis wird auf 100 hochgerechnet.';

  @override
  String get aboutRatingPreliminary =>
      'Die vorläufige Bewertung beruht auf den Listendaten. Die genauere folgt, sobald die Karte geöffnet wird.';

  @override
  String get aboutSourcesIntro =>
      'Die App geht nur auf deine Aktion ins Internet: bei der Suche, beim Öffnen einer Karte und bei der Update-Prüfung.';

  @override
  String get aboutSrcBa =>
      'Bundesagentur für Arbeit — die wichtigsten Stellen für Ausbildung und Praktikum.';

  @override
  String get aboutSrcArbeitnow => 'Arbeitnow — zusätzliche Stellen.';

  @override
  String get aboutSrcOsm =>
      'OpenStreetMap — Firmen ohne Stellen: Adressen und Kontakte.';

  @override
  String get aboutSrcPhoton =>
      'Photon — Ortsvorschläge und Koordinaten. Antwortet Photon nicht: Open-Meteo (Ortsnamen) und Nominatim/OpenStreetMap (Postleitzahlen und „Mein Standort“).';

  @override
  String get aboutSrcWikidata =>
      'Wikidata und Wikipedia — was die Firma macht.';

  @override
  String get aboutSrcWebsite =>
      'Firmenwebsites — Kontakte aus Impressum und Kontakt.';

  @override
  String get aboutSrcIhk =>
      'IHK Azubi-Stellenmarkt — Ausbildungs- und Praktikumsstellen der Industrie- und Handelskammern (von Webseiten gelesen).';

  @override
  String get aboutSrcAusbildungde =>
      'ausbildung.de — zusätzliche Ausbildungsstellen (von Webseiten gelesen).';

  @override
  String get aboutSrcCareers =>
      'Karriereseiten der Firmen — Stellen von der Firmenwebsite beim Öffnen einer Karte.';

  @override
  String get aboutNoAi =>
      'Keine KI und keine persönlichen API-Schlüssel: Die Bewertung folgt festen Regeln.';

  @override
  String get filterTitle => 'Filter';

  @override
  String get filterStartLabel => 'Ausbildungsbeginn';

  @override
  String get filterStartAny => 'Beliebig';

  @override
  String get filterSchoolLabel => 'Mein Schulabschluss';

  @override
  String get filterSchoolAny => 'Egal';

  @override
  String get filterHint => 'Stellen ohne diese Angabe bleiben sichtbar';

  @override
  String get savedSave => 'Suche speichern';

  @override
  String get savedSaved => 'Gespeichert';

  @override
  String get savedRemoveTooltip => 'Aus gespeicherten Suchen entfernen';

  @override
  String get savedListTitle => 'Gespeicherte Suchen';

  @override
  String savedLastRun(String date) {
    return 'Zuletzt gesucht: $date';
  }

  @override
  String get savedNeverRun => 'Noch nicht gesucht';

  @override
  String get savedRemove => 'Entfernen';

  @override
  String savedNewCount(int count) {
    return '$count neu';
  }

  @override
  String get savedNewBadge => 'neu';

  @override
  String get profAbout => 'Über den Beruf';

  @override
  String get profDuration => 'Ausbildungsdauer';

  @override
  String get profKind => 'Ausbildungsart';

  @override
  String get profWhat => 'Was macht man in diesem Beruf?';

  @override
  String get profRequirements => 'Zugangsvoraussetzungen';

  @override
  String get profSchool => 'Schulische Vorbildung in der Praxis';

  @override
  String get profPay => 'Ausbildungsvergütung (Deutschland)';

  @override
  String profPayState(String state) {
    return 'Ausbildungsvergütung ($state)';
  }

  @override
  String get profGermanTexts =>
      'Texte: BERUFENET der Bundesagentur für Arbeit.';

  @override
  String get profOpenBerufenet => 'BERUFENET';

  @override
  String profNoInfo(String name) {
    return 'BERUFENET hat keine Angaben zum Beruf „$name“.';
  }

  @override
  String get profFailed => 'Angaben zum Beruf konnten nicht geladen werden';

  @override
  String get profLoading => 'Angaben zum Beruf werden geladen';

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
      'Ersetze die Stellen in [Klammern] durch eigene Angaben. Der Entwurf wird für diese Firma gespeichert.';

  @override
  String get letterVacancy => 'Stelle';

  @override
  String get letterNoVacancy => 'Ohne Stellenanzeige';

  @override
  String get letterReplaceTitle => 'Text ersetzen?';

  @override
  String get letterReplaceBody => 'Deine Änderungen am Text gehen verloren.';

  @override
  String get letterReplace => 'Ersetzen';

  @override
  String get letterReset => 'Vorlage neu laden';

  @override
  String get letterNoSender =>
      'Trage deine Daten ein, dann werden Name und Adresse eingesetzt.';

  @override
  String get letterSenderTitle => 'Meine Daten für Anschreiben';

  @override
  String get letterSenderHint =>
      'Werden nur auf diesem Gerät gespeichert und in Anschreiben eingesetzt.';

  @override
  String get letterSenderName => 'Vor- und Nachname';

  @override
  String get letterSenderStreet => 'Straße und Hausnummer';

  @override
  String get letterSenderPlzCity => 'PLZ und Ort';

  @override
  String get letterSenderPhone => 'Telefon';

  @override
  String get letterSenderEmail => 'E-Mail';

  @override
  String get letterSenderEmpty => 'Noch nicht ausgefüllt';

  @override
  String get shareAction => 'Teilen';

  @override
  String get shareFooter => 'Gefunden mit Jobstellen';

  @override
  String get shareCopied => 'Teilen nicht möglich – Text wurde kopiert';

  @override
  String get savedSavedSnack => 'Suche gespeichert';

  @override
  String get savedRemovedSnack => 'Suche aus den gespeicherten entfernt';

  @override
  String get typeDualesStudium => 'Duales Studium';

  @override
  String get typeAll => 'Alle Arten';

  @override
  String get searchTypeHint => 'Mehrfachauswahl möglich.';

  @override
  String vacancyCountDual(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duale Studienplätze',
      one: '$count duales Studium',
    );
    return '$_temp0';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageUkrainian => 'Українська';

  @override
  String get hideAction => 'Ausblenden';

  @override
  String get hiddenTitle => 'Ausgeblendete Firmen';

  @override
  String hiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Firmen',
      one: '$count Firma',
      zero: 'Noch keine',
    );
    return '$_temp0';
  }

  @override
  String get hiddenEmpty =>
      'Keine ausgeblendeten Firmen. Ausblenden geht mit „Ausblenden“ auf der Firmenseite oder durch langes Drücken auf eine Karte in den Ergebnissen.';

  @override
  String get hiddenHint =>
      'Diese Firmen erscheinen nicht in den Suchergebnissen.';

  @override
  String hiddenSince(String date) {
    return 'Ausgeblendet am $date';
  }

  @override
  String get hiddenShowAgain => 'Wieder anzeigen';

  @override
  String hiddenDone(String name) {
    return '„$name“ ausgeblendet';
  }

  @override
  String hiddenRestored(String name) {
    return '„$name“ wird wieder angezeigt';
  }

  @override
  String hiddenInResults(int count) {
    return 'Ausgeblendete Firmen: $count';
  }

  @override
  String get commuteTitle => 'Anfahrt';

  @override
  String get commuteLoading => 'Verbindung wird gesucht…';

  @override
  String get commuteNoOrigin =>
      'Tragen Sie Ihre Adresse unter „Meine Daten für Anschreiben“ in den Einstellungen ein, dann wird die Anfahrt berechnet.';

  @override
  String get commuteFailed => 'Die Verbindung konnte nicht berechnet werden.';

  @override
  String get commuteNone =>
      'Keine Verbindung mit öffentlichen Verkehrsmitteln gefunden.';

  @override
  String commuteMinutes(int minutes) {
    return '$minutes Min.';
  }

  @override
  String commuteHours(int hours, String minutes) {
    return '$hours Std. $minutes Min.';
  }

  @override
  String commuteWalk(String duration) {
    return '$duration zu Fuß';
  }

  @override
  String get commuteDirect => 'ohne Umstieg';

  @override
  String commuteTransfers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Umstiege',
      one: '$count Umstieg',
    );
    return '$_temp0';
  }

  @override
  String commuteFromHome(String address) {
    return 'Ab Ihrer Adresse: $address';
  }

  @override
  String commuteFromCenter(String city) {
    return 'Ab dem Suchmittelpunkt ($city). Für eine genaue Anfahrt Ihre Adresse in den Einstellungen eintragen.';
  }

  @override
  String get commuteArrival =>
      'Ankunft bis 8:00 Uhr am nächsten Werktag · Transitous';

  @override
  String get commuteOpenRoute => 'Route in Karten';

  @override
  String get aboutSrcTransit =>
      'Transitous — Fahrzeit mit öffentlichen Verkehrsmitteln; übermittelt werden nur Start- und Zielkoordinaten.';

  @override
  String get sourceAzubi => 'azubi.de';

  @override
  String get sourceAzubiyo => 'AZUBIYO';

  @override
  String get sourceFailedAzubi =>
      'Stellen von azubi.de sind gerade nicht erreichbar.';

  @override
  String get sourceFailedAzubiyo =>
      'Stellen von AZUBIYO sind gerade nicht erreichbar.';

  @override
  String get openVacancyAzubi => 'Auf azubi.de';

  @override
  String get openVacancyAzubiyo => 'Auf AZUBIYO';

  @override
  String get aboutSrcAzubi =>
      'azubi.de — zusätzliche Stellen für Ausbildung, duales Studium und Praktikum (von den Seiten der Website gelesen).';

  @override
  String get aboutSrcAzubiyo =>
      'AZUBIYO — zusätzliche Stellen für Ausbildung und duales Studium (von den Seiten der Website gelesen).';

  @override
  String get syncTitle => 'Daten übertragen';

  @override
  String get syncSettingsHint =>
      'Zwischen Handy und PC per QR-Code, ohne Server';

  @override
  String get syncIntro =>
      'Favoriten mit Status und Notizen, gespeicherte Suchen, ausgeblendete Firmen, Anschreiben-Entwürfe und deine Absenderdaten gehen verschlüsselt direkt per WLAN von Gerät zu Gerät. Die Daten beider Geräte werden zusammengeführt, nichts wird gelöscht.';

  @override
  String get syncShowCode => 'QR-Code anzeigen';

  @override
  String get syncShowCodeHint => 'Mit dem anderen Gerät scannen';

  @override
  String get syncScan => 'QR-Code scannen';

  @override
  String get syncScanHint =>
      'Den Code, der auf dem anderen Gerät angezeigt wird';

  @override
  String get syncPaste => 'Code einfügen';

  @override
  String get syncPasteHint =>
      'Auf dem anderen Gerät kopiert (hier gibt es keinen QR-Scanner)';

  @override
  String get syncPasteHelp =>
      'Öffne den QR-Code auf dem anderen Gerät, tippe auf „Code kopieren“ und füge den Text hier ein.';

  @override
  String get syncPasteLabel => 'Code (jobstellen-sync:…)';

  @override
  String get syncPasteInvalid => 'Das ist kein Jobstellen-Übertragungscode.';

  @override
  String get syncConnect => 'Verbinden';

  @override
  String get syncSameWifi =>
      'Beide Geräte müssen im selben WLAN sein. Gastnetze lassen Geräte oft nicht miteinander sprechen.';

  @override
  String get syncHostHint =>
      'Öffne „Daten übertragen“ auf dem anderen Gerät und scanne diesen Code. Er gilt nur einmal.';

  @override
  String get syncWaiting => 'Warte auf das andere Gerät…';

  @override
  String get syncCopyCode => 'Code kopieren';

  @override
  String get syncCodeCopied => 'Code kopiert';

  @override
  String get syncFirewallHint =>
      'Windows lässt das Handy nur in einem privaten Netzwerk zum PC durch. Ist das Netzwerk als „Öffentlich“ eingestuft: Einstellungen → Netzwerk und Internet → deine Verbindung (Ethernet oder WLAN) → Netzwerkprofiltyp → „Privates Netzwerk“. Fragt Windows nach dem Netzwerkzugriff, erlaube ihn.';

  @override
  String get syncScanAim =>
      'Richte die Kamera auf den QR-Code des anderen Geräts.';

  @override
  String get syncCameraDenied =>
      'Kein Zugriff auf die Kamera. Erlaube ihn in den Handy-Einstellungen.';

  @override
  String get syncCameraFailed => 'Die Kamera ließ sich nicht starten.';

  @override
  String get syncWorking => 'Daten werden ausgetauscht…';

  @override
  String get syncDone => 'Fertig';

  @override
  String get syncReceived => 'Auf diesem Gerät hinzugefügt oder aktualisiert:';

  @override
  String get syncNothingNew =>
      'Für dieses Gerät gab es nichts Neues — die Daten waren schon gleich.';

  @override
  String get syncBothHint =>
      'Das andere Gerät hat deine Daten ebenfalls erhalten.';

  @override
  String syncStatFavorites(int count) {
    return 'Favoriten: $count';
  }

  @override
  String syncStatSearches(int count) {
    return 'Gespeicherte Suchen: $count';
  }

  @override
  String syncStatHidden(int count) {
    return 'Ausgeblendete Firmen: $count';
  }

  @override
  String syncStatLetters(int count) {
    return 'Anschreiben-Entwürfe: $count';
  }

  @override
  String get syncStatSender => 'Absenderdaten ergänzt';

  @override
  String get syncClose => 'Schließen';

  @override
  String get syncTryAgain => 'Noch einmal';

  @override
  String get syncNoNetwork =>
      'Keine Verbindung zum lokalen Netzwerk. Verbinde dich mit einem WLAN.';

  @override
  String get syncFailedUnreachable =>
      'Das andere Gerät war nicht erreichbar. Prüfe, ob beide im selben Netzwerk sind und der QR-Code dort noch offen ist. Zeigt ein Windows-PC den Code, muss sein Netzwerk „Privat“ sein (Einstellungen → Netzwerk und Internet). Oder umgekehrt: Code auf dem Handy anzeigen, „Code kopieren“ und auf dem PC einfügen.';

  @override
  String get syncFailedRejected =>
      'Der Code ist nicht mehr gültig. Öffne den QR-Code neu.';

  @override
  String get syncFailedIncompatible =>
      'Auf den Geräten laufen verschiedene Jobstellen-Versionen. Aktualisiere die App auf beiden.';

  @override
  String get syncFailedBroken =>
      'Die Verbindung ist abgebrochen. Versuche es noch einmal.';

  @override
  String get syncFailedTimeout =>
      'Zeit abgelaufen — das andere Gerät hat sich nicht verbunden.';
}
