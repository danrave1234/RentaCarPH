import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/cache/query_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/curved_crimson_header.dart';
import '../../../core/widgets/header_actions.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/vehicle_card.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/vehicle_repository.dart';
import '../../view_models/renter_view_models.dart';

IconData _categoryIcon(String? category) => switch (category) {
  null => TablerIcons.layout_grid,
  'SUV' || 'Crossover' => TablerIcons.car_suv,
  'MPV' || 'Van' => TablerIcons.caravan,
  'Pickup' => TablerIcons.truck,
  'Minibus' => TablerIcons.bus,
  'Luxury' => TablerIcons.diamond,
  'Motorcycle' => TablerIcons.motorbike,
  _ => TablerIcons.car,
};

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BrowseViewModel>();
    final days = RentalQuote.calculate(0, 0, vm.pickup, vm.end).days;
    return HeaderScaffold(
      header: const CurvedCrimsonHeader(
        'Browse vehicles',
        subtitle: 'Cebu City, Philippines',
        maxTextLines: 1,
        actions: MainHeaderActions(),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = switch (constraints.maxWidth) {
            >= 960 => 3,
            >= 600 => 2,
            _ => 1,
          };
          final controls = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    avatar: Icon(
                      TablerIcons.calendar_event,
                      size: 16,
                      color: vm.filterByDates ? crimson : muted,
                    ),
                    label: const Text('Trip dates'),
                    selected: vm.filterByDates,
                    showCheckmark: false,
                    onSelected: (_) => vm.setFilterByDates(true),
                  ),
                  ChoiceChip(
                    avatar: Icon(
                      TablerIcons.calendar,
                      size: 16,
                      color: vm.filterByDates ? muted : crimson,
                    ),
                    label: const Text('Any dates'),
                    selected: !vm.filterByDates,
                    showCheckmark: false,
                    onSelected: (_) => vm.setFilterByDates(false),
                  ),
                  if (vm.filterByDates)
                    Text(
                      days == 1 ? '1 day' : '$days days',
                      style: const TextStyle(color: muted),
                    ),
                ],
              ),
              if (vm.filterByDates) ...[
                gap,
                RentalDates(vm.pickup, vm.end, vm.dates),
              ],
              gap,
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: vm.text,
                      onChanged: vm.search,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(TablerIcons.search),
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
                      final result = await showModalBottomSheet<SearchFilters>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        showDragHandle: true,
                        builder: (_) =>
                            SafeArea(top: false, child: _Filters(vm.filters)),
                      );
                      if (result != null && context.mounted) vm.apply(result);
                    },
                    icon: Badge(
                      isLabelVisible: vm.filters != anyFilters,
                      child: const Icon(TablerIcons.adjustments_horizontal),
                    ),
                  ),
                ],
              ),
              gap,
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: FilterChip(
                        avatar: Icon(
                          vm.savedOnly
                              ? TablerIcons.heart_filled
                              : TablerIcons.heart,
                          size: 18,
                        ),
                        label: const Text('Saved'),
                        selected: vm.savedOnly,
                        onSelected: vm.setSavedOnly,
                      ),
                    ),
                    for (final c in const [null, ...vehicleCategories])
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          avatar: Icon(
                            _categoryIcon(c),
                            size: 16,
                            color: c == vm.category ? Colors.white : crimson,
                          ),
                          label: Text(c ?? 'All categories'),
                          selected: c == vm.category,
                          showCheckmark: false,
                          side: BorderSide(
                            color: c == vm.category
                                ? crimson
                                : red.withValues(alpha: 0.35),
                          ),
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
              SectionTitle(
                vm.filterByDates ? 'Available Vehicles' : 'All Vehicles',
              ),
            ],
          );
          final favorites = vm.savedOnly
              ? vm.repository.watchFavoriteIds()
              : null;
          return FutureBuilder<List<Vehicle>>(
            future: vm.results,
            initialData: vm.cachedResults,
            builder: (_, result) => StreamBuilder<Set<String>>(
              stream: favorites,
              initialData: favorites is ReplayQuery<Set<String>>
                  ? favorites.latest
                  : null,
              builder: (context, saved) {
                final ids = saved.data;
                // FutureBuilder retains the previous query's data while waiting.
                // Keep the search field mounted, but only show matching results.
                final matches = result.connectionState == ConnectionState.done
                    ? result.data
                    : vm.cachedResults;
                final cars = !vm.savedOnly
                    ? matches
                    : ids == null
                    ? null
                    : matches
                          ?.where((car) => ids.contains(car.id))
                          .toList();
                final rowCount = ((cars?.length ?? 0) + columns - 1) ~/ columns;
                return ListView.builder(
                  padding: responsivePadding(context),
                  itemCount: 2 + rowCount,
                  itemBuilder: (_, index) {
                    if (index == 0) return controls;
                    if (cars == null) {
                      if (!result.hasError) return const VehicleCardSkeleton();
                      return FeedbackState(
                        'Could not load vehicles. Check your connection and try again.',
                        retry: vm.reload,
                      );
                    }
                    if (index == 1) return _summary(vm, cars);
                    return _vehicleRow(
                      vm,
                      cars,
                      columns,
                      (index - 2) * columns,
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _summary(BrowseViewModel vm, List<Vehicle> cars) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        cars.length == 1 ? '1 Vehicle Found' : '${cars.length} Vehicles Found',
        style: const TextStyle(color: muted),
      ),
      gap,
      if (cars.isEmpty)
        FeedbackState(
          vm.savedOnly
              ? 'No saved vehicles match your search.'
              : 'No vehicles match. Try different dates or filters.',
          icon: vm.savedOnly ? TablerIcons.heart : TablerIcons.zoom_cancel,
          retry: vm.filters == anyFilters ? null : () => vm.apply(anyFilters),
          retryLabel: 'Clear filters',
        ),
    ],
  );

  Widget _vehicleRow(
    BrowseViewModel vm,
    List<Vehicle> cars,
    int columns,
    int start,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var column = 0; column < columns; column++) ...[
          if (column > 0) const SizedBox(width: 14),
          Expanded(
            child: start + column < cars.length
                ? VehicleCard(
                    cars[start + column],
                    key: ValueKey(cars[start + column].id),
                    filteredByDates: vm.filterByDates,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    ),
  );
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

  Widget number(
    String label,
    String initial,
    ValueChanged<String> changed, {
    IconData? icon,
  }) => TextFormField(
    initialValue: initial,
    keyboardType: TextInputType.number,
    onChanged: changed,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: icon == null ? null : Icon(icon, size: 20, color: crimson),
    ),
  );

  Widget options(
    String title,
    List<(String, IconData)> items,
    String? value,
    ValueChanged<String?> changed,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title),
      Wrap(
        spacing: 8,
        children: [
          for (final (label, icon) in items)
            ChoiceChip(
              avatar: Icon(
                icon,
                size: 16,
                color: label == value ? crimson : muted,
              ),
              label: Text(label),
              selected: label == value,
              showCheckmark: false,
              onSelected: (on) => setState(() => changed(on ? label : null)),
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
        const Row(
          children: [
            Icon(TablerIcons.currency_peso, size: 18, color: crimson),
            SizedBox(width: 6),
            Text('Daily rate'),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: number('Min ₱ / day', min, (s) => min = s)),
            const SizedBox(width: 8),
            Expanded(child: number('Max ₱ / day', max, (s) => max = s)),
          ],
        ),
        gap,
        number(
          'Minimum seats',
          seats,
          (s) => seats = s,
          icon: TablerIcons.armchair,
        ),
        gap,
        options(
          'Transmission',
          const [
            ('Automatic', TablerIcons.automatic_gearbox),
            ('Manual', TablerIcons.manual_gearbox),
          ],
          transmission,
          (v) => transmission = v,
        ),
        gap,
        options(
          'Fuel type',
          const [
            ('Gasoline', TablerIcons.gas_station),
            ('Diesel', TablerIcons.droplet),
          ],
          fuel,
          (v) => fuel = v,
        ),
        gap,
        ActionButton('Apply filters', TablerIcons.check, () async {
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
