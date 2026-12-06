import 'package:material_ui/material_ui.dart';

import '../models/transit.dart';
import '../services/current_location.dart';
import 'common.dart';

class LocationOriginButton extends StatefulWidget {
  const LocationOriginButton({
    required this.stops,
    required this.onSelected,
    required this.enabled,
    super.key,
  });
  final List<Stop> stops;
  final ValueChanged<NearbyStop> onSelected;
  final bool enabled;

  @override
  State<LocationOriginButton> createState() => _LocationOriginButtonState();
}

class _LocationOriginButtonState extends State<LocationOriginButton> {
  bool loading = false;

  Future<void> findStops() async {
    setState(() => loading = true);
    try {
      final matches = await stopsFromCurrentLocation(widget.stops);
      if (!mounted ||
          !widget.enabled ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (matches.isEmpty) {
        notice(
          context,
          'No mapped stops are available. Choose a starting point manually.',
        );
        return;
      }
      final selected = await showModalBottomSheet<NearbyStop>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Choose a stop near your location')),
              for (final match in matches)
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(match.stop.name),
                  subtitle: Text(match.distanceLabel),
                  onTap: () => Navigator.pop(context, match),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Text(
                  'For walking directions, Find routes shares your starting coordinates with the OpenStreetMap routing service.',
                ),
              ),
            ],
          ),
        ),
      );
      if (mounted && selected != null) widget.onSelected(selected);
    } on LocationProblem catch (error) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final recovery = error.recovery;
      notice(
        context,
        error.message,
        action: recovery == null
            ? null
            : SnackBarAction(
                label: 'Settings',
                onPressed: () => openLocationSettings(recovery),
              ),
      );
    } catch (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        notice(
          context,
          'Location is unavailable. Try again or choose a stop manually.',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: widget.enabled && !loading ? findStops : null,
    icon: loading
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.my_location),
    label: Text(loading ? 'Finding nearby stops…' : 'Use my location'),
  );
}
