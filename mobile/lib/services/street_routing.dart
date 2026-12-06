import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/transit.dart';
import 'current_location.dart';

final streetRouter = StreetRouter();

class StreetPath {
  const StreetPath(this.points, this.meters, this.minutes);

  final List<LatLng> points;
  final double meters;
  final int minutes;
}

class WalkingLeg {
  const WalkingLeg(this.start, this.street);

  final NearbyStop start;
  final StreetPath? street;

  double get meters => street?.meters ?? start.meters;
  int get minutes =>
      street?.minutes ??
      (start.meters < 20 ? 0 : (start.meters / 55).ceil() + 2);
  bool get hasWalk => minutes > 0;
  String get description =>
      'Walk ${durationText(minutes)} · ${distanceText(meters)}'
      '${street == null ? ' · straight-line estimate' : ''}';
  List<LatLng> get points =>
      street?.points ?? [start.origin, start.stop.point!];

  DateTime atStop(DateTime departure) =>
      departure.add(Duration(minutes: minutes));
}

String distanceText(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1)} km';

class StreetRouter {
  StreetRouter({
    http.Client? client,
    this.requestInterval = const Duration(seconds: 1),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration requestInterval;
  final _clock = Stopwatch()..start();
  final _busCache = <Uri, StreetPath>{};
  Future<void> _queue = Future.value();
  Duration? _lastRequest;

  Future<WalkingLeg> walking(NearbyStop start) async {
    if (start.meters < 20) return WalkingLeg(start, null);
    final path = await _route('foot', [
      start.origin,
      start.stop.point!,
    ], shouldContinue: () => true);
    return WalkingLeg(start, path);
  }

  Future<StreetPath?> bus(
    List<LatLng> stops, {
    required bool Function() shouldContinue,
  }) => _route('car', stops, shouldContinue: shouldContinue);

  Future<StreetPath?> _route(
    String profile,
    List<LatLng> points, {
    required bool Function() shouldContinue,
  }) {
    if (points.length < 2) return Future.value(null);
    final waypoints = points
        .map(
          (point) =>
              '${point.longitude.toStringAsFixed(6)},${point.latitude.toStringAsFixed(6)}',
        )
        .join(';');
    final uri = Uri.https(
      'routing.openstreetmap.de',
      '/routed-$profile/route/v1/driving/$waypoints',
      {
        'overview': 'full',
        'geometries': 'geojson',
        'generate_hints': 'false',
        // Demo stop coordinates can sit away from the nearest drivable road.
        'radiuses': List.filled(
          points.length,
          profile == 'car' ? '500' : '150',
        ).join(';'),
      },
    );
    final result = _queue.then((_) async {
      if (!shouldContinue()) return null;
      final cached = _busCache[uri];
      if (cached != null) return cached;
      final lastRequest = _lastRequest;
      if (lastRequest != null) {
        final remaining = requestInterval - (_clock.elapsed - lastRequest);
        if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      }
      if (!shouldContinue()) return null;
      _lastRequest = _clock.elapsed;
      final path = await _fetch(uri);
      if (path != null && profile == 'car') {
        if (_busCache.length >= 64) _busCache.remove(_busCache.keys.first);
        _busCache[uri] = path;
      }
      return path;
    });
    _queue = result.then<void>((_) {});
    return result;
  }

  Future<StreetPath?> _fetch(Uri uri) async {
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'User-Agent':
                  'MetroMate-Android/2.0 (edu.nu.metromate.metromate)',
            },
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return null;
      final payload = jsonDecode(response.body) as Json;
      if (payload['code'] != 'Ok') return null;
      final route = records(payload['routes']).first;
      final geometry = route['geometry'] as Json;
      final points = (geometry['coordinates'] as List)
          .map((raw) {
            final pair = raw as List;
            return LatLng(
              (pair[1] as num).toDouble(),
              (pair[0] as num).toDouble(),
            );
          })
          .toList(growable: false);
      if (points.length < 2) return null;
      return StreetPath(
        points,
        (route['distance'] as num).toDouble(),
        ((route['duration'] as num) / 60).ceil(),
      );
    } catch (_) {
      return null;
    }
  }
}
