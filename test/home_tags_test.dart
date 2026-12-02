import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/forum/mentions/mention_person.dart';
import 'package:icr_mobile/features/forum/mentions/tag_person.dart';
import 'package:icr_mobile/features/forum/mentions/tag_suggestions.dart';

import 'helpers/fonts.dart';

/// A person's tag ("#@prashant", how members tagged people before the "@" list; owner, 3 Nov 2026): what counts as
/// one and how it is found. Home's cards are LinkedIn's timeline now (HOME_TIMELINE.md), whose #hashtags are links of
/// their own (`test/timeline_*`); on the Forums tab a person's tag opens the profile and only a plain tag filters.
void main() {
  setUpAll(loadAppFonts);

  MentionPerson person(String id, String first, String last) => MentionPerson(id: id, firstName: first, lastName: last);

  group('a person tag', () {
    test('is a tag that starts with "@", with or without its "#"', () {
      expect(personTagName('#@prashant'), 'prashant');
      expect(personTagName('@prashant'), 'prashant');
      expect(personTagName('#@prashant_kumar'), 'prashant kumar');
      expect(personTagName('@divya.r'), 'divya r');
      expect(personTagName('#HVAC'), isNull);
      expect(personTagName('HVAC'), isNull);
      expect(personTagName('#@'), isNull);
      expect(personTagName('#@a'), isNull, reason: 'one letter would be anyone');
    });

    test('means the one person with that name, else the only person found', () {
      final prashant = person('p1', 'Prashant', 'Kumar');
      final pravin = person('p2', 'Pravin', 'Shetty');
      expect(personNamed('prashant', [prashant, pravin])?.id, 'p1', reason: 'the first name');
      expect(personNamed('kumar', [prashant])?.id, 'p1', reason: 'the last name');
      expect(personNamed('prashant kumar', [prashant])?.id, 'p1', reason: 'the whole name');
      expect(personNamed('prash', [prashant])?.id, 'p1', reason: 'the only person found');
      expect(personNamed('prashant', const []), isNull, reason: 'nobody');
      expect(
        personNamed('prashant', [prashant, person('p3', 'Prashant', 'Rao')]),
        isNull,
        reason: 'two people of that name: neither is guessed',
      );
      expect(personNamed('pra', [prashant, pravin]), isNull, reason: 'several found, none by that name');
    });

    test("the handle is the tag's text after the \"@\", as the forum stores it", () {
      expect(personTagHandle('#@vinay-kumar'), 'vinay-kumar');
      expect(personTagHandle('@Vinay-Kumar'), 'vinay-kumar');
      expect(personTagHandle('#hvac'), isNull);
      expect(personTagHandle('#@'), isNull);
      expect(personTagName('#@vinay-kumar'), 'vinay kumar');
    });

    test('a handle names the person first; then the name; then a company of that name', () async {
      final asked = <String>[];
      final opened = <String>[];
      final companies = <String>[];
      Future<bool> open(
        String tag, {
        String? handleId,
        List<MentionPerson> people = const [],
        List<TagCompany> cos = const [],
      }) => openTaggedPerson(
        tag,
        search: (q) async {
          asked.add('people:$q');
          return people;
        },
        onOpenMember: opened.add,
        byHandle: (h) async {
          asked.add('handle:$h');
          return handleId;
        },
        searchCompanies: (q) async {
          asked.add('companies:$q');
          return cos;
        },
        onOpenCompany: companies.add,
      );

      expect(await open('#@vinay-kumar', handleId: 'u-vinay'), isTrue);
      expect(asked, ['handle:vinay-kumar'], reason: 'an exact handle needs no search');
      expect(opened, ['u-vinay']);

      asked.clear();
      expect(
        await open(
          '#@acme-fm',
          cos: const [TagCompany(id: 'co-acme', name: 'Acme FM')],
        ),
        isTrue,
      );
      expect(asked, ['handle:acme-fm', 'people:acme fm', 'companies:acme fm']);
      expect(companies, ['co-acme']);

      asked.clear();
      expect(
        await open(
          '#@acme',
          cos: const [
            TagCompany(id: 'co-a', name: 'Acme FM'),
            TagCompany(id: 'co-b', name: 'Acme Ltd'),
          ],
        ),
        isFalse,
        reason: 'no company is named exactly that',
      );
    });

    test('a failed look-up opens nothing', () async {
      final opened = <String>[];
      final done = await openTaggedPerson(
        '#@prashant',
        search: (_) async => throw StateError('offline'),
        onOpenMember: opened.add,
      );
      expect(done, isFalse);
      expect(opened, isEmpty);
    });
  });
}
