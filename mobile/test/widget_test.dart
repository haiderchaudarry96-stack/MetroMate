import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:metromate/models/transit.dart';
import 'package:metromate/screens/access.dart';
import 'package:metromate/screens/journeys.dart';
import 'package:metromate/services/api.dart';
import 'package:metromate/services/current_location.dart';
import 'package:metromate/services/street_routing.dart';
import 'package:metromate/state/session.dart';
import 'package:metromate/theme/metro.dart';

void main() {
  test(
    'location ranks mapped stops by distance and skips missing coordinates',
    () {
      final campus = Stop.fromJson({
        'id': 1,
        'name': 'FAST Campus',
        'latitude': '31.613200',
        'longitude': '73.082400',
      });
      final stops = nearbyStops(31.6132, 73.0824, [
        const Stop(2, 'Clock Tower', latitude: 31.4181, longitude: 73.0791),
        const Stop(3, 'Unmapped'),
        campus,
        const Stop(6, 'University Town', latitude: 31.5991, longitude: 73.0890),
      ]);
      expect(stops.map((match) => match.stop.id), [1, 6, 2]);
      expect(stops.first.distanceLabel, '0 m away');
      expect(stops[1].meters, inInclusiveRange(1600, 1750));
    },
  );

  test('currency units and boundary checks', () {
    for (final invalid in ['', '0', '-3', 'text', '1.234', '1000000.01']) {
      expect(budgetError(invalid), isNotNull, reason: invalid);
    }
    for (final valid in ['0.01', '120', '120.00', '1000000']) {
      expect(budgetError(valid), isNull, reason: valid);
    }
    expect(money(18020), 'PKR 180.20');
    expect(money(null), 'Fare unknown');
    expect(localTime('2030-01-01T01:00:00Z'), '06:00');
  });

  test(
    'walking directions use the GPS point and delay the boarding search',
    () async {
      final requests = <Uri>[];
      final routing = StreetRouter(
        client: MockClient((request) async {
          requests.add(request.url);
          return http.Response(
            jsonEncode({
              'code': 'Ok',
              'routes': [
                {
                  'distance': 710,
                  'duration': 499,
                  'geometry': {
                    'coordinates': [
                      [73.1043, 31.4095],
                      [73.107, 31.4107],
                      [73.109, 31.4095],
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      const gps = LatLng(31.4095, 73.1043);
      const stop = Stop(4, 'D Ground', latitude: 31.4095, longitude: 73.109);
      final walking = await routing.walking(const NearbyStop(stop, 440, gps));
      expect(
        requests.single.path,
        '/routed-foot/route/v1/driving/73.104300,31.409500;73.109000,31.409500',
      );
      expect(walking.points, [gps, const LatLng(31.4107, 73.107), stop.point]);
      expect(walking.description, 'Walk 9 min · 710 m');
      expect(
        walking.atStop(DateTime.utc(2030, 1, 1, 12, 5)),
        DateTime.utc(2030, 1, 1, 12, 14),
      );
    },
  );

  test(
    'missing street geometry retains a clearly estimated walking leg',
    () async {
      final routing = StreetRouter(
        client: MockClient(
          (_) async => http.Response('{"code":"NoRoute"}', 400),
        ),
      );
      const gps = LatLng(31.4095, 73.1043);
      const stop = Stop(4, 'D Ground', latitude: 31.4095, longitude: 73.109);
      final walking = await routing.walking(const NearbyStop(stop, 440, gps));
      expect(walking.points, [gps, stop.point]);
      expect(
        walking.description,
        'Walk 10 min · 440 m · straight-line estimate',
      );
    },
  );

  test('overnight journeys show both dates and account for every minute', () {
    final journey = Journey({
      'departureAt': '2026-12-06T18:40:00Z',
      'arrivalAt': '2026-12-06T19:50:00Z',
      'durationMinutes': 70,
      'transfers': 1,
      'legs': [
        {
          'departureAt': '2026-12-06T18:40:00Z',
          'arrivalAt': '2026-12-06T19:07:00Z',
        },
        {
          'departureAt': '2026-12-06T19:15:00Z',
          'arrivalAt': '2026-12-06T19:50:00Z',
        },
      ],
    });
    expect(journey.times, '6 Dec, 23:40 → 7 Dec, 00:50');
    expect(journey.durationAndTransfers, '1 h 10 min total · 1 transfer');
    expect(journey.timeBreakdown, '1 h 2 min riding + 8 min between buses');
  });

  test(
    'login failure preserves auth state, protected 401 invalidates it',
    () async {
      var callbacks = 0;
      final api = TransitApi(
        client: MockClient(
          (_) async => http.Response(
            '{"error":{"message":"Please sign in","code":"UNAUTHORIZED"}}',
            401,
          ),
        ),
      )..token = 'sample-token';
      api.onUnauthorized = () async {
        callbacks++;
      };
      await expectLater(
        api.request('POST', '/auth/login', protected: false),
        throwsA(
          isA<ApiFailure>().having((error) => error.status, 'status', 401),
        ),
      );
      expect(callbacks, 0);
      await expectLater(api.request('GET', '/me'), throwsA(isA<ApiFailure>()));
      expect(callbacks, 1);
    },
  );

  test(
    'cloud requests share the health check and send a mutation once',
    () async {
      final requests = <String>[];
      final api = TransitApi(
        baseUrl: 'https://metromate.example.test/api',
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          if (request.url.path == '/api/health') {
            expect(request.headers['Authorization'], isNull);
            return requests.length == 1
                ? http.Response('<html>Starting</html>', 200)
                : http.Response('{"status":"ready"}', 200);
          }
          return http.Response('{}', 200);
        }),
      )..token = 'session-token';
      await Future.wait([
        api.request('POST', '/journeys/search', body: {'originId': 1}),
        api.request('GET', '/stops'),
      ]);
      expect(requests.take(2), ['GET /api/health', 'GET /api/health']);
      expect(
        requests.skip(2),
        unorderedEquals(['POST /api/journeys/search', 'GET /api/stops']),
      );
    },
  );

  test('API sends exact selected IDs and parses server response', () async {
    final api = TransitApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/journeys/budget');
        expect(request.headers['Authorization'], 'Bearer token');
        expect(jsonDecode(request.body), {
          'originId': 3,
          'destinationId': 5,
          'budget': '160.50',
        });
        return http.Response('{"budgetPaisa":16050,"affordable":[]}', 200);
      }),
    )..token = 'token';
    final result = await api.request(
      'POST',
      '/journeys/budget',
      body: {'originId': 3, 'destinationId': 5, 'budget': '160.50'},
    );
    expect(result['budgetPaisa'], 16050);
  });

  testWidgets('blank login stays on the form without a network request', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => throw StateError('Blank login must not call the API'),
    );
    final session = TransitSession(api: TransitApi(client: client));
    await tester.pumpWidget(
      MaterialApp(theme: metroTheme(), home: AccessForm(session)),
    );
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Enter your email or phone.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('budget validates stops and amount before sending', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/stops');
      return http.Response(
        '{"stops":[{"id":1,"name":"Campus"},{"id":2,"name":"Clock Tower"}]}',
        200,
      );
    });
    final session = TransitSession(api: TransitApi(client: client));
    await tester.pumpWidget(
      MaterialApp(theme: metroTheme(), home: SearchView(session, budget: true)),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Find routes'));
    await tester.tap(find.text('Find routes'));
    await tester.pump();
    expect(find.text('Choose Starting point.'), findsOneWidget);
    expect(find.text('Choose Destination.'), findsOneWidget);
    expect(
      find.text('Enter a PKR amount with up to two decimals.'),
      findsOneWidget,
    );
  });
}
