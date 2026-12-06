import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/transit.dart';
import '../services/api.dart';
import '../theme/metro.dart';

Future<T?> openScreen<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => screen));

Widget svgIcon(String name, {double size = 24}) =>
    SvgPicture.asset('assets/icons/$name.svg', width: size, height: size);

void notice(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String explanation,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(explanation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class MetroPage extends StatelessWidget {
  const MetroPage({
    super.key,
    this.title,
    required this.children,
    this.actions,
    this.bottom,
    this.background,
  });
  final String? title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? bottom;
  final Color? background;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: background,
    appBar: title == null
        ? null
        : AppBar(title: Text(title!), actions: actions),
    bottomNavigationBar: bottom,
    body: SafeArea(child: pageList(children)),
  );
}

Widget pageList(List<Widget> children) => ListView(
  padding: const EdgeInsets.all(16),
  children: [
    for (final child in children)
      Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
  ],
);

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color, this.onTap});
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: color ?? Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: color == null ? outline : Colors.transparent),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    );
  }
}

class LoadState<T> extends StatelessWidget {
  const LoadState({
    super.key,
    required this.future,
    required this.ready,
    required this.retry,
  });
  final Future<T> future;
  final Widget Function(T value) ready;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading travel information',
            ),
          ),
        );
      }
      if (snapshot.hasError) {
        return ErrorPanel(error: snapshot.error!, retry: retry);
      }
      return ready(snapshot.data as T);
    },
  );
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.error, this.retry});
  final Object error;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) {
    final failure = error is ApiFailure ? error as ApiFailure : null;
    return Panel(
      color: pale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            failure?.offline == true
                ? 'Connection unavailable'
                : 'Something went wrong',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: brand),
          ),
          const SizedBox(height: 8),
          Text(
            failure?.message ??
                'MetroMate could not load your information. Try again.',
          ),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

class SubmitButton extends StatelessWidget {
  const SubmitButton(this.label, this.submit, {super.key, this.busy = false});
  final String label;
  final VoidCallback? submit;
  final bool busy;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : submit,
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: 'Loading',
            ),
          )
        : Text(label),
  );
}

class StopPicker extends StatelessWidget {
  const StopPicker(
    this.label,
    this.stops,
    this.selected,
    this.onSelected, {
    super.key,
    this.enabled = true,
  });
  final String label;
  final List<Stop> stops;
  final Stop? selected;
  final ValueChanged<Stop> onSelected;
  final bool enabled;
  @override
  Widget build(BuildContext context) => FormField<Stop>(
    initialValue: selected,
    validator: (_) => selected == null ? 'Choose $label.' : null,
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: enabled
              ? () async {
                  final stop = await showSearch<Stop?>(
                    context: context,
                    delegate: _StopSearch(stops, label),
                  );
                  if (stop != null && context.mounted) {
                    field.didChange(stop);
                    onSelected(stop);
                  }
                }
              : null,
          icon: const Icon(Icons.place_outlined),
          label: Text(selected?.name ?? 'Choose $label'),
        ),
        if (field.hasError)
          Text(
            field.errorText!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
  );
}

class _StopSearch extends SearchDelegate<Stop?> {
  _StopSearch(this.stops, String label)
    : super(searchFieldLabel: 'Search $label');
  final List<Stop> stops;

  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      onPressed: () => query = '',
      tooltip: 'Clear search',
      icon: const Icon(Icons.clear),
    ),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final matches = stops
        .where(
          (stop) =>
              stop.name.toLowerCase().contains(query.trim().toLowerCase()),
        )
        .toList();
    if (matches.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'We couldn’t find that place. Check the spelling or choose another stop.',
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) => ListTile(
        title: Text(matches[index].name),
        onTap: () => close(context, matches[index]),
      ),
    );
  }
}
