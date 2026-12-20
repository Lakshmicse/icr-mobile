import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/connection_words.dart';

/// The network's answers read leniently, and the words the website's network pieces use (P08).
void main() {
  group('reading the API', () {
    test('a relation with a degree, shared connections and an invitation', () {
      final r = MemberRelation.fromJson({
        'state': 'INVITED_ME',
        'degree': 2,
        'mutualCount': 3,
        'mutuals': [
          {'id': 'u1', 'firstName': 'Asha', 'lastName': 'Verma'},
          {
            'id': 'u2',
            'firstName': 'Ravi',
            'lastName': 'Rao',
            'company': {'name': 'JLL'},
          },
          {'firstName': 'No id'},
        ],
        'invitationId': 'inv-1',
        'connections': 128,
      });
      expect(r.state, LinkState.invitedMe);
      expect(r.degree, 2);
      expect(r.degreeShort, '2nd');
      expect(r.degreeMeaning, '2nd-degree connection: you share a connection');
      expect(r.mutualCount, 3);
      expect(r.mutuals.map((p) => p.fullName), ['Asha Verma', 'Ravi Rao'], reason: 'a row with no id is left out');
      expect(r.mutuals[1].company, 'JLL');
      expect(r.invitationId, 'inv-1');
      expect(r.connections, 128);
    });

    test('a relation beyond the third degree, or signed out, has no degree and says nothing', () {
      final r = MemberRelation.fromJson({'state': 'NONE', 'degree': null, 'connections': '7'});
      expect(r.state, LinkState.none);
      expect(r.degree, isNull);
      expect(r.degreeShort, isNull);
      expect(r.degreeMeaning, isNull);
      expect(r.connections, 7);
      expect(MemberRelation.fromJson({'state': 'NONE', 'degree': 4}).degreeShort, isNull);
    });

    test('every state the API names, and an unknown one as no tie', () {
      expect(linkStateFromApi('SELF'), LinkState.self);
      expect(linkStateFromApi('CONNECTED'), LinkState.connected);
      expect(linkStateFromApi('INVITED_BY_ME'), LinkState.invitedByMe);
      expect(linkStateFromApi('INVITED_ME'), LinkState.invitedMe);
      expect(linkStateFromApi('NONE'), LinkState.none);
      expect(linkStateFromApi('SOMETHING_NEW'), LinkState.none);
    });

    test('an invitation with no note, and a person named only by their company', () {
      final i = ConnectionInvitation.fromJson({
        'id': 'inv-2',
        'direction': 'sent',
        'person': {'id': 'u3', 'firstName': '', 'lastName': '', 'company': 'Sodexo'},
        'sentAt': '2026-12-08T10:00:00.000Z',
      })!;
      expect(i.direction, InvitationDirection.sent);
      expect(i.note, isNull);
      expect(i.person.fullName, 'ICR member');
      expect(i.person.line, 'Sodexo');
      expect(i.sentAt, DateTime.utc(2026, 12, 8, 10));
      expect(ConnectionInvitation.fromJson({'id': 'inv-3'}), isNull, reason: 'no person, no row');
    });

    test('a page of a list with its meta, and one without', () {
      final page = PeoplePage.fromJson({
        'data': [
          {'id': 'a', 'firstName': 'A', 'lastName': 'One'},
          {'id': 'b', 'firstName': 'B', 'lastName': 'Two'},
        ],
        'meta': {'total': 45, 'page': 2, 'totalPages': 3, 'hasNext': true},
      }, ConnectionPerson.fromJson);
      expect(page.rows.map((p) => p.id), ['a', 'b']);
      expect(page.total, 45);
      expect(page.page, 2);
      expect(page.hasNext, isTrue);

      final bare = PeoplePage.fromJson({
        'data': [
          {'id': 'a'},
        ],
      }, ConnectionPerson.fromJson);
      expect(bare.total, 1);
      expect(bare.page, 1);
      expect(bare.hasNext, isFalse);
      expect(PeoplePage.fromJson(null, ConnectionPerson.fromJson).rows, isEmpty);
    });

    test('an invitation sent, and one that connected the two at once', () {
      expect(InviteResult.fromJson({'outcome': 'SENT'}).outcome, InviteOutcome.sent);
      final both = InviteResult.fromJson({
        'outcome': 'CONNECTED',
        'relation': {'state': 'CONNECTED', 'degree': 1, 'connections': 12},
      });
      expect(both.outcome, InviteOutcome.connected);
      expect(both.relation?.state, LinkState.connected);
      expect(both.relation?.connections, 12);
    });

    test('a row of a follow list: the designation, else the company', () {
      final p = FollowListPerson.fromJson({
        'id': 'f1',
        'firstName': 'Sana',
        'lastName': 'Kapoor',
        'profileSlug': 'sana-kapoor',
        'company': {'name': 'CBRE'},
        'viewerFollows': true,
      })!;
      expect(p.fullName, 'Sana Kapoor');
      expect(p.line, 'CBRE');
      expect(p.openKey, 'sana-kapoor');
      expect(p.viewerFollows, isTrue);
      expect(p.withFollows(false).viewerFollows, isFalse);
      final q = FollowListPerson.fromJson({'id': 'f2', 'designation': 'Facility Executive', 'company': 'CBRE'})!;
      expect(q.line, 'Facility Executive');
      expect(q.openKey, 'f2');
    });
  });

  group('the words', () {
    test('the mutual line names two and counts the rest, as the website does', () {
      expect(mutualLine(const [], 0), isNull);
      expect(mutualLine(const ['Asha'], 1), 'Asha is a mutual connection');
      expect(mutualLine(const ['Asha', 'Ravi'], 2), 'Asha and Ravi are mutual connections');
      expect(mutualLine(const ['Asha', 'Ravi', 'Kavya'], 3), 'Asha, Ravi and 1 other mutual connection');
      expect(mutualLine(const ['Asha', 'Ravi', 'Kavya'], 7), 'Asha, Ravi and 5 other mutual connections');
      expect(mutualLine(const ['Asha'], 4), '4 mutual connections', reason: 'one name with more shared: the count');
      expect(mutualLine(const [], 4), '4 mutual connections');
      expect(mutualLine(const [], 1), '1 mutual connection');
    });

    test('counts read grouped, with one and many', () {
      expect(connectionsCount(1), '1 connection');
      expect(connectionsCount(128), '128 connections');
      expect(connectionsCount(1500), '1,500 connections');
      expect(followersCount(1), '1 follower');
      expect(followersCount(41), '41 followers');
      expect(followingCount(12), '12 following');
      expect(mutualListTitle(3), '3 Mutual Connections');
      expect(connectionsListTitle(1), '1 Connection');
      expect(peopleChip(3), 'People 3');
      expect(followersTab(41), 'Followers (41)');
      expect(followingTab(1200), 'Following (1,200)');
    });

    test('the sentences of the steps', () {
      expect(
        withdrawnToast('Vikram Shah', 21),
        'Invitation to Vikram Shah withdrawn. You can invite them again in 21 days.',
      );
      expect(
        withdrawBody('Asha', 21),
        'If you withdraw your invitation to Asha, you cannot invite them again for 21 days.',
      );
      expect(inviteTitle('Asha'), 'Invite Asha to connect');
      expect(noteCountLine(12, 300), '12 of 300 characters');
      expect(invitationSentToast('Asha'), 'Invitation sent to Asha.');
      expect(nowConnectedToast('Asha'), 'You and Asha are now connected.');
      expect(removeTitle('Asha'), 'Remove Asha from your connections?');
      expect(withdrawTitle, 'Withdraw invitation?');
      expect(sendWithoutNote, 'Send without a note');
      expect(removeConnectionWord, 'Remove connection');
      expect(nowConnectedRow('Asha Verma'), 'You and Asha Verma are now connected');
      expect(sentAgo('3d ago'), 'Sent 3d ago');
      expect(receivedAgo('5d ago'), '5d ago');
      expect(
        (noNewInvitations, noSentInvitations, tryAgainWord),
        ('No new invitations', 'No sent invitations', 'Try again'),
      );
      expect(removedToast('Asha'), 'Asha is no longer a connection.');
      expect(viewPhotoOf('Asha Verma'), 'View Asha Verma’s photo');
    });
  });
}
