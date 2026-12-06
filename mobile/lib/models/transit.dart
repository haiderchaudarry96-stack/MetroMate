import 'package:latlong2/latlong.dart';

typedef Json = Map<String, dynamic>;

List<Json> records(Object? data) => (data as List<dynamic>? ?? []).cast<Json>();

class Stop {
  const Stop(this.id, this.name, {this.latitude, this.longitude});
  factory Stop.fromJson(Json json) => Stop(
    json['id'] as int,
    json['name'] as String,
    latitude: double.tryParse(json['latitude']?.toString() ?? ''),
    longitude: double.tryParse(json['longitude']?.toString() ?? ''),
  );
  final int id;
  final String name;
  final double? latitude;
  final double? longitude;
  LatLng? get point {
    final lat = latitude;
    final lon = longitude;
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180) {
      return null;
    }
    return LatLng(lat, lon);
  }

  @override
  String toString() => name;
}

class Journey {
  Journey(this.json);
  final Json json;
  String get id => json['id'] as String;
  String get origin => json['origin'] as String;
  String get destination => json['destination'] as String;
  int get duration => json['durationMinutes'] as int;
  int get transfers => json['transfers'] as int;
  int get rideMinutes =>
      json['rideMinutes'] as int? ??
      legs.fold<int>(
        0,
        (total, leg) =>
            total + elapsedMinutes(leg['departureAt'], leg['arrivalAt']),
      );
  int get transferWait =>
      json['transferWaitMinutes'] as int? ?? duration - rideMinutes;
  int? get boardingWait => json['waitBeforeDepartureMinutes'] as int?;
  int? get fare => json['totalFarePaisa'] as int?;
  int? get remaining => json['remainingPaisa'] as int?;
  List<Json> get legs => records(json['legs']);
  String get title => '$origin → $destination';
  String get times {
    final departure = json['departureAt'];
    final arrival = json['arrivalAt'];
    final arrivalLabel = localDay(departure) == localDay(arrival)
        ? localTime(arrival)
        : localDateTime(arrival);
    return '${localDateTime(departure)} → $arrivalLabel';
  }

  String get durationAndTransfers {
    final connections = switch (transfers) {
      0 => 'Direct',
      1 => '1 transfer',
      _ => '$transfers transfers',
    };
    return '${durationText(duration)} total · $connections';
  }

  String get timeBreakdown =>
      '${durationText(rideMinutes)} riding + ${durationText(transferWait)} between buses';
}

String money(int? paisa) {
  if (paisa == null) return 'Fare unknown';
  final positive = paisa.abs();
  final whole = positive ~/ 100;
  final fraction = positive % 100;
  return 'PKR ${paisa < 0 ? '-' : ''}$whole${fraction == 0 ? '' : '.${fraction.toString().padLeft(2, '0')}'}';
}

DateTime? _instant(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

/// Timetables use the timezone of the simulated network.
DateTime? _pakistanTime(Object? value) =>
    _instant(value)?.add(const Duration(hours: 5));

String localTime(Object? value) {
  final local = _pakistanTime(value);
  if (local == null) return 'Unavailable';
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String? localDay(Object? value) {
  final local = _pakistanTime(value);
  return local?.toIso8601String().split('T').first;
}

String localDateTime(Object? value) {
  final local = _pakistanTime(value);
  if (local == null) return 'Unavailable';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${local.day} ${months[local.month - 1]}, ${localTime(value)}';
}

int elapsedMinutes(Object? start, Object? end) {
  final first = _instant(start);
  final last = _instant(end);
  return first == null || last == null ? 0 : last.difference(first).inMinutes;
}

String durationText(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  return remainder == 0 ? '$hours h' : '$hours h $remainder min';
}

String? budgetError(String? value) {
  final input = value?.trim() ?? '';
  if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(input)) {
    return 'Enter a PKR amount with up to two decimals.';
  }
  final amount = double.parse(input);
  return amount <= 0 || amount > 1000000
      ? 'Enter an amount from PKR 0.01 to PKR 1,000,000.'
      : null;
}
