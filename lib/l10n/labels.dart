/// Localized labels for domain keys: insights, score components, OSM
/// categories, sources and enums.
library;

import 'package:flutter/widgets.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/l10n/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

typedef _Label = String Function(AppLocalizations l);

final Map<String, _Label> _insightLabels = {
  'uebernahme': (l) => l.insight_uebernahme,
  'tarif': (l) => l.insight_tarif,
  'bonus_pay': (l) => l.insight_bonus_pay,
  'vacation': (l) => l.insight_vacation,
  'ticket': (l) => l.insight_ticket,
  'training': (l) => l.insight_training,
  'canteen': (l) => l.insight_canteen,
  'homeoffice': (l) => l.insight_homeoffice,
  'device': (l) => l.insight_device,
  'pension': (l) => l.insight_pension,
  'fitness': (l) => l.insight_fitness,
  'mentor': (l) => l.insight_mentor,
  'pay_given': (l) => l.insight_pay_given,
  'shifts': (l) => l.insight_shifts,
  'no_pay': (l) => l.insight_no_pay,
  'temp_agency': (l) => l.insight_temp_agency,
  'private_agency': (l) => l.insight_private_agency,
  'far': (l) => l.insight_far,
  'no_contact': (l) => l.insight_no_contact,
  'stale': (l) => l.insight_stale,
};

/// Label of an [Insight.key]; the key itself when unknown.
String insightLabel(AppLocalizations l, String key) =>
    _insightLabels[key]?.call(l) ?? key;

String scoreComponentLabel(AppLocalizations l, ScoreComponent c) => switch (c) {
  ScoreComponent.hiring => l.score_hiring,
  ScoreComponent.pay => l.score_pay,
  ScoreComponent.perspective => l.score_perspective,
  ScoreComponent.transparency => l.score_transparency,
  ScoreComponent.freshness => l.score_freshness,
  ScoreComponent.known => l.score_known,
};

final Map<String, _Label> _osmLabels = {
  'craft:bakery': (l) => l.osm_craft_bakery,
  'shop:bakery': (l) => l.osm_shop_bakery,
  'craft:confectionery': (l) => l.osm_craft_confectionery,
  'shop:confectionery': (l) => l.osm_shop_confectionery,
  'shop:pastry': (l) => l.osm_shop_pastry,
  'craft:butcher': (l) => l.osm_craft_butcher,
  'shop:butcher': (l) => l.osm_shop_butcher,
  'craft:brewery': (l) => l.osm_craft_brewery,
  'craft:carpenter': (l) => l.osm_craft_carpenter,
  'craft:electrician': (l) => l.osm_craft_electrician,
  'craft:plumber': (l) => l.osm_craft_plumber,
  'craft:hvac': (l) => l.osm_craft_hvac,
  'craft:painter': (l) => l.osm_craft_painter,
  'craft:roofer': (l) => l.osm_craft_roofer,
  'craft:tiler': (l) => l.osm_craft_tiler,
  'craft:metal_construction': (l) => l.osm_craft_metal_construction,
  'craft:builder': (l) => l.osm_craft_builder,
  'craft:gardener': (l) => l.osm_craft_gardener,
  'craft:glaziery': (l) => l.osm_craft_glaziery,
  'craft:stonemason': (l) => l.osm_craft_stonemason,
  'craft:dental_technician': (l) => l.osm_craft_dental_technician,
  'craft:photographer': (l) => l.osm_craft_photographer,
  'craft:printer': (l) => l.osm_craft_printer,
  'craft:tailor': (l) => l.osm_craft_tailor,
  'craft:jeweller': (l) => l.osm_craft_jeweller,
  'craft:yes': (l) => l.osm_craft_yes,
  'shop:hairdresser': (l) => l.osm_shop_hairdresser,
  'shop:beauty': (l) => l.osm_shop_beauty,
  'shop:optician': (l) => l.osm_shop_optician,
  'shop:hearing_aids': (l) => l.osm_shop_hearing_aids,
  'shop:medical_supply': (l) => l.osm_shop_medical_supply,
  'shop:car_repair': (l) => l.osm_shop_car_repair,
  'shop:car': (l) => l.osm_shop_car,
  'shop:bicycle': (l) => l.osm_shop_bicycle,
  'shop:supermarket': (l) => l.osm_shop_supermarket,
  'shop:convenience': (l) => l.osm_shop_convenience,
  'shop:department_store': (l) => l.osm_shop_department_store,
  'shop:clothes': (l) => l.osm_shop_clothes,
  'shop:florist': (l) => l.osm_shop_florist,
  'shop:books': (l) => l.osm_shop_books,
  'office:it': (l) => l.osm_office_it,
  'office:company': (l) => l.osm_office_company,
  'office:lawyer': (l) => l.osm_office_lawyer,
  'office:notary': (l) => l.osm_office_notary,
  'office:tax_advisor': (l) => l.osm_office_tax_advisor,
  'office:insurance': (l) => l.osm_office_insurance,
  'office:financial': (l) => l.osm_office_financial,
  'office:architect': (l) => l.osm_office_architect,
  'office:engineer': (l) => l.osm_office_engineer,
  'office:estate_agent': (l) => l.osm_office_estate_agent,
  'office:advertising_agency': (l) => l.osm_office_advertising_agency,
  'office:logistics': (l) => l.osm_office_logistics,
  'office:employment_agency': (l) => l.osm_office_employment_agency,
  'office:government': (l) => l.osm_office_government,
  'office:yes': (l) => l.osm_office_yes,
  'industrial:factory': (l) => l.osm_industrial_factory,
  'industrial:warehouse': (l) => l.osm_industrial_warehouse,
  'industrial:yes': (l) => l.osm_industrial_yes,
  'amenity:restaurant': (l) => l.osm_amenity_restaurant,
  'amenity:cafe': (l) => l.osm_amenity_cafe,
  'amenity:fast_food': (l) => l.osm_amenity_fast_food,
  'amenity:doctors': (l) => l.osm_amenity_doctors,
  'amenity:dentist': (l) => l.osm_amenity_dentist,
  'amenity:clinic': (l) => l.osm_amenity_clinic,
  'amenity:hospital': (l) => l.osm_amenity_hospital,
  'amenity:pharmacy': (l) => l.osm_amenity_pharmacy,
  'amenity:kindergarten': (l) => l.osm_amenity_kindergarten,
  'amenity:nursing_home': (l) => l.osm_amenity_nursing_home,
  'amenity:veterinary': (l) => l.osm_amenity_veterinary,
  'amenity:bank': (l) => l.osm_amenity_bank,
  'healthcare:doctor': (l) => l.osm_healthcare_doctor,
  'healthcare:dentist': (l) => l.osm_healthcare_dentist,
  'healthcare:clinic': (l) => l.osm_healthcare_clinic,
  'healthcare:hospital': (l) => l.osm_healthcare_hospital,
  'healthcare:pharmacy': (l) => l.osm_healthcare_pharmacy,
  'healthcare:physiotherapist': (l) => l.osm_healthcare_physiotherapist,
  'healthcare:occupational_therapist': (l) =>
      l.osm_healthcare_occupational_therapist,
  'healthcare:speech_therapist': (l) => l.osm_healthcare_speech_therapist,
  'tourism:hotel': (l) => l.osm_tourism_hotel,
  'tourism:guest_house': (l) => l.osm_tourism_guest_house,
};

/// OSM `categoryKey`s (`key:value`) that have a translated label.
Iterable<String> get knownOsmCategoryKeys => _osmLabels.keys;

/// Human-readable label of an OSM `categoryKey` such as `craft:bakery`.
/// Unknown keys give the raw tag value (`craft:clockmaker` → `clockmaker`).
String osmCategoryLabel(AppLocalizations l, String categoryKey) {
  final known = _osmLabels[categoryKey];
  if (known != null) return known(l);
  final i = categoryKey.indexOf(':');
  return i < 0 ? categoryKey : categoryKey.substring(i + 1);
}

String sourceLabel(AppLocalizations l, SourceKind s) => switch (s) {
  SourceKind.ba => l.sourceBa,
  SourceKind.arbeitnow => l.sourceArbeitnow,
  SourceKind.osm => l.sourceOsm,
  SourceKind.ihk => l.sourceIhk,
  SourceKind.ausbildungde => l.sourceAusbildungde,
  SourceKind.careers => l.sourceCareers,
  SourceKind.azubi => l.sourceAzubi,
  SourceKind.azubiyo => l.sourceAzubiyo,
};

/// Banner text when a source failed during a search.
String sourceFailedLabel(AppLocalizations l, SourceKind s) => switch (s) {
  SourceKind.ba => l.sourceFailedBa,
  SourceKind.arbeitnow => l.sourceFailedArbeitnow,
  SourceKind.osm => l.sourceFailedOsm,
  SourceKind.ihk => l.sourceFailedIhk,
  SourceKind.ausbildungde => l.sourceFailedAusbildungde,
  SourceKind.careers => l.sourceFailedCareers,
  SourceKind.azubi => l.sourceFailedAzubi,
  SourceKind.azubiyo => l.sourceFailedAzubiyo,
};

/// "Ausbildung + Duales Studium"; "All types" when every type is chosen.
String typeFilterLabel(AppLocalizations l, Set<VacancyType> types) =>
    kAllVacancyTypes.every(types.contains)
    ? l.typeAll
    : [
        for (final t in VacancyType.values)
          if (types.contains(t)) vacancyTypeLabel(l, t),
      ].join(' + ');

String vacancyTypeLabel(AppLocalizations l, VacancyType t) => switch (t) {
  VacancyType.ausbildung => l.typeAusbildung,
  VacancyType.praktikum => l.typePraktikum,
  VacancyType.dualesStudium => l.typeDualesStudium,
};

String sortModeLabel(AppLocalizations l, SortMode m) => switch (m) {
  SortMode.rating => l.sortRating,
  SortMode.distance => l.sortDistance,
  SortMode.date => l.sortDate,
};

String contactSourceLabel(AppLocalizations l, ContactSource s) => switch (s) {
  ContactSource.vacancyText => l.contactSourceVacancy,
  ContactSource.osm => l.contactSourceOsm,
  ContactSource.website => l.contactSourceWebsite,
  ContactSource.wikidata => l.contactSourceWikidata,
};
