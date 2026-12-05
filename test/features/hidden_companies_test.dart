import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/merge.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';

HiddenCompany h(String id, String name) =>
    HiddenCompany(id: id, name: name, hiddenAt: DateTime(2026, 12, 1));

void main() {
  test('name key drops legal forms and punctuation, folds umlauts', () {
    expect(hiddenNameKey('Otto GmbH & Co. KG'), 'otto');
    expect(hiddenNameKey('Bäckerei Müller e.K.'), 'baeckerei mueller');
    expect(hiddenNameKey('Mueller GmbH'), hiddenNameKey('Müller GmbH'));
    expect(hiddenNameKey('Gemüse Co'), 'gemuese');
    expect(hiddenNameKey(unknownEmployerName), '');
  });

  test('hidden by id, or by name from another source', () {
    final hidden = [h('ba:123', 'Otto GmbH')];
    expect(
      isHiddenCompany(const Company(id: 'ba:123', name: 'X'), hidden),
      isTrue,
    );
    expect(
      isHiddenCompany(
        const Company(id: 'osm:node/9', name: 'Otto GmbH & Co. KG'),
        hidden,
      ),
      isTrue,
    );
    expect(
      isHiddenCompany(
        const Company(id: 'osm:node/8', name: 'Ottobock'),
        hidden,
      ),
      isFalse,
    );
  });

  test('another company of the same source and name stays visible', () {
    final hidden = [h('ba:1', 'Schmidt GmbH')];
    expect(
      isHiddenCompany(const Company(id: 'ba:2', name: 'Schmidt KG'), hidden),
      isFalse,
    );
  });

  test('nameless employers never match by name', () {
    final hidden = [h('ba:ref:111', unknownEmployerName)];
    expect(
      isHiddenCompany(
        const Company(id: 'ba:ref:222', name: unknownEmployerName),
        hidden,
      ),
      isFalse,
    );
    expect(
      isHiddenCompany(
        const Company(id: 'an:ref:333', name: unknownEmployerName),
        hidden,
      ),
      isFalse,
    );
    expect(
      isHiddenCompany(
        const Company(id: 'ba:ref:111', name: unknownEmployerName),
        hidden,
      ),
      isTrue,
    );
  });

  test('withoutHidden removes hidden companies from both blocks', () {
    const o = SearchOutcome(
      withVacancies: [
        Company(id: 'a', name: 'Alpha'),
        Company(id: 'b', name: 'Beta'),
      ],
      initiative: [Company(id: 'c', name: 'Gamma')],
      status: {},
      canLoadMore: false,
      totalBa: 0,
      initiativeUnmatched: false,
    );
    expect(identical(withoutHidden(o, const []), o), isTrue);
    final out = withoutHidden(o, [h('b', 'Beta'), h('x', 'Gamma')]);
    expect(out.withVacancies.map((c) => c.id), ['a']);
    expect(out.initiative, isEmpty);
  });
}
