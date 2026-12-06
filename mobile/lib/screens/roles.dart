import 'package:material_ui/material_ui.dart';

import '../models/transit.dart';
import '../state/session.dart';
import '../theme/metro.dart';
import '../widgets/common.dart';
import 'support.dart';

class AdminView extends StatefulWidget {
  const AdminView(this.session, {super.key});
  final TransitSession session;
  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  late Future<Json> routes = widget.session.api.request('GET', '/admin/routes');
  String query = '';
  bool working = false;
  void reload() => setState(
    () => routes = widget.session.api.request('GET', '/admin/routes'),
  );

  Future<void> edit([Json? route]) async {
    final changed = await openScreen<bool>(
      context,
      RouteEditor(widget.session, route: route),
    );
    if (changed == true && mounted) reload();
  }

  Future<void> delete(Json route) async {
    if (working ||
        !await confirm(
          context,
          'Remove route?',
          'Remove ${route['code']} · ${route['name']} from the catalog?',
          'Remove',
        ) ||
        !mounted) {
      return;
    }
    setState(() => working = true);
    try {
      await widget.session.api.request(
        'DELETE',
        '/admin/routes/${route['id']}',
      );
      if (mounted) {
        reload();
        notice(context, 'Route removed.');
      }
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> exit() async {
    if (working ||
        !await confirm(
          context,
          'Log out?',
          'Sign in again to manage routes.',
          'Log out',
        ) ||
        !mounted) {
      return;
    }
    setState(() => working = true);
    try {
      await widget.session.logout();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext context) => MetroPage(
    title: 'Route Management',
    actions: [
      TextButton(onPressed: working ? null : exit, child: const Text('Exit')),
    ],
    children: [
      Text('Bus routes', style: Theme.of(context).textTheme.titleLarge),
      const Text('Manage route details and availability.'),
      TextField(
        onChanged: (value) =>
            setState(() => query = value.toLowerCase().trim()),
        decoration: const InputDecoration(
          labelText: 'Search routes',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      FilledButton(
        onPressed: working ? null : () => edit(),
        child: const Text('+ Add Route'),
      ),
      LoadState(
        future: routes,
        retry: reload,
        ready: (data) {
          final matches = records(data['routes'])
              .where(
                (row) => '${row['code']} ${row['name']}'.toLowerCase().contains(
                  query,
                ),
              )
              .toList();
          return Column(
            children: [
              if (matches.isEmpty)
                const Panel(
                  color: pale,
                  child: Text(
                    'No routes available. Change your search or add a route.',
                  ),
                ),
              for (final route in matches)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${route['code']} · ${route['name']}'),
                      subtitle: Text(
                        '${route['active'] == true ? 'Active' : 'Inactive'} · ${records(route['stops']).length} stops · ${money(route['farePaisa'] as int?)}',
                      ),
                      onTap: working ? null : () => edit(route),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Route actions',
                        enabled: !working,
                        onSelected: (value) {
                          if (value == 'edit') {
                            edit(route);
                          } else {
                            delete(route);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit or deactivate'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Remove route'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class RouteEditor extends StatefulWidget {
  const RouteEditor(this.session, {this.route, super.key});
  final TransitSession session;
  final Json? route;
  @override
  State<RouteEditor> createState() => _RouteEditorState();
}

class _RouteEditorState extends State<RouteEditor> {
  final form = GlobalKey<FormState>();
  late final code = TextEditingController(
    text: widget.route?['code'] as String?,
  );
  late final name = TextEditingController(
    text: widget.route?['name'] as String?,
  );
  late final fare = TextEditingController(
    text: widget.route?['farePaisa'] == null
        ? ''
        : ((widget.route!['farePaisa'] as int) / 100).toStringAsFixed(2),
  );
  late final times = TextEditingController(
    text: (widget.route?['departures'] as List<dynamic>? ?? [])
        .map((time) {
          final minutes = time as int;
          return '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
        })
        .join(', '),
  );
  late Future<List<Stop>> stops = widget.session.api.stops();
  late bool active = widget.route?['active'] as bool? ?? true;
  late final entries = <Json>[
    ...records(widget.route?['stops'])
        .map((row) => Map<String, dynamic>.from(row)),
  ];
  bool busy = false;
  Object? error;

  @override
  void dispose() {
    for (final field in [code, name, fare, times]) {
      field.dispose();
    }
    super.dispose();
  }

  List<int>? departures() {
    final values = times.text.split(',').map((value) => value.trim()).toList();
    final pattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
    if (values.any((value) => !pattern.hasMatch(value))) return null;
    final output = values
        .map(
          (time) =>
              int.parse(time.substring(0, 2)) * 60 +
              int.parse(time.substring(3)),
        )
        .toList();
    return output.toSet().length == output.length ? output : null;
  }

  Future<void> add(List<Stop> values) async {
    Stop? chosen;
    final offset = TextEditingController(text: entries.isEmpty ? '0' : '');
    final available = values
        .where((stop) => !entries.any((entry) => entry['stopId'] == stop.id))
        .toList();
    final entry = await showDialog<Json>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Add route stop'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StopPicker(
                  'Stop',
                  available,
                  chosen,
                  (stop) => refresh(() => chosen = stop),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: offset,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => refresh(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Minutes from first stop',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  chosen == null ||
                      !validOffset(int.tryParse(offset.text.trim()))
                  ? null
                  : () => Navigator.pop(context, {
                      'stopId': chosen!.id,
                      'name': chosen!.name,
                      'offsetMinutes': int.parse(offset.text.trim()),
                    }),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => offset.dispose());
    if (entry != null && mounted) setState(() => entries.add(entry));
  }

  bool validOffset(int? value) =>
      value != null &&
      value <= 720 &&
      (entries.isEmpty
          ? value == 0
          : value > (entries.last['offsetMinutes'] as int));

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (entries.length < 2 || entries.first['offsetMinutes'] != 0) {
      setState(
        () => error = const _EditorError(
          'Add at least two stops. The first stop must start at minute 0.',
        ),
      );
      return;
    }
    if (widget.route?['active'] == true &&
        !active &&
        (!await confirm(
              context,
              'Deactivate route?',
              'The route will be removed from new passenger searches.',
              'Deactivate',
            ) ||
            !mounted)) {
      return;
    }
    final id = widget.route?['id'];
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.session.api.request(
        id == null ? 'POST' : 'PUT',
        id == null ? '/admin/routes' : '/admin/routes/$id',
        body: {
          'code': code.text.trim(),
          'name': name.text.trim(),
          'active': active,
          'farePaisa': fare.text.trim().isEmpty
              ? null
              : (double.parse(fare.text.trim()) * 100).round(),
          'stops': entries,
          'departures': departures(),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) setState(() => error = failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MetroPage(
    title: widget.route == null ? 'Add Route' : 'Edit Route',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: code,
              enabled: !busy,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Route code'),
              validator: (value) =>
                  RegExp(r'^[A-Za-z0-9-]{2,20}$').hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Use 2–20 letters, numbers, or hyphens.',
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: name,
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Route name'),
              validator: (value) => (value?.trim().length ?? 0) < 2
                  ? 'Enter a route name.'
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: fare,
              enabled: !busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Fare in PKR (blank if unknown)',
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty || RegExp(r'^0(\.0{1,2})?$').hasMatch(text)) {
                  return null;
                }
                return budgetError(text);
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: times,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: 'Daily departures in PKT',
                hintText: '06:00, 11:30, 16:00',
              ),
              validator: (_) => departures() == null
                  ? 'Enter unique times in HH:mm format, separated by commas.'
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: active,
              onChanged: busy
                  ? null
                  : (value) => setState(() => active = value),
              title: const Text('Available to passengers'),
            ),
            const Text('Ordered stops and travel offsets'),
            for (final (index, entry) in entries.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(entry['name'] as String),
                subtitle: Text('${entry['offsetMinutes']} minutes'),
                trailing: IconButton(
                  onPressed: busy
                      ? null
                      : () => setState(() => entries.removeAt(index)),
                  tooltip: 'Remove ${entry['name']} from route',
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            LoadState(
              future: stops,
              retry: () => setState(() => stops = widget.session.api.stops()),
              ready: (values) => OutlinedButton(
                onPressed: busy ? null : () => add(values),
                child: const Text('Add stop'),
              ),
            ),
            if (error != null)
              error is _EditorError
                  ? Text(
                      error.toString(),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    )
                  : ErrorPanel(error: error!, retry: save),
            const SizedBox(height: 8),
            SubmitButton('Save route', save, busy: busy),
          ],
        ),
      ),
    ],
  );
}

class _EditorError implements Exception {
  const _EditorError(this.message);
  final String message;
  @override
  String toString() => message;
}

class DriverView extends StatefulWidget {
  const DriverView(this.session, {super.key});
  final TransitSession session;
  @override
  State<DriverView> createState() => _DriverViewState();
}

class _DriverViewState extends State<DriverView> {
  late Future<Json> assignments = widget.session.api.request(
    'GET',
    '/driver/trips',
  );
  bool busy = false;
  void reload() => setState(
    () => assignments = widget.session.api.request('GET', '/driver/trips'),
  );

  Future<void> change(Json trip, String action) async {
    if (busy) return;
    if (action == 'end' &&
        (!await confirm(
              context,
              'End trip?',
              'The bus will leave the simulated live map.',
              'End trip',
            ) ||
            !mounted)) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.session.api.request(
        'POST',
        '/driver/trips/${trip['id']}/$action',
      );
      if (mounted) {
        reload();
        notice(context, switch (action) {
          'end' => 'Trip completed.',
          'start' => 'Trip started.',
          _ => 'Simulated position updated.',
        });
      }
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> exit() async {
    if (busy ||
        !await confirm(
          context,
          'Log out?',
          'Active trips stay active until you end them.',
          'Log out',
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.session.logout();
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MetroPage(
    title: 'Driver Dashboard',
    actions: [
      TextButton(onPressed: busy ? null : exit, child: const Text('Log out')),
    ],
    children: [
      const Text(
        'METROMATE · DRIVER DEMO',
        style: TextStyle(color: brand, fontWeight: FontWeight.w700),
      ),
      LoadState(
        future: assignments,
        retry: reload,
        ready: (data) {
          final trips = records(data['trips']);
          final now = DateTime.now()
              .toUtc()
              .add(const Duration(hours: 5))
              .toIso8601String()
              .split('T')
              .first;
          final active = trips
              .where((trip) => trip['status'] == 'active')
              .firstOrNull;
          final visible = active == null ? trips : [active];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                active == null ? 'Assigned shuttle trips' : 'Trip in progress',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (visible.isEmpty)
                const Panel(child: Text('There are no trips assigned to you.')),
              for (final trip in visible)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Panel(
                    color: trip['status'] == 'active' ? lime : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${trip['routeCode']} · ${trip['routeName']}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${trip['busCode']} · ${trip['serviceDate']} · ${trip['status']}',
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('Route stops'),
                          children: [
                            for (final stop in records(trip['stops']))
                              ListTile(
                                dense: true,
                                title: Text(stop['name'] as String),
                                trailing: Text('+${stop['offsetMinutes']} min'),
                              ),
                          ],
                        ),
                        if (trip['status'] == 'assigned' &&
                            trip['serviceDate'] == now)
                          SubmitButton(
                            'Start Trip',
                            () => change(trip, 'start'),
                            busy: busy,
                          ),
                        if (trip['status'] == 'active') ...[
                          SubmitButton(
                            'Advance simulated position',
                            () => change(trip, 'position'),
                            busy: busy,
                          ),
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => openScreen(
                                    context,
                                    TrackingView(
                                      widget.session,
                                      tripId: trip['id'] as int,
                                    ),
                                  ),
                            child: const Text('View Bus Map'),
                          ),
                          OutlinedButton(
                            onPressed: busy ? null : () => change(trip, 'end'),
                            child: const Text('End trip'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      OutlinedButton(
        onPressed: busy ? null : reload,
        child: const Text('Refresh assignments'),
      ),
    ],
  );
}
