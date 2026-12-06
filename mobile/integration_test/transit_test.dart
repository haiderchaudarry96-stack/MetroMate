import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:metromate/models/transit.dart';
import 'package:metromate/state/session.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android authenticates, loads matching details, persists a session and caches a journey',
    (tester) async {
      final session = TransitSession();
      await session.clear();
      const demoPassword = String.fromEnvironment('DEMO_PASSWORD');
      expect(
        demoPassword,
        isNotEmpty,
        reason: 'Supply the configured demo password.',
      );
      await session.authenticate('login', {
        'identifier': 'passenger2@metromate.example.test',
        'password': demoPassword,
      });
      expect(session.role, 'passenger');
      final owner = session.owner;
      const query = {
        'originId': 1,
        'destinationId': 2,
        'departAt': '2030-01-01T00:00:00Z',
      };
      final search = await session.api.request(
        'POST',
        '/journeys/search',
        body: query,
      );
      final plan = Journey(records(search['journeys']).first);
      final verified = Journey(
        await session.api.request('GET', '/journeys/${plan.id}'),
      );
      expect(verified.id, plan.id);
      expect(verified.fare, plan.fare);
      await session.cache.put(owner, verified.json);
      final saved = await session.api.request('PUT', '/saved/${plan.id}');
      final reopened = TransitSession();
      await reopened.restore();
      expect(reopened.owner, owner);
      expect((await reopened.cache.get(owner, plan.id))?['id'], plan.id);
      expect(await reopened.cache.get(owner + 1, plan.id), isNull);
      expect(
        records((await reopened.api.request('GET', '/saved'))['saved'])
            .any((entry) => entry['id'] == plan.id),
        isTrue,
      );
      final budget = await reopened.api.request(
        'POST',
        '/journeys/budget',
        body: {...query, 'budget': '200'},
      );
      expect(
        records(budget['affordable'])
            .every((plan) => plan['totalFarePaisa'] != null),
        isTrue,
      );
      final assist = await reopened.api.request(
        'POST',
        '/assistant',
        body: {
          'originId': 1,
          'question': 'What is the cheapest route to Clock Tower?',
          'departAt': query['departAt'],
        },
      );
      expect((assist['journey'] as Json)['destinationId'], 2);
      if (saved['created'] == true) {
        await reopened.api.request('DELETE', '/saved/${plan.id}');
      }
      await reopened.logout();
      expect(reopened.user, isNull);
    },
  );
}
