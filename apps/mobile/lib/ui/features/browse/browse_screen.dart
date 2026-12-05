import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../view_models/renter_view_models.dart';

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BrowseViewModel>();
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const CurvedCrimsonHeader(
            'Browse vehicles',
            centerLogo: true,
            subtitle: 'Cebu City, Philippines',
          ),
          Padding(
            padding: inset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.manage_search,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionTitle('Vehicle Search and Selection'),
                          Text('Find a ride for your rental dates.'),
                        ],
                      ),
                    ),
                  ],
                ),
                gap,
                RentalDates(vm.pickup, vm.end, vm.dates),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: vm.text,
                        onChanged: vm.search,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search by brand, model, or type',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Filter vehicles',
                      style: IconButton.styleFrom(
                        backgroundColor: red,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        final result =
                            await showModalBottomSheet<SearchFilters>(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              showDragHandle: true,
                              builder: (_) => _Filters(vm.filters),
                            );
                        if (result != null && context.mounted) vm.apply(result);
                      },
                      icon: Badge(
                        isLabelVisible: vm.filters != anyFilters,
                        child: const Icon(Icons.tune),
                      ),
                    ),
                  ],
                ),
                gap,
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final c in [null, 'Sedan', 'SUV', 'Van', 'Pickup'])
                        Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: ChoiceChip(
                            label: Text(c ?? 'All Vehicles'),
                            selected: c == vm.category,
                            showCheckmark: false,
                            selectedColor: crimson,
                            labelStyle: TextStyle(
                              color: c == vm.category ? Colors.white : ink,
                            ),
                            onSelected: (_) => vm.select(c),
                          ),
                        ),
                    ],
                  ),
                ),
                gap,
                const SectionTitle('Available Vehicles'),
                FutureBuilder(
                  future: vm.results,
                  initialData: vm.cachedResults,
                  builder: (_, s) => AsyncContent(
                    s,
                    (cars) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${cars.length} Vehicles Found',
                          style: const TextStyle(color: muted),
                        ),
                        gap,
                        if (cars.isEmpty)
                          const FeedbackState(
                            'No vehicles match. Try different dates or filters.',
                            icon: Icons.search_off,
                          ),
                        for (final v in cars)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: VehicleCard(v),
                          ),
                      ],
                    ),
                    skeleton: const VehicleCardSkeleton(),
                    retry: vm.reload,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Filters extends StatefulWidget {
  final SearchFilters initial;
  const _Filters(this.initial);
  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  late String min, max, seats;
  String? transmission, fuel;
  @override
  void initState() {
    super.initState();
    final f = widget.initial;
    min = f.min?.toString() ?? '';
    max = f.max?.toString() ?? '';
    seats = f.seats?.toString() ?? '';
    transmission = f.transmission;
    fuel = f.fuel;
  }

  Widget number(String label, String initial, ValueChanged<String> changed) =>
      TextFormField(
        initialValue: initial,
        keyboardType: TextInputType.number,
        onChanged: changed,
        decoration: InputDecoration(labelText: label),
      );
  Widget options(
    String title,
    List<String> items,
    String? value,
    ValueChanged<String?> changed,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title),
      Wrap(
        spacing: 8,
        children: [
          for (final s in items)
            ChoiceChip(
              label: Text(s),
              selected: s == value,
              onSelected: (on) => setState(() => changed(on ? s : null)),
            ),
        ],
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Filter vehicles'),
        gap,
        Row(
          children: [
            Expanded(child: number('Min ₱ / day', min, (s) => min = s)),
            const SizedBox(width: 8),
            Expanded(child: number('Max ₱ / day', max, (s) => max = s)),
          ],
        ),
        gap,
        number('Minimum seats', seats, (s) => seats = s),
        gap,
        options(
          'Transmission',
          ['Automatic', 'Manual'],
          transmission,
          (v) => transmission = v,
        ),
        gap,
        options('Fuel type', ['Gasoline', 'Diesel'], fuel, (v) => fuel = v),
        gap,
        ActionButton('Apply filters', Icons.check, () async {
          final a = double.tryParse(min),
              b = double.tryParse(max),
              n = int.tryParse(seats);
          if ((min.isNotEmpty && (a == null || !a.isFinite || a < 0)) ||
              (max.isNotEmpty && (b == null || !b.isFinite || b < 0)) ||
              (a != null && b != null && a > b) ||
              (seats.isNotEmpty && (n == null || n < 1))) {
            throw const FormatException(
              'Check your price range and minimum seats.',
            );
          }
          Navigator.pop(context, (
            min: a,
            max: b,
            seats: n,
            transmission: transmission,
            fuel: fuel,
          ));
        }),
        TextButton(
          onPressed: () => Navigator.pop(context, anyFilters),
          child: const Text('Clear filters'),
        ),
      ],
    ),
  );
}
