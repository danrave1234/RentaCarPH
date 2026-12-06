import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cache/query_cache.dart';
import '../../core/config/cebu_time.dart';
import '../../core/config/supabase_config.dart';
import '../../data/models/vehicle_model.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/services/local_notification_service.dart';

class SessionViewModel extends ChangeNotifier {
  final SupabaseClient client;
  final LocalNotificationService alerts;
  final RenterSessionStorage? sessionStorage;
  late final StreamSubscription<AuthState> _auth;
  Future<void> _backgroundSync = Future.value();
  String? _backgroundToken;
  bool _foreground = false;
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
    this.sessionStorage,
  }) {
    userId = client.auth.currentUser?.id;
    alerts.bind(userId);
    _syncBackground(userId == null ? null : client.auth.currentSession);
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
        if (state.event == AuthChangeEvent.signedOut ||
            state.event == AuthChangeEvent.signedIn ||
            state.event == AuthChangeEvent.initialSession ||
            state.event == AuthChangeEvent.tokenRefreshed ||
            state.event == AuthChangeEvent.passwordRecovery) {
          _syncBackground(state.session);
        }
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('Session update: $error');
      },
    );
  }

  void _syncBackground(Session? session) {
    final token = session?.accessToken;
    if (token != null && token == _backgroundToken) return;
    _backgroundToken = token;
    _backgroundSync = _backgroundSync
        .then((_) async {
          if (session == null) {
            await alerts.clearBackgroundCredentials();
            return;
          }
          final uid = session.user.id;
          final scheduled = await alerts.syncBackgroundCredentials(
            supabaseUrl: SupabaseConfig.url,
            anonKey: SupabaseConfig.anonKey,
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
            userId: uid,
          );
          if (scheduled && userId == uid) {
            unawaited(_registerBackgroundDevice(uid));
          }
        })
        .catchError((Object error) {
          debugPrint(
            'Background notification setup unavailable: ${error.runtimeType}',
          );
        });
  }

  Future<void> _registerBackgroundDevice(String uid) async {
    try {
      await client.from('push_subscriptions').upsert({
        'user_id': uid,
        'platform': 'android_bg',
        'endpoint': 'android-bg:$uid',
      }, onConflict: 'user_id,endpoint');
    } catch (error) {
      debugPrint(
        'Background device registration unavailable: ${error.runtimeType}',
      );
    }
  }

  Future<void> resumeNotifications() async {
    if (!RenterSessionStorage.usesAndroidBackgroundSync || _foreground) return;
    _foreground = true;
    try {
      final session = client.auth.currentSession;
      if (session != null) {
        final rotated = await RenterSessionStorage.rotatedSession(session);
        if (!_foreground || client.auth.currentSession != session) return;
        if (rotated != null) {
          if (rotated.isExpired) {
            await client.auth.refreshSession(rotated.refreshToken);
          } else {
            await client.auth.recoverSession(jsonEncode(rotated.toJson()));
            if (client.auth.currentSession?.accessToken ==
                rotated.accessToken) {
              await sessionStorage?.persistSession(
                jsonEncode(rotated.toJson()),
              );
              if (client.auth.currentSession?.accessToken !=
                  rotated.accessToken) {
                return;
              }
              await client.realtime.setAuth(rotated.accessToken);
              _syncBackground(rotated);
            }
          }
        }
      }
    } catch (error) {
      debugPrint(
        'Background session recovery unavailable: ${error.runtimeType}',
      );
    } finally {
      if (_foreground) alerts.resume();
    }
  }

  void pauseNotifications() {
    _foreground = false;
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
    pauseNotifications();
    _auth.cancel();
    alerts.bind(null);
    super.dispose();
  }
}

class BrowseViewModel extends ChangeNotifier {
  final VehicleRepository repository;
  late DateTime pickup, end;
  bool filterByDates = true, savedOnly = false;
  String? category;
  String text = '';
  SearchFilters filters = anyFilters;
  late Future<List<Vehicle>> results;
  Timer? _typing;

  final AccountViewModel? account;
  String get queryKey => repository.searchKey(
    filterByDates ? pickup : null,
    filterByDates ? end : null,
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
      filterByDates ? pickup : null,
      filterByDates ? end : null,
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
    filterByDates = true;
    reload();
  }

  void setFilterByDates(bool value) {
    if (filterByDates == value) return;
    filterByDates = value;
    reload();
  }

  void setSavedOnly(bool value) {
    savedOnly = value;
    notifyListeners();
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
