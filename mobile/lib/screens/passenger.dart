import 'package:material_ui/material_ui.dart';

import '../models/transit.dart';
import '../state/session.dart';
import '../theme/metro.dart';
import '../widgets/common.dart';
import 'journeys.dart';
import 'support.dart';

class PassengerShell extends StatefulWidget {
  const PassengerShell(this.session, {super.key});
  final TransitSession session;
  @override
  State<PassengerShell> createState() => _PassengerShellState();
}

class _PassengerShellState extends State<PassengerShell> {
  int tab = 0;
  int unread = 0;
  bool showBadge = true;
  late Future<Json> saved = loadSaved();
  Future<Json> loadSaved() => widget.session.api.request('GET', '/saved');

  @override
  void initState() {
    super.initState();
    refreshBadge();
  }

  Future<void> refreshBadge() async {
    try {
      final prefs = await widget.session.api.request('GET', '/preferences');
      final inbox = await widget.session.api.request('GET', '/notifications');
      if (mounted) {
        setState(() {
          showBadge = prefs['notifications'] as bool;
          unread = inbox['unread'] as int;
        });
      }
    } catch (_) {
      if (mounted) setState(() => unread = 0);
    }
  }

  void changeTab(int index) {
    if (tab == index) return;
    setState(() {
      tab = index;
      if (tab == 0) saved = loadSaved();
    });
    refreshBadge();
  }

  Future<void> launch(Widget screen) async {
    await openScreen(context, screen);
    if (!mounted) return;
    if (tab == 0) setState(() => saved = loadSaved());
    refreshBadge();
  }

  Widget home(BuildContext context) => pageList([
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'GOOD MORNING',
          style: TextStyle(color: muted, fontFamily: 'Inter'),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(backgroundColor: lime),
          onPressed: () =>
              launch(ExploreView(widget.session, changeTab: changeTab)),
          child: const Text('Explore ›'),
        ),
      ],
    ),
    Row(
      children: [
        Expanded(
          child: Text(
            widget.session.displayName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          onPressed: () => changeTab(2),
          tooltip: 'Notifications',
          icon: notificationIcon(),
        ),
      ],
    ),
    Panel(
      onTap: () => launch(SearchView(widget.session)),
      child: Row(
        children: [
          svgIcon('search'),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Where do you want to go?',
              style: TextStyle(color: muted),
            ),
          ),
          IconButton(
            onPressed: () => launch(AssistantView(widget.session)),
            tooltip: 'Open Travel Assistant',
            icon: svgIcon('mic'),
          ),
        ],
      ),
    ),
    Text(
      'Quick destinations',
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(color: const Color(0xff7e2a0a)),
    ),
    Wrap(
      spacing: 8,
      children: [
        for (final destination in ['FAST Campus', 'Clock Tower', 'GTS Chowk'])
          OutlinedButton(
            onPressed: () async {
              try {
                final values = await widget.session.api.stops();
                if (!mounted) return;
                final stop = values
                    .where((item) => item.name == destination)
                    .firstOrNull;
                if (stop == null) {
                  notice(
                    this.context,
                    'Choose a destination from the current stop list.',
                  );
                }
                await launch(SearchView(widget.session, destination: stop));
              } catch (error) {
                if (mounted) notice(this.context, error.toString());
              }
            },
            child: Text(destination),
          ),
      ],
    ),
    Row(
      children: [
        Expanded(
          child: Text(
            'Saved routes',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        TextButton(
          onPressed: () => launch(SavedView(widget.session)),
          child: const Text('View all'),
        ),
      ],
    ),
    LoadState(
      future: saved,
      retry: () => setState(() => saved = loadSaved()),
      ready: (data) {
        final items = records(data['saved']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (items.isEmpty)
              const Panel(
                color: pale,
                child: Text('Your saved journeys will appear here.'),
              ),
            for (final item in items.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  onTap: () => launch(
                    JourneyDetails(widget.session, item['id'] as String),
                  ),
                  child: Text('${item['origin']} → ${item['destination']}'),
                ),
              ),
          ],
        );
      },
    ),
    FilledButton(
      style: FilledButton.styleFrom(backgroundColor: lime),
      onPressed: () => launch(SearchView(widget.session, budget: true)),
      child: const Text('Plan a budget-friendly route →'),
    ),
    const Text(
      'Faisalabad · Simulated transport data',
      style: TextStyle(color: muted, fontSize: 12),
    ),
  ]);

  Widget notificationIcon() => Badge(
    isLabelVisible: showBadge && unread > 0,
    label: Text('$unread'),
    child: svgIcon('alerts'),
  );

  @override
  Widget build(BuildContext context) {
    final child = switch (tab) {
      1 => SearchView(widget.session),
      2 => NotificationsView(widget.session, changed: refreshBadge),
      3 => SettingsView(widget.session),
      _ => home(context),
    };
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && tab != 0) changeTab(0);
      },
      child: Scaffold(
        appBar: tab >= 2
            ? AppBar(title: Text(tab == 2 ? 'Notifications' : 'Settings'))
            : null,
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: NavigationBar(
          height: 66,
          selectedIndex: tab,
          onDestinationSelected: changeTab,
          backgroundColor: Theme.of(context).colorScheme.surface,
          indicatorColor: lime,
          destinations: [
            NavigationDestination(icon: svgIcon('home'), label: 'Home'),
            NavigationDestination(icon: svgIcon('routes'), label: 'Routes'),
            NavigationDestination(
              icon: notificationIcon(),
              label: 'Notifications',
            ),
            NavigationDestination(icon: svgIcon('settings'), label: 'Settings'),
          ],
        ),
      ),
    );
  }
}

class ExploreView extends StatelessWidget {
  const ExploreView(this.session, {required this.changeTab, super.key});
  final TransitSession session;
  final ValueChanged<int> changeTab;
  @override
  Widget build(BuildContext context) {
    void tab(int index) {
      Navigator.pop(context);
      changeTab(index);
    }

    final actions = [
      ('⌂', 'Home', 'Your transport dashboard', () => tab(0)),
      ('↗', 'Routes', 'Search and compare journeys', () => tab(1)),
      (
        '₨',
        'Budget',
        'Affordable travel planning',
        () => openScreen(context, SearchView(session, budget: true)),
      ),
      (
        '✧',
        'Travel Assistant',
        'Ask about your bus journey',
        () => openScreen(context, AssistantView(session)),
      ),
      (
        '◎',
        'Live Map',
        'Simulated bus positions',
        () => openScreen(context, TrackingView(session)),
      ),
      (
        '↓',
        'Offline Routes',
        'View previously loaded journeys',
        () => openScreen(context, SavedView(session, offline: true)),
      ),
      ('!', 'Notifications', 'Arrival and service updates', () => tab(2)),
      ('⚙', 'Settings', 'Preferences, profile and storage', () => tab(3)),
    ];
    return MetroPage(
      title: 'Explore',
      children: [
        for (final (symbol, title, subtitle, go) in actions)
          Panel(
            onTap: go,
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: lime,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    symbol,
                    style: const TextStyle(
                      color: brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(subtitle, style: const TextStyle(color: muted)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: brand),
              ],
            ),
          ),
      ],
    );
  }
}
