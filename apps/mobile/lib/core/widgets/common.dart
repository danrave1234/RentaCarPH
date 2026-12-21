import 'package:material_ui/material_ui.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException;

import '../cache/query_cache.dart';
import '../config/cebu_time.dart';
import '../theme/app_theme.dart';
import 'php_format.dart';
import 'responsive.dart';
import 'skeletons.dart';

export 'responsive.dart' show inset;

const gap = SizedBox(height: 14);
final _networkDetails = RegExp(
  r'https?://|failed host lookup|socketexception|clientexception',
  caseSensitive: false,
);

String friendly(Object error) {
  const fallback =
      'Could not finish this request. Check your connection and try again.';
  final message = switch (error) {
    AuthException e => e.message,
    PostgrestException e => e.message,
    FormatException e => e.message,
    _ => fallback,
  };
  return _networkDetails.hasMatch(message) ? fallback : message;
}

void notice(BuildContext context, String message) {
  final bar = ScaffoldMessenger.of(context);
  bar.hideCurrentSnackBar();
  bar.showSnackBar(SnackBar(content: Text(message)));
}

class Panel extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  const Panel({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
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
  final String retryLabel;
  final IconData icon;
  const FeedbackState(
    this.message, {
    super.key,
    this.retry,
    this.retryLabel = 'Try again',
    this.icon = TablerIcons.info_circle,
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
              TextButton(onPressed: retry, child: Text(retryLabel)),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (_, constraints) {
        if (!constraints.hasBoundedHeight) return content;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: responsivePadding(context, base: EdgeInsets.zero),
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
  SelectableDayPredicate? selectableDayPredicate,
}) async {
  final min = earliest ?? DateTime.now();
  final start = cebuWallClock(initial.isBefore(min) ? min : initial);
  final day = await showDatePicker(
    context: context,
    initialDate:
        selectableDayPredicate?.call(DateUtils.dateOnly(start)) == false
        ? null
        : start,
    firstDate: DateUtils.dateOnly(cebuWallClock(min)),
    currentDate: DateUtils.dateOnly(cebuWallClock(DateTime.now())),
    lastDate: DateTime(start.year + 5, 12, 31),
    selectableDayPredicate: selectableDayPredicate,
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
  final SelectableDayPredicate? selectableDayPredicate;
  final bool compact;
  const RentalDates(
    this.pickup,
    this.end,
    this.changed, {
    super.key,
    this.selectableDayPredicate,
    this.compact = false,
  });
  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.all(compact ? 10 : 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Cebu time (UTC+8)',
          style: TextStyle(color: muted, fontSize: 11),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final startTile = DateSelector(
              label: 'Pickup',
              value: pickup,
              compact: compact,
              selectableDayPredicate: selectableDayPredicate,
              onChanged: (date) => changed(
                date,
                end.isAfter(date) ? end : date.add(const Duration(days: 1)),
              ),
            );
            final endTile = DateSelector(
              label: 'Return',
              value: end,
              compact: compact,
              earliest: pickup.add(const Duration(minutes: 1)),
              selectableDayPredicate: selectableDayPredicate,
              onChanged: (date) => changed(pickup, date),
            );
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            if (constraints.maxWidth < (compact ? 244 * scale : 480)) {
              return Column(
                children: [startTile, const SizedBox(height: 8), endTile],
              );
            }
            return Row(
              children: [
                Expanded(child: startTile),
                const SizedBox(width: 10),
                Expanded(child: endTile),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class DateSelector extends StatelessWidget {
  const DateSelector({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.earliest,
    this.selectableDayPredicate,
    this.compact = false,
  });

  final String label;
  final DateTime value;
  final DateTime? earliest;
  final SelectableDayPredicate? selectableDayPredicate;
  final ValueChanged<DateTime> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () async {
            final date = await pickMoment(
              context,
              value,
              earliest: earliest,
              selectableDayPredicate: selectableDayPredicate,
            );
            if (date != null && context.mounted) onChanged(date);
          },
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: red.withValues(alpha: 0.35),
                width: 1.4,
              ),
            ),
            padding: EdgeInsets.all(compact ? 8 : 12),
            child: Row(
              children: [
                if (compact)
                  const Icon(
                    TablerIcons.calendar_month,
                    size: 17,
                    color: crimson,
                  )
                else
                  const CircleAvatar(
                    radius: 17,
                    backgroundColor: roseTint,
                    child: Icon(
                      TablerIcons.calendar_month,
                      color: crimson,
                      size: 20,
                    ),
                  ),
                SizedBox(width: compact ? 6 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          color: crimson,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        dateLabel(value),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: compact ? 12 : null,
                        ),
                      ),
                      if (!compact)
                        const Text(
                          'Tap to select',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                    ],
                  ),
                ),
                if (!compact)
                  const Icon(
                    TablerIcons.calendar_event,
                    size: 18,
                    color: crimson,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
