import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException;

import '../cache/query_cache.dart';
import '../config/cebu_time.dart';
import '../theme/app_theme.dart';
import 'php_format.dart';
import 'skeletons.dart';

const gap = SizedBox(height: 14);
const inset = EdgeInsets.fromLTRB(18, 14, 18, 26);
String friendly(Object error) => switch (error) {
  AuthException e => e.message,
  PostgrestException e => e.message,
  FormatException e => e.message,
  _ => 'Could not finish this request. Check your connection and try again.',
};
void notice(BuildContext context, String message) {
  final bar = ScaffoldMessenger.of(context);
  bar.hideCurrentSnackBar();
  bar.showSnackBar(SnackBar(content: Text(message)));
}

class Panel extends StatelessWidget {
  final Widget child;
  final Color color;
  const Panel({super.key, required this.child, this.color = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: line),
    ),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  final String title;
  const SectionTitle(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w800,
      color: ink,
      letterSpacing: -.45,
    ),
  );
}

class FeedbackState extends StatelessWidget {
  final String message;
  final VoidCallback? retry;
  final IconData icon;
  const FeedbackState(
    this.message, {
    super.key,
    this.retry,
    this.icon = Icons.info_outline,
  });
  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: rose,
              child: Icon(icon, size: 28, color: red),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            if (retry != null)
              TextButton(onPressed: retry, child: const Text('Try again')),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (_, constraints) {
        if (!constraints.hasBoundedHeight) return content;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: content,
          ),
        );
      },
    );
  }
}

class AsyncContent<T> extends StatelessWidget {
  final AsyncSnapshot<T> snapshot;
  final Widget Function(T) builder;
  final VoidCallback? retry;
  final Widget? skeleton;
  const AsyncContent(
    this.snapshot,
    this.builder, {
    super.key,
    this.retry,
    this.skeleton,
  });
  @override
  Widget build(BuildContext context) {
    if (snapshot.hasData) return builder(snapshot.requireData);
    if (snapshot.hasError) {
      return FeedbackState(friendly(snapshot.error!), retry: retry);
    }
    return skeleton ?? const PaymentCardSkeleton();
  }
}

class LiveSection<T> extends StatefulWidget {
  final Stream<T> Function() load;
  final Widget Function(T) builder;
  final Widget? skeleton;
  const LiveSection({
    super.key,
    required this.load,
    required this.builder,
    this.skeleton,
  });
  @override
  State<LiveSection<T>> createState() => _LiveSectionState<T>();
}

class _LiveSectionState<T> extends State<LiveSection<T>> {
  @override
  Widget build(BuildContext context) {
    final stream = widget.load();
    final replay = stream is ReplayQuery<T> ? stream : null;
    return StreamBuilder<T>(
      key: ObjectKey(stream),
      stream: stream,
      initialData: replay?.latest,
      builder: (_, snapshot) => AsyncContent(
        snapshot,
        widget.builder,
        skeleton: widget.skeleton,
        retry: () => setState(() => replay?.refresh()),
      ),
    );
  }
}

class ActionButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final Future<void> Function()? action;
  const ActionButton(this.label, this.icon, this.action, {super.key});
  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: busy || widget.action == null
        ? null
        : () async {
            setState(() => busy = true);
            try {
              await widget.action!();
            } catch (e) {
              if (context.mounted) notice(context, friendly(e));
            } finally {
              if (mounted) setState(() => busy = false);
            }
          },
    icon: busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(widget.icon, size: 19),
    label: Text(widget.label),
  );
}

Future<DateTime?> pickMoment(
  BuildContext context,
  DateTime initial, {
  DateTime? earliest,
}) async {
  final min = earliest ?? DateTime.now();
  final start = cebuWallClock(initial.isBefore(min) ? min : initial);
  final day = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: DateUtils.dateOnly(cebuWallClock(min)),
    currentDate: DateUtils.dateOnly(cebuWallClock(DateTime.now())),
    lastDate: DateTime(start.year + 5, 12, 31),
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(start),
    helpText: 'Select time in Cebu (UTC+8)',
  );
  if (time == null) return null;
  final value = cebuInstant(
    day.year,
    day.month,
    day.day,
    time.hour,
    time.minute,
  );
  if (value.isBefore(min)) {
    if (context.mounted) {
      notice(context, 'Choose a time after ${dateLabel(min)}.');
    }
    return null;
  }
  return value;
}

class RentalDates extends StatelessWidget {
  final DateTime pickup, end;
  final void Function(DateTime, DateTime) changed;
  const RentalDates(this.pickup, this.end, this.changed, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Cebu time (UTC+8)',
          style: TextStyle(color: muted, fontSize: 11),
        ),
        Row(
          children: [
            Expanded(child: _date(context, 'Pickup', pickup, true)),
            const Icon(Icons.arrow_forward, size: 16, color: muted),
            Expanded(child: _date(context, 'Return', end, false)),
          ],
        ),
      ],
    ),
  );
  Widget _date(BuildContext context, String name, DateTime value, bool first) =>
      InkWell(
        onTap: () async {
          final date = await pickMoment(
            context,
            value,
            earliest: first ? null : pickup.add(const Duration(minutes: 1)),
          );
          if (date == null || !context.mounted) return;
          if (first) {
            changed(
              date,
              end.isAfter(date) ? end : date.add(const Duration(days: 1)),
            );
          } else {
            changed(pickup, date);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: red,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                dateLabel(value),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
}
