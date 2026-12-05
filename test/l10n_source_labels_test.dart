import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/app_localizations_de.dart';
import 'package:jobstellen/l10n/app_localizations_ru.dart';
import 'package:jobstellen/l10n/labels.dart';

void main() {
  test('sourceLabel covers every SourceKind in ru and de', () {
    final ru = AppLocalizationsRu();
    final de = AppLocalizationsDe();
    const expectedRu = {
      SourceKind.ba: 'Bundesagentur für Arbeit',
      SourceKind.arbeitnow: 'Arbeitnow',
      SourceKind.osm: 'OpenStreetMap',
      SourceKind.ihk: 'IHK Azubi-Stellenmarkt',
      SourceKind.ausbildungde: 'ausbildung.de',
      SourceKind.careers: 'Сайт компании',
      SourceKind.azubi: 'azubi.de',
      SourceKind.azubiyo: 'AZUBIYO',
    };
    for (final s in SourceKind.values) {
      expect(sourceLabel(ru, s), expectedRu[s], reason: 'ru $s');
      expect(
        sourceLabel(de, s),
        s == SourceKind.careers ? 'Firmenwebsite' : expectedRu[s],
        reason: 'de $s',
      );
      for (final AppLocalizations l in [ru, de]) {
        expect(sourceFailedLabel(l, s), isNotEmpty);
      }
    }
  });
}
