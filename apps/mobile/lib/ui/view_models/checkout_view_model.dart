import 'package:flutter/foundation.dart';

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
  }

  void reload() {
    vehicle = vehicles.detail(vehicleId);
    notifyListeners();
  }

  void changeDates(DateTime start, DateTime finish) {
    if (preparing || draft != null) return;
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
    if (preparing) return null;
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
