import 'package:material_ui/material_ui.dart';

import '../models/transit.dart';
import '../services/api.dart';
import '../services/current_location.dart';
import '../services/street_routing.dart';
import '../state/session.dart';
import '../theme/metro.dart';
import '../widgets/common.dart';
import '../widgets/location_origin_button.dart';
import 'journey_map.dart';
import 'support.dart';

const routePreferences = {
  'fastest': 'Fastest arrival',
  'cheapest': 'Lowest fare',
  'transfers': 'Fewer transfers',
};

class SearchView extends StatefulWidget {
  const SearchView(
    this.session, {
    this.budget = false,
    this.origin,
    this.destination,
    this.nearbyOrigin,
    super.key,
  });
  final TransitSession session;
  final bool budget;
  final Stop? origin;
  final Stop? destination;
  final NearbyStop? nearbyOrigin;
  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final form = GlobalKey<FormState>();
  final amount = TextEditingController();
  late Future<List<Stop>> stops;
  late Stop? origin = widget.origin;
  late Stop? destination = widget.destination;
  late NearbyStop? nearbyOrigin = widget.nearbyOrigin;
  late String preference = widget.session.routePreference;
  DateTime? departure;
  bool busy = false;
  Object? error;

  @override
  void initState() {
    super.initState();
    stops = widget.session.api.stops();
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> setDeparture() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 5));
    final today = DateTime(now.year, now.month, now.day);
    final date = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 14)),
      helpText: 'Departure date in Faisalabad',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: now.hour, minute: now.minute),
      helpText: 'Departure time in Faisalabad',
    );
    if (time == null || !mounted) return;
    setState(
      () => departure = DateTime.utc(
        date.year,
        date.month,
        date.day,
        time.hour - 5,
        time.minute,
      ),
    );
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    final sameStop = origin!.id == destination!.id;
    final nearby = nearbyOrigin;
    if (sameStop && (nearby == null || nearby.meters < 20)) {
      setState(
        () => error = const ApiFailure(
          'Choose a destination different from the starting point.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final walking = nearby == null
          ? null
          : await streetRouter.walking(nearby);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (sameStop) {
        await openScreen(context, JourneyMap(walking: walking!));
        return;
      }
      final atStop = walking?.hasWalk == true
          ? walking!.atStop(departure ?? DateTime.now().toUtc())
          : departure;
      final result = await widget.session.api.request(
        'POST',
        widget.budget ? '/journeys/budget' : '/journeys/search',
        body: {
          'originId': origin!.id,
          'destinationId': destination!.id,
          'preference': preference,
          if (atStop != null) 'departAt': atStop.toIso8601String(),
          if (widget.budget) 'budget': amount.text.trim(),
        },
      );
      if (!mounted) return;
      await openScreen(
        context,
        ResultsView(
          widget.session,
          result,
          budget: widget.budget,
          walking: walking,
        ),
      );
    } catch (failure) {
      if (mounted) setState(() => error = failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MetroPage(
    title: widget.budget ? 'Set Budget' : 'Routes Search',
    children: [
      if (!widget.budget) ...[
        const Text(
          'PLAN A TRIP  /  01',
          style: TextStyle(color: brand, fontWeight: FontWeight.w700),
        ),
        Text(
          'Find your best route',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ],
      LoadState(
        future: stops,
        retry: () => setState(() => stops = widget.session.api.stops()),
        ready: (values) => Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StopPicker(
                      'Starting point',
                      values,
                      origin,
                      (stop) => setState(() {
                        origin = stop;
                        nearbyOrigin = null;
                      }),
                      enabled: !busy,
                    ),
                    const SizedBox(height: 6),
                    LocationOriginButton(
                      stops: values,
                      onSelected: (nearby) => setState(() {
                        origin = nearby.stop;
                        nearbyOrigin = nearby;
                      }),
                      enabled: !busy,
                    ),
                    if (nearbyOrigin != null)
                      const Text(
                        'Start from your location',
                        style: TextStyle(color: brand),
                      ),
                    const SizedBox(height: 12),
                    StopPicker(
                      'Destination',
                      values,
                      destination,
                      (stop) => setState(() => destination = stop),
                      enabled: !busy,
                    ),
                    if (!widget.budget) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => openScreen(
                                context,
                                SearchView(
                                  widget.session,
                                  budget: true,
                                  origin: origin,
                                  destination: destination,
                                  nearbyOrigin: nearbyOrigin,
                                ),
                              ),
                        child: const Text('Travel budget · Optional'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (widget.budget) ...[
                TextFormField(
                  controller: amount,
                  enabled: !busy,
                  validator: budgetError,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Maximum travel budget',
                    prefixText: 'PKR ',
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 12),
                  child: Text('Budget for your complete journey.'),
                ),
              ],
              Text(
                'Your preference',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in routePreferences.entries)
                    ChoiceChip(
                      label: Text(option.value),
                      selected: preference == option.key,
                      selectedColor: lime,
                      onSelected: busy
                          ? null
                          : (_) => setState(() => preference = option.key),
                    ),
                ],
              ),
              OutlinedButton(
                onPressed: busy ? null : setDeparture,
                child: Text(
                  departure == null
                      ? 'Departure: now · PKT'
                      : 'Departure: ${localDateTime(departure!.toIso8601String())} PKT',
                ),
              ),
              if (error != null)
                ErrorPanel(error: error!, retry: busy ? null : submit),
              const SizedBox(height: 10),
              SubmitButton('Find routes', submit, busy: busy),
            ],
          ),
        ),
      ),
    ],
  );
}

class ResultsView extends StatelessWidget {
  const ResultsView(
    this.session,
    this.response, {
    required this.budget,
    this.walking,
    super.key,
  });
  final TransitSession session;
  final Json response;
  final bool budget;
  final WalkingLeg? walking;
  @override
  Widget build(BuildContext context) {
    final choices = records(response[budget ? 'affordable' : 'journeys']);
    final alternatives = budget ? records(response['alternatives']) : <Json>[];
    final amount = response['budgetPaisa'] as int?;
    final minimum = response['minimumPaisa'] as int?;
    final below = budget && choices.isEmpty && response['hasJourneys'] == true;
    return MetroPage(
      title: below
          ? 'Budget Help'
          : budget
          ? 'Route Options'
          : 'Route Results',
      children: [
        const Text(
          'Simulated timetable · Pakistan time (PKT)',
          style: TextStyle(color: muted),
        ),
        if (budget) Panel(color: lime, child: Text('Budget: ${money(amount)}')),
        if (choices.isEmpty)
          Panel(
            color: below ? warning : pale,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  below
                      ? 'No confirmed journey within budget'
                      : 'No routes found',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  below
                      ? minimum == null
                            ? 'The available journeys have unconfirmed fares.'
                            : 'The lowest confirmed fare is ${money(minimum)}. Increase your budget by ${money(minimum - amount!)}.'
                      : 'No trip with a usable connection is scheduled in the next 24 hours. Try a different stop or departure time.',
                ),
              ],
            ),
          ),
        if (choices.isNotEmpty)
          Text(
            budget ? 'Within budget' : 'Journey options',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        for (final (index, plan) in choices.indexed)
          JourneyTile(
            Journey(plan),
            number: index + 1,
            walking: walking,
            onTap: () => openJourney(
              context,
              session,
              plan['id'] as String,
              budget: amount,
              walking: walking,
              boardingWait: plan['waitBeforeDepartureMinutes'] as int?,
            ),
            onMap: () => openScreen(
              context,
              JourneyMap(journey: Journey(plan), walking: walking),
            ),
          ),
        if (alternatives.isNotEmpty)
          const Text(
            'Other journeys',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        for (final plan in alternatives)
          JourneyTile(
            Journey(plan),
            walking: walking,
            onTap: () => openJourney(
              context,
              session,
              plan['id'] as String,
              budget: amount,
              walking: walking,
              boardingWait: plan['waitBeforeDepartureMinutes'] as int?,
            ),
            onMap: () => openScreen(
              context,
              JourneyMap(journey: Journey(plan), walking: walking),
            ),
          ),
        if (budget || choices.isEmpty)
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: Text(budget ? 'Edit budget or destination' : 'Edit search'),
          ),
        const Text(
          'Simulated transport data · Times shown in PKT',
          style: TextStyle(color: muted),
        ),
      ],
    );
  }
}

class JourneyTile extends StatelessWidget {
  const JourneyTile(
    this.journey, {
    this.onTap,
    this.onMap,
    this.number,
    this.walking,
    super.key,
  });
  final Journey journey;
  final VoidCallback? onTap;
  final VoidCallback? onMap;
  final int? number;
  final WalkingLeg? walking;
  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (number != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: lime,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('$number'),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                journey.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(journey.legs.map((leg) => leg['name']).join(' → ')),
        Text(journey.times, style: const TextStyle(color: muted)),
        Text(journey.durationAndTransfers),
        if (walking case final walk? when walk.hasWalk)
          Text(
            '${walk.description}\n'
            '${durationText(walk.minutes + (journey.boardingWait ?? 0) + journey.duration)} from your location',
            style: const TextStyle(color: muted),
          ),
        if (journey.transfers > 0)
          Text(journey.timeBreakdown, style: const TextStyle(color: muted)),
        if ((journey.boardingWait ?? 0) > 0)
          Text(
            'First bus in ${durationText(journey.boardingWait!)} '
            '${walking?.hasWalk == true ? 'after reaching the stop' : 'from your selected time'}',
            style: const TextStyle(color: muted),
          ),
        Text(
          money(journey.fare),
          style: TextStyle(
            color: journey.fare == null ? const Color(0xff8a5700) : brand,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (journey.remaining != null)
          Text(
            journey.remaining! < 0
                ? 'Over budget by ${money(-journey.remaining!)}'
                : '${money(journey.remaining)} left',
          ),
        if (onTap != null || onMap != null)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (onTap != null)
                TextButton(onPressed: onTap, child: const Text('View details')),
              if (onMap != null)
                TextButton.icon(
                  onPressed: onMap,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Show on map'),
                ),
            ],
          ),
      ],
    ),
  );
}

enum JourneyPage { route, transfer, journey, fare }

Future<void> openJourney(
  BuildContext context,
  TransitSession session,
  String id, {
  int? budget,
  WalkingLeg? walking,
  int? boardingWait,
}) async {
  await openScreen(
    context,
    JourneyDetails(
      session,
      id,
      page: budget == null ? JourneyPage.route : JourneyPage.fare,
      budget: budget,
      walking: walking,
      boardingWait: boardingWait,
    ),
  );
}

class JourneyDetails extends StatefulWidget {
  const JourneyDetails(
    this.session,
    this.id, {
    this.page = JourneyPage.route,
    this.budget,
    this.snapshot,
    this.walking,
    this.boardingWait,
    super.key,
  });
  final TransitSession session;
  final String id;
  final JourneyPage page;
  final int? budget;
  final Json? snapshot;
  final WalkingLeg? walking;
  final int? boardingWait;
  @override
  State<JourneyDetails> createState() => _JourneyDetailsState();
}

class _JourneyDetailsState extends State<JourneyDetails> {
  late Future<Json> result;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    result = widget.snapshot == null ? load() : Future.value(widget.snapshot);
  }

  Future<Json> load() async {
    final session = widget.session;
    final owner = session.owner;
    Json plan;
    try {
      plan = await session.api.request('GET', '/journeys/${widget.id}');
    } on ApiFailure catch (error) {
      if (error.offline || (error.status != null && error.status! >= 500)) {
        final cached = await session.cache.get(owner, widget.id);
        if (cached != null) return cached;
      }
      rethrow;
    }
    try {
      await session.cache.put(owner, plan);
    } catch (_) {
      if (mounted) {
        notice(
          context,
          'Journey loaded. The local cache could not be updated.',
        );
      }
    }
    return plan;
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    final session = widget.session;
    final id = widget.id;
    try {
      final response = await session.api.request('PUT', '/saved/$id');
      if (!mounted) return;
      notice(
        context,
        response['created'] == true
            ? 'Route saved'
            : 'This route is already saved',
        action: response['created'] == true
            ? SnackBarAction(
                label: 'Undo',
                onPressed: () async {
                  try {
                    await session.api.request('DELETE', '/saved/$id');
                    if (mounted) notice(context, 'Saved route removed.');
                  } catch (error) {
                    if (mounted) notice(context, error.toString());
                  }
                },
              )
            : null,
      );
    } catch (error) {
      if (mounted) notice(context, error.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final title = switch (page) {
      JourneyPage.route => 'Route Details',
      JourneyPage.transfer => 'Transfer Guide',
      JourneyPage.journey => 'Journey Details',
      JourneyPage.fare => 'Fare Breakdown',
    };
    return MetroPage(
      title: title,
      children: [
        LoadState(
          future: result,
          retry: () => setState(() => result = load()),
          ready: (data) {
            final plan = Journey(data);
            final cached = data['cachedAt'] as String?;
            final remainder = widget.budget != null && plan.fare != null
                ? widget.budget! - plan.fare!
                : null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panel(
                  color: lime,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        page == JourneyPage.transfer
                            ? 'Change buses, not plans'
                            : plan.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(plan.durationAndTransfers),
                      Text('${plan.times} PKT'),
                      if (plan.transfers > 0) Text(plan.timeBreakdown),
                      Text(money(plan.fare)),
                      if (remainder != null)
                        Text(
                          remainder < 0
                              ? 'Over budget by ${money(-remainder)}'
                              : '${money(remainder)} left from your budget',
                        ),
                    ],
                  ),
                ),
                if (cached != null) ...[
                  const SizedBox(height: 12),
                  Panel(
                    color: warning,
                    child: Text(
                      'Cached route · retrieved $cached. Timetables and fares may have changed.',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => openScreen(
                    context,
                    JourneyMap(
                      journey: plan,
                      walking: widget.walking,
                      boardingWait: widget.boardingWait,
                    ),
                  ),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Show on map'),
                ),
                for (final (index, leg) in plan.legs.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${index + 1}  ${leg['code']} · ${leg['name']}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (index > 0)
                            Text(
                              'Transfer at ${leg['board']} · ${durationText(elapsedMinutes(plan.legs[index - 1]['arrivalAt'], leg['departureAt']))} between buses',
                              style: const TextStyle(color: brand),
                            ),
                          Text(
                            'Board ${leg['board']} · ${localDateTime(leg['departureAt'])}',
                          ),
                          Text(
                            'Get off at ${leg['alight']} · ${localDateTime(leg['arrivalAt'])}',
                          ),
                          Text(
                            '${durationText(elapsedMinutes(leg['departureAt'], leg['arrivalAt']))} riding · ${money(leg['farePaisa'] as int?)}',
                            style: const TextStyle(color: brand),
                          ),
                          if (page == JourneyPage.route ||
                              page == JourneyPage.journey)
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: const Text('Stops & times'),
                              children: [
                                for (final stop in records(leg['stops']))
                                  ListTile(
                                    dense: true,
                                    title: Text(stop['name'] as String),
                                    trailing: Text(localTime(stop['at'])),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (page != JourneyPage.journey) ...[
                  FilledButton(
                    onPressed: () => openScreen(
                      context,
                      JourneyDetails(
                        widget.session,
                        plan.id,
                        snapshot: data,
                        budget: widget.budget,
                        walking: widget.walking,
                        boardingWait: widget.boardingWait,
                        page: page == JourneyPage.route && plan.transfers > 0
                            ? JourneyPage.transfer
                            : JourneyPage.journey,
                      ),
                    ),
                    child: Text(
                      page == JourneyPage.route && plan.transfers > 0
                          ? 'View transfer guide'
                          : 'View journey details',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (page == JourneyPage.route ||
                    page == JourneyPage.journey) ...[
                  OutlinedButton.icon(
                    onPressed: cached != null || saving ? null : save,
                    icon: svgIcon('star'),
                    label: Text(saving ? 'Saving route…' : 'Save route'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: cached != null
                        ? null
                        : () => openScreen(
                            context,
                            TrackingView(widget.session, journeyId: plan.id),
                          ),
                    child: const Text('Track this journey'),
                  ),
                  if (cached != null)
                    OutlinedButton(
                      onPressed: () => setState(() => result = load()),
                      child: const Text('Refresh online'),
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
