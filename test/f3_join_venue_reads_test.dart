// Join step of fix round 3 (10 Dec 2026): the venue an in-person session carries reaches the app. G2b built Up Next's
// venue line (the website's VenueLine) and the model's `place`; the API rows that feed Up Next and the Calendar (the
// pairing sessions and the paid calls) name the venue as `location`, `locationLat` and `locationLng` (the API's
// `venueFor`), and the repository now keeps them. Only ICR's test personas and invented facility content.
import 'package:flutter_test/flutter_test.dart';

import 'helpers/mentoring_cast.dart';

void main() {
  useDesignClock();

  group('the repository keeps the venue an API row names', () {
    test('a pairing session in person, with its pin, from the period read and the upcoming read', () async {
      final row = {
        ...rangeSessionJson('s-walk', at: designDay(9, 10), mode: 'IN_PERSON', link: null),
        'location': 'Harbourline Data Parks, Gate 2',
        'locationLat': 13.0827,
        'locationLng': 80.2707,
      };
      final api = FakeApi({
        'GET /mentorship/sessions': (_) => [row],
        'GET /mentorship/sessions/upcoming': (_) => [row],
      });
      for (final s in [
        (await repoOf(api).sessionsBetween(DateTime(2026, 12), DateTime(2027))).single,
        (await repoOf(api).upcomingSessions()).single,
      ]) {
        expect(s.place?.location, 'Harbourline Data Parks, Gate 2');
        expect(s.place?.directions.toString(), 'https://www.google.com/maps/search/?api=1&query=13.0827,80.2707');
      }
    });

    test('a paid call in person without a pin keeps its venue; a video call names none', () async {
      final api = FakeApi({
        'GET /mentor-services/bookings/range': (_) => [
          {
            ...rangeBookingJson('b-walk', purchaseId: 'p-walk', at: designDay(10, 17), mode: 'IN_PERSON', link: null),
            'location': 'Plant room, Tower B',
            'locationLat': null,
            'locationLng': null,
          },
          rangeBookingJson('b-video', purchaseId: 'p-video', at: designDay(11, 17)),
        ],
      });
      final rows = await repoOf(api).bookingsBetween(DateTime(2026, 12), DateTime(2027));
      expect(rows.first.place?.location, 'Plant room, Tower B');
      expect(rows.first.place?.pinned, isFalse);
      expect(rows.last.place, isNull);
    });
  });
}
