import 'package:material_ui/material_ui.dart';

import '../models/transit.dart';
import '../state/session.dart';
import '../theme/metro.dart';
import '../widgets/common.dart';
import 'journeys.dart';

class AssistantView extends StatefulWidget {
  const AssistantView(this.session, {super.key});
  final TransitSession session;
  @override
  State<AssistantView> createState() => _AssistantViewState();
}

class _AssistantViewState extends State<AssistantView> {
  final controller = TextEditingController();
  final form = GlobalKey<FormState>();
  late Future<List<Stop>> stops = widget.session.api.stops();
  Stop? origin;
  String? question;
  Json? reply;
  Object? error;
  bool busy = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy || !form.currentState!.validate()) return;
    final message = controller.text.trim();
    setState(() {
      busy = true;
      question = message;
      reply = null;
      error = null;
    });
    try {
      final result = await widget.session.api.request(
        'POST',
        '/assistant',
        body: {'question': message, if (origin != null) 'originId': origin!.id},
      );
      if (!mounted) return;
      controller.clear();
      setState(() => reply = result);
    } catch (failure) {
      if (mounted) setState(() => error = failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recommendation = reply?['journey'] as Json?;
    return MetroPage(
      title: 'Travel Assistant',
      background: const Color(0xfff1f1f1),
      children: [
        LoadState(
          future: stops,
          retry: () => setState(() => stops = widget.session.api.stops()),
          ready: (values) => StopPicker(
            'Starting stop',
            values,
            origin,
            (value) => setState(() => origin = value),
            enabled: !busy,
          ),
        ),
        if (question != null) Panel(color: lime, child: Text(question!)),
        if (reply != null)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Travel assistant',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: brand),
                ),
                const SizedBox(height: 8),
                Text(reply!['message'] as String),
                if (recommendation != null) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => openJourney(
                      context,
                      widget.session,
                      recommendation['id'] as String,
                    ),
                    child: const Text('View route details'),
                  ),
                ],
              ],
            ),
          ),
        if (error != null) ErrorPanel(error: error!, retry: send),
        const Text(
          'Ask about the next bus, fare, or cheapest route to a stop. Include your starting point or choose it above.',
        ),
        Form(
          key: form,
          child: TextFormField(
            controller: controller,
            enabled: !busy,
            maxLength: 240,
            textInputAction: TextInputAction.send,
            onFieldSubmitted: (_) => send(),
            decoration: const InputDecoration(labelText: 'Type a message'),
            validator: (value) => (value?.trim().isEmpty ?? true)
                ? 'Enter a travel question.'
                : null,
          ),
        ),
        SubmitButton('Send message', send, busy: busy),
      ],
    );
  }
}

class SavedView extends StatefulWidget {
  const SavedView(this.session, {this.offline = false, super.key});
  final TransitSession session;
  final bool offline;
  @override
  State<SavedView> createState() => _SavedViewState();
}

class _SavedViewState extends State<SavedView> {
  late Future<List<Json>> items = load();
  final pending = <String>{};
  Future<List<Json>> load() async => widget.offline
      ? widget.session.cache.list(widget.session.owner)
      : records((await widget.session.api.request('GET', '/saved'))['saved']);
  void reload() => setState(() => items = load());

  Future<void> remove(String id) async {
    if (pending.contains(id)) return;
    setState(() => pending.add(id));
    try {
      await widget.session.api.request('DELETE', '/saved/$id');
      if (!mounted) return;
      reload();
      notice(
        context,
        'Saved route removed.',
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await widget.session.api.request('PUT', '/saved/$id');
              if (mounted) reload();
            } catch (error) {
              if (mounted) notice(context, error.toString());
            }
          },
        ),
      );
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => pending.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => MetroPage(
    title: widget.offline ? 'Offline Routes' : 'Saved routes',
    children: [
      if (widget.offline)
        const Panel(
          color: warning,
          child: Text(
            'Available on this device. Cached times and fares may be outdated.',
          ),
        ),
      LoadState(
        future: items,
        retry: reload,
        ready: (rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (rows.isEmpty)
              const Panel(
                color: pale,
                child: Text(
                  'No saved routes. Open a route while connected to make it available offline.',
                ),
              ),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${row['origin']} → ${row['destination']}'),
                    subtitle: widget.offline
                        ? Text('Retrieved ${row['cachedAt']}')
                        : null,
                    onTap: () => openJourney(
                      context,
                      widget.session,
                      row['id'] as String,
                    ),
                    trailing: widget.offline
                        ? null
                        : IconButton(
                            onPressed: pending.contains(row['id'])
                                ? null
                                : () => remove(row['id'] as String),
                            tooltip: 'Remove saved route',
                            icon: const Icon(Icons.delete_outline),
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
      OutlinedButton(onPressed: reload, child: const Text('Refresh')),
    ],
  );
}

class NotificationsView extends StatefulWidget {
  const NotificationsView(this.session, {this.changed, super.key});
  final TransitSession session;
  final VoidCallback? changed;
  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  late Future<Json> inbox = widget.session.api.request('GET', '/notifications');
  bool busy = false;
  void reload() => setState(
    () => inbox = widget.session.api.request('GET', '/notifications'),
  );

  Future<void> mark(int? id) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.session.api.request(
        id == null ? 'POST' : 'PATCH',
        id == null ? '/notifications/read-all' : '/notifications/$id',
      );
      if (mounted) {
        reload();
        widget.changed?.call();
      }
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LoadState(
    future: inbox,
    retry: reload,
    ready: (data) {
      final items = records(data['notifications']);
      final unread = data['unread'] as int;
      return pageList([
        OutlinedButton(
          onPressed: busy || unread == 0 ? null : () => mark(null),
          child: const Text('Mark all as read'),
        ),
        Text(
          unread == 0
              ? 'You’re all caught up'
              : 'Notifications · $unread unread',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (items.isEmpty)
          const Panel(
            color: pale,
            child: Text('New travel updates will appear here.'),
          ),
        for (final row in items)
          Panel(
            onTap: busy || row['readAt'] != null
                ? null
                : () => mark(row['id'] as int),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row['title'] as String,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(row['message'] as String),
                Text(
                  row['readAt'] == null
                      ? 'Unread · Tap to mark as read'
                      : 'Read',
                  style: const TextStyle(color: brand),
                ),
              ],
            ),
          ),
        OutlinedButton(
          onPressed: busy ? null : reload,
          child: const Text('Refresh'),
        ),
      ]);
    },
  );
}

class SettingsView extends StatefulWidget {
  const SettingsView(this.session, {super.key});
  final TransitSession session;
  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late Future<Json> prefs = widget.session.api.request('GET', '/preferences');
  bool busy = false;
  void reload() =>
      setState(() => prefs = widget.session.api.request('GET', '/preferences'));

  Future<void> action(Future<void> Function() operation) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await operation();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> update(Json changes) async {
    await action(() async {
      final result = await widget.session.api.request(
        'PATCH',
        '/preferences',
        body: changes,
      );
      await widget.session.storePreference(result['routePreference'] as String);
      if (mounted) {
        setState(() => prefs = Future.value(result));
        notice(context, 'Preferences saved.');
      }
    });
  }

  Future<void> removeCache() async {
    if (!await confirm(
          context,
          'Clear saved data?',
          'This removes cached route information from this device.',
          'Clear cache',
        ) ||
        !mounted) {
      return;
    }
    await action(() async {
      await widget.session.cache.clear(widget.session.owner);
      if (mounted) notice(context, 'Cache cleared.');
    });
  }

  @override
  Widget build(BuildContext context) => pageList([
    Panel(
      color: lime,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.session.displayName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(widget.session.user?['email'] as String? ?? ''),
          Text(widget.session.user?['phone'] as String? ?? ''),
        ],
      ),
    ),
    const Text('PREFERENCES', style: TextStyle(color: muted)),
    const Panel(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Language'),
        trailing: Text('English'),
      ),
    ),
    LoadState(
      future: prefs,
      retry: reload,
      ready: (value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notification preference'),
            subtitle: const Text('In-app service alerts'),
            value: value['notifications'] as bool,
            onChanged: busy
                ? null
                : (enabled) => update({'notifications': enabled}),
          ),
          DropdownButtonFormField<String>(
            initialValue: value['routePreference'] as String,
            decoration: const InputDecoration(
              labelText: 'Default route preference',
            ),
            items: [
              for (final option in routePreferences.entries)
                DropdownMenuItem(value: option.key, child: Text(option.value)),
            ],
            onChanged: busy
                ? null
                : (choice) {
                    if (choice != null) update({'routePreference': choice});
                  },
          ),
        ],
      ),
    ),
    const Text('SUPPORT & STORAGE', style: TextStyle(color: muted)),
    OutlinedButton(
      onPressed: busy ? null : removeCache,
      child: const Text('Clear cache'),
    ),
    OutlinedButton(
      onPressed: busy
          ? null
          : () => openScreen(context, SavedView(widget.session, offline: true)),
      child: const Text('Offline routes'),
    ),
    OutlinedButton(
      onPressed: busy
          ? null
          : () async {
              if (await confirm(
                    context,
                    'Log out?',
                    'You can sign in again whenever you need MetroMate.',
                    'Log out',
                  ) &&
                  mounted) {
                await action(widget.session.logout);
              }
            },
      child: const Text('Log out'),
    ),
  ]);
}

class TrackingView extends StatefulWidget {
  const TrackingView(this.session, {this.journeyId, this.tripId, super.key});
  final TransitSession session;
  final String? journeyId;
  final int? tripId;
  @override
  State<TrackingView> createState() => _TrackingViewState();
}

class _TrackingViewState extends State<TrackingView> {
  late Future<Json> tracking = load();
  Future<Json> load() => widget.session.api.request(
    'GET',
    '/tracking${widget.tripId != null
        ? '?tripId=${widget.tripId}'
        : widget.journeyId == null
        ? ''
        : '?journeyId=${widget.journeyId}'}',
  );
  void reload() => setState(() => tracking = load());
  @override
  Widget build(BuildContext context) => MetroPage(
    title: 'Live Bus Map',
    background: const Color(0xfff1f1f1),
    children: [
      const Text(
        'SIMULATED TRACKING · NO LIVE GPS',
        style: TextStyle(color: brand, fontWeight: FontWeight.w700),
      ),
      LoadState(
        future: tracking,
        retry: reload,
        ready: (data) {
          final buses = records(data['buses']);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (buses.isEmpty)
                const Panel(
                  color: pale,
                  child: Text(
                    'No active bus position is available. Refresh after a driver starts a trip.',
                  ),
                ),
              for (final bus in buses) ...[
                SizedBox(
                  height: 300,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/images/bus-map.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                      CustomPaint(
                        painter: _RoutePainter(records(bus['path']), bus),
                      ),
                    ],
                  ),
                ),
                Panel(
                  color: lime,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${bus['busCode']} · ${bus['routeName']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Simulated position: ${bus['latitude']}, ${bus['longitude']}',
                      ),
                      Text('Updated ${localTime(bus['recordedAt'])} PKT'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
      OutlinedButton(onPressed: reload, child: const Text('Refresh positions')),
    ],
  );
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.stops, this.position);
  final List<Json> stops;
  final Json position;

  @override
  void paint(Canvas canvas, Size size) {
    if (stops.length < 2) return;
    double read(Json point, String name) =>
        double.parse(point[name].toString());
    final xs = stops.map((stop) => read(stop, 'longitude')).toList()..sort();
    final ys = stops.map((stop) => read(stop, 'latitude')).toList()..sort();
    Offset point(Json stop) => Offset(
      26 +
          (xs.last == xs.first
                  ? 0.5
                  : (read(stop, 'longitude') - xs.first) /
                        (xs.last - xs.first)) *
              (size.width - 52),
      26 +
          (ys.last == ys.first
                  ? 0.5
                  : (ys.last - read(stop, 'latitude')) / (ys.last - ys.first)) *
              (size.height - 52),
    );
    final route = Path()..addPolygon(stops.map(point).toList(), false);
    canvas.drawPath(
      route,
      Paint()
        ..color = brand
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    for (final stop in stops) {
      canvas.drawCircle(point(stop), 4, Paint()..color = brand);
    }
    canvas.drawCircle(point(position), 10, Paint()..color = Colors.white);
    canvas.drawCircle(point(position), 7, Paint()..color = brand);
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) =>
      oldDelegate.position != position || oldDelegate.stops != stops;
}
