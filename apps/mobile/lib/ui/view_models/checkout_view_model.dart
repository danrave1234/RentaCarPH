import 'package:flutter/foundation.dart';

import '../../data/models/booked_date_range.dart';
import '../../data/models/booking_model.dart';
import '../../data/models/vehicle_model.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/booking_repository.dart';
import '../../data/repositories/vehicle_repository.dart';
import 'renter_view_models.dart';

class CheckoutViewModel extends ChangeNotifier {
  final String vehicleId;
  final AccountViewModel? account;
  final VehicleRepository vehicles;
  final BookingRepository bookings;
  final AuthRepository auth;
  late Future<Vehicle> vehicle;
  late final Future<void> availability;
  List<BookedDateRange>? _bookedRanges;
  List<BookedDateRange> get bookedRanges => _bookedRanges ?? const [];
  bool get checkingAvailability => _bookedRanges == null;
  bool get datesBooked =>
      bookedRanges.any((range) => range.overlapsRange(pickup, end));
  bool get canPrepare =>
      !preparing && (draft != null || (!checkingAvailability && !datesBooked));

  DateTime pickup, end;
  String method = 'gcash';
  PaymentDraft? draft;
  bool preparing = false;
  bool _disposed = false;

  CheckoutViewModel(
    this.vehicleId,
    this.vehicles,
    this.bookings,
    this.auth,
    this.pickup,
    this.end, [
    this.account,
  ]) {
    account?.addListener(reload);
    vehicle = vehicles.detail(vehicleId);
    availability = _loadAvailability();
  }

  Future<void> _loadAvailability() async {
    final ranges = await vehicles.bookedRanges(vehicleId);
    if (_disposed) return;
    _bookedRanges = ranges.toList()
      ..sort((a, b) => a.firstDay.compareTo(b.firstDay));

    // Preserve the selected times and rental length as the window moves.
    for (final range in bookedRanges) {
      if (!range.overlapsRange(pickup, end)) continue;
      final days = range.lastDay
          .difference(BookedDateRange.dayInCebu(pickup))
          .inDays;
      final shift = Duration(days: days + 1);
      pickup = pickup.add(shift);
      end = end.add(shift);
    }
    notifyListeners();
  }

  void reload() {
    vehicle = vehicles.detail(vehicleId);
    notifyListeners();
  }

  void changeDates(DateTime start, DateTime finish) {
    if (checkingAvailability || preparing || draft != null) return;
    pickup = start;
    end = finish;
    notifyListeners();
  }

  void selectMethod(String value) {
    if (preparing) return;
    method = value;
    notifyListeners();
  }

  Future<({PaymentDraft draft, String method, String phone})?> prepare() async {
    if (!canPrepare) return null;
    if (draft == null && !pickup.isAfter(DateTime.now())) {
      throw const FormatException('Select a future pickup time.');
    }
    preparing = true;
    notifyListeners();
    try {
      final profile = await auth.profile().first;
      if (_disposed) return null;
      draft ??= await bookings.draft(vehicleId, pickup, end, method);
      if (_disposed) return null;
      return (draft: draft!, method: method, phone: profile.phone);
    } finally {
      preparing = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    account?.removeListener(reload);
    _disposed = true;
    super.dispose();
  }
}
