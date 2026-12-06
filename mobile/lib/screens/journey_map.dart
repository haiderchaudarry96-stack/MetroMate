import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/transit.dart';
import '../services/street_routing.dart';
import '../theme/metro.dart';
import '../widgets/common.dart';

const _walkColor = Color(0xff005bc4);
const _busColors = [
  brand,
  Color(0xff8039a4),
  Color(0xffaa480a),
  Color(0xff007982),
];
final _dashed = StrokePattern.dashed(segments: const [7, 6]);

class JourneyMap extends StatefulWidget {
  const JourneyMap({this.journey, this.walking, this.boardingWait, super.key})
    : assert(journey != null || walking != null);

  final Journey? journey;
  final WalkingLeg? walking;
  final int? boardingWait;

  @override
  State<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<JourneyMap> {
  final _controller = MapController();
  late final _legs = [
    for (final (index, leg) in (widget.journey?.legs ?? <Json>[]).indexed)
      _BusMapLeg(leg, _busColors[index % _busColors.length]),
  ];
  bool _loadingRoads = true;
  bool _movedMap = false;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    if (_legs.every((leg) => leg.stopPoints.length < 2)) {
      _loadingRoads = false;
    } else {
      _loadRoads();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadRoads() async {
    for (final leg in _legs) {
      final street = await streetRouter.bus(
        leg.stopPoints,
        shouldContinue: () => mounted,
      );
      if (!mounted) return;
      setState(() => leg.street = street);
    }
    setState(() => _loadingRoads = false);
    if (_mapReady && !_movedMap) {
      if (_fit case final fit?) _controller.fitCamera(fit);
    }
  }

  Stop? get _destination =>
      _legs.lastOrNull?.stops.lastOrNull ?? widget.walking?.start.stop;
  LatLng? get _origin =>
      widget.walking?.start.origin ??
      _legs.firstOrNull?.stops.firstOrNull?.point;

  List<LatLng> get _mapPoints => [
    ?_origin,
    ?_destination?.point,
    for (final leg in _legs) ...[...leg.stopPoints, ...leg.points],
    if (widget.walking case final walk? when walk.hasWalk) ...walk.points,
  ];

  CameraFit? get _fit {
    final points = _mapPoints.toSet();
    return points.length < 2
        ? null
        : CameraFit.coordinates(
            coordinates: points.toList(),
            padding: const EdgeInsets.fromLTRB(42, 38, 55, 45),
            maxZoom: 18,
          );
  }

  Marker _pin(LatLng point, IconData icon, String label, Color color) => Marker(
    point: point,
    width: 30,
    height: 30,
    child: Tooltip(
      message: label,
      triggerMode: TooltipTriggerMode.tap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Icon(icon, color: Colors.white, size: 16),
      ),
    ),
  );

  Future<void> _openLink(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      notice(context, 'Unable to open the map link.');
    }
  }

  Widget _map() {
    final points = _mapPoints;
    if (points.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This journey has no saved map coordinates. Open it online to refresh its map.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final walking = widget.walking;
    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: points.first,
            initialZoom: 17,
            initialCameraFit: _fit,
            onMapReady: () => _mapReady = true,
            minZoom: 4,
            maxZoom: 19,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onPositionChanged: (_, hasGesture) {
              if (hasGesture) _movedMap = true;
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'edu.nu.metromate.metromate',
              maxNativeZoom: 19,
              panBuffer: 0,
            ),
            PolylineLayer(
              polylines: [
                for (final leg in _legs)
                  if (leg.points.length > 1)
                    Polyline(
                      points: leg.points,
                      color: leg.color,
                      strokeWidth: 5,
                      borderStrokeWidth: 2,
                      borderColor: Colors.white,
                      pattern: leg.street == null
                          ? _dashed
                          : const StrokePattern.solid(),
                    ),
                for (final leg in _legs)
                  for (final connector in leg.stopConnectors)
                    Polyline(
                      points: connector,
                      color: leg.color,
                      strokeWidth: 3,
                      pattern: _dashed,
                    ),
                if (walking != null && walking.hasWalk)
                  Polyline(
                    points: walking.points,
                    color: _walkColor,
                    strokeWidth: 4,
                    borderStrokeWidth: 2,
                    borderColor: Colors.white,
                    pattern: _dashed,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (final leg in _legs)
                  for (final (index, stop) in leg.stops.indexed)
                    if (stop.point case final point?
                        when index > 0 && index < leg.stops.length - 1)
                      Marker(
                        point: point,
                        width: 10,
                        height: 10,
                        child: Tooltip(
                          message: stop.name,
                          triggerMode: TooltipTriggerMode.tap,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              border: Border.all(color: leg.color, width: 2),
                            ),
                          ),
                        ),
                      ),
                if (_origin case final point?)
                  _pin(
                    point,
                    walking == null ? Icons.directions_bus : Icons.my_location,
                    walking == null
                        ? _legs.first.data['board'] as String
                        : 'Your location',
                    walking == null ? brand : _walkColor,
                  ),
                if (_legs.firstOrNull?.stops.firstOrNull?.point
                    case final point? when walking?.hasWalk == true)
                  _pin(
                    point,
                    Icons.directions_bus,
                    _legs.first.data['board'] as String,
                    brand,
                  ),
                for (final leg in _legs.skip(1))
                  if (leg.stops.firstOrNull?.point case final point?)
                    _pin(
                      point,
                      Icons.swap_horiz,
                      'Transfer at ${leg.data['board']}',
                      leg.color,
                    ),
                if (_destination?.point case final point?)
                  _pin(point, Icons.flag, _destination!.name, ink),
              ],
            ),
            SimpleAttributionLayer.singleLink(
              text: '© OpenStreetMap contributors',
              onTap: () =>
                  _openLink(Uri.https('www.openstreetmap.org', '/copyright')),
            ),
          ],
        ),
        if (_fit != null)
          Positioned(
            top: 10,
            right: 10,
            child: FloatingActionButton.small(
              heroTag: null,
              tooltip: 'Fit full route',
              backgroundColor: Colors.white,
              foregroundColor: ink,
              onPressed: () {
                _movedMap = false;
                _controller.fitCamera(_fit!);
              },
              child: const Icon(Icons.center_focus_strong),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final journey = widget.journey;
    final walking = widget.walking;
    final wait = widget.boardingWait ?? journey?.boardingWait;
    final duration =
        (walking?.minutes ?? 0) + (journey?.duration ?? 0) + (wait ?? 0);
    final pathTitle = walking == null
        ? journey!.title
        : 'Your location → ${journey?.destination ?? walking.start.stop.name}';
    return Scaffold(
      appBar: AppBar(title: const Text('Journey map')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 6, child: _map()),
            if (_loadingRoads) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              flex: 4,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                children: [
                  Text(
                    pathTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    journey == null
                        ? '${durationText(duration)} · Walking'
                        : '${durationText(duration)} · ${money(journey.fare)}\nArrive ${localDateTime(journey.json['arrivalAt'])} PKT',
                    style: const TextStyle(color: muted),
                  ),
                  if (walking case final walk? when walk.hasWalk)
                    _step(
                      Icons.directions_walk,
                      _walkColor,
                      walk.description,
                      'Your location → ${walk.start.stop.name}',
                    ),
                  for (final (index, leg) in _legs.indexed) ...[
                    if (index > 0)
                      _step(
                        Icons.swap_horiz,
                        leg.color,
                        'Transfer at ${leg.data['board']}',
                        '${durationText(elapsedMinutes(_legs[index - 1].data['arrivalAt'], leg.data['departureAt']))} between buses',
                      ),
                    _step(
                      Icons.directions_bus,
                      leg.color,
                      '${leg.data['code']} · ${leg.data['name']}',
                      '${leg.data['board']} → ${leg.data['alight']}\n'
                          '${localTime(leg.data['departureAt'])} → ${localTime(leg.data['arrivalAt'])} PKT'
                          '${index == 0 && (wait ?? 0) > 0 ? ' · ${durationText(wait!)} before boarding' : ''}',
                    ),
                  ],
                  if (_legs.isNotEmpty)
                    Text(
                      _loadingRoads
                          ? 'Finding road paths between the scheduled stops…'
                          : _legs.any((leg) => leg.street == null)
                          ? 'Simulated bus routes. Dashed bus lines show connections between mapped stops where road paths are unavailable.'
                          : 'Simulated bus routes with estimated road paths. Short dashed links connect stop pins to the road.',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => _openLink(
                        Uri.https('www.openstreetmap.org', '/fixthemap'),
                      ),
                      child: const Text('Report a map issue'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(IconData icon, Color color, String title, String subtitle) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: color),
        title: Text(title),
        subtitle: Text(subtitle),
      );
}

class _BusMapLeg {
  _BusMapLeg(this.data, this.color);

  final Json data;
  final Color color;
  StreetPath? street;
  late final stops = records(data['stops']).map(Stop.fromJson).toList();
  late final List<LatLng> stopPoints = stops.every((stop) => stop.point != null)
      ? stops.map((stop) => stop.point!).toList()
      : [];

  List<LatLng> get points => street?.points ?? stopPoints;

  List<List<LatLng>> get stopConnectors {
    final road = street;
    if (road == null || stopPoints.isEmpty) return [];
    const distance = Distance();
    return [
      if (distance(stopPoints.first, road.points.first) >= 20)
        [stopPoints.first, road.points.first],
      if (distance(stopPoints.last, road.points.last) >= 20)
        [road.points.last, stopPoints.last],
    ];
  }
}
