import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cache/query_cache.dart';
import '../../core/config/cebu_time.dart';
import '../../data/models/vehicle_model.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/services/local_notification_service.dart';

class SessionViewModel extends ChangeNotifier {
  final SupabaseClient client;
  final LocalNotificationService alerts;
  late final StreamSubscription<AuthState> _auth;
  bool recovering = false;
  String? userId;
  static const onboardingKey = 'rentacarph.onboarded_v1';
  final QueryCache cache;
  bool hasSeenOnboarding;
  SessionViewModel(
    this.client,
    this.alerts,
    this.cache, {
    required this.hasSeenOnboarding,
  }) {
    userId = client.auth.currentUser?.id;
    alerts.bind(userId);
    _auth = client.auth.onAuthStateChange.listen(
      (state) {
        final id = state.session?.user.id;
        if (state.event == AuthChangeEvent.passwordRecovery) recovering = true;
        if (id == null) recovering = false;
        if (userId != id || state.event == AuthChangeEvent.signedOut) {
          cache.clear();
        }
        userId = id;
        alerts.bind(id);
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('Session update: $error');
      },
    );
  }
  Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(onboardingKey, true)) {
      throw const FormatException(
        'Could not save your introduction preference. Try again.',
      );
    }
    hasSeenOnboarding = true;
    notifyListeners();
  }

  void recovered() {
    recovering = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.cancel();
    alerts.bind(null);
    super.dispose();
  }
}

class BrowseViewModel extends ChangeNotifier {
  final VehicleRepository repository;
  late DateTime pickup, end;
  String? category;
  String text = '';
  SearchFilters filters = anyFilters;
  late Future<List<Vehicle>> results;
  Timer? _typing;

  final AccountViewModel? account;
  String get queryKey => repository.searchKey(
    pickup,
    end,
    category: category,
    text: text,
    filters: filters,
  );
  List<Vehicle>? get cachedResults =>
      repository.cache.peek<List<Vehicle>>(queryKey);

  BrowseViewModel(this.repository, [this.account]) {
    account?.addListener(reload);
    final tomorrow = cebuWallClock(DateTime.now()).add(const Duration(days: 1));
    pickup = cebuInstant(tomorrow.year, tomorrow.month, tomorrow.day, 9);
    end = pickup.add(const Duration(days: 1));
    results = _search();
  }
  Future<List<Vehicle>> _search() {
    final future = repository.search(
      pickup,
      end,
      category: category,
      text: text,
      filters: filters,
    );
    // The home screen can set dates before the Browse tab mounts its builder.
    future.ignore();
    return future;
  }

  void reload() {
    _typing?.cancel();
    results = _search();
    notifyListeners();
  }

  void dates(DateTime start, DateTime finish) {
    pickup = start;
    end = finish;
    reload();
  }

  void select(String? value) {
    category = value;
    reload();
  }

  void apply(SearchFilters value) {
    filters = value;
    reload();
  }

  void search(String value) {
    text = value;
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 320), reload);
  }

  @override
  void dispose() {
    account?.removeListener(reload);
    _typing?.cancel();
    super.dispose();
  }
}

// A single revision refreshes retained tabs after a write or Android resume,
// including tables for which the server has not enabled realtime publication.
class AccountViewModel extends ChangeNotifier {
  int revision = 0;
  void refresh() {
    revision++;
    notifyListeners();
  }
}
