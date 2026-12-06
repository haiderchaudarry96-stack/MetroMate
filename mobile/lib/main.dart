import 'package:material_ui/material_ui.dart';

import 'screens/access.dart';
import 'screens/passenger.dart';
import 'screens/roles.dart';
import 'screens/support.dart';
import 'state/session.dart';
import 'theme/metro.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final session = TransitSession();
  runApp(MetroMate(session));
  session.restore();
}

class MetroMate extends StatelessWidget {
  const MetroMate(this.session, {super.key});
  final TransitSession session;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => MaterialApp(
      key: ValueKey(
        session.loading ? 'loading' : session.user?['id'] ?? 'visitor',
      ),
      title: 'MetroMate',
      debugShowCheckedModeBanner: false,
      theme: metroTheme(),
      home: screen(),
    ),
  );

  Widget screen() {
    if (session.loading) return const SplashView();
    if (session.startupError != null) {
      return MetroPage(
        title: 'MetroMate',
        children: [
          Text(session.startupError!),
          FilledButton(
            onPressed: session.restore,
            child: const Text('Try again'),
          ),
          OutlinedButton(
            onPressed: session.clear,
            child: const Text('Sign in again'),
          ),
        ],
      );
    }
    return switch (session.role) {
      'driver' => DriverView(session),
      'admin' => AdminView(session),
      'passenger' =>
        session.offline ? OfflineStart(session) : PassengerShell(session),
      _ => session.onboarded ? AccessForm(session) : OnboardingView(session),
    };
  }
}

class OfflineStart extends StatelessWidget {
  const OfflineStart(this.session, {super.key});
  final TransitSession session;
  @override
  Widget build(BuildContext context) => MetroPage(
    title: 'MetroMate',
    children: [
      const Text(
        'You’re offline',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
      ),
      const Text('You can open previously viewed journeys from this device.'),
      FilledButton(
        onPressed: () => openScreen(context, SavedView(session, offline: true)),
        child: const Text('Offline Routes'),
      ),
      OutlinedButton(
        onPressed: session.restore,
        child: const Text('Retry connection'),
      ),
    ],
  );
}
