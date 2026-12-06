import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transit.dart';
import '../repositories/journey_cache.dart';
import '../services/api.dart';

class TransitSession extends ChangeNotifier {
  TransitSession({
    TransitApi? api,
    FlutterSecureStorage? secure,
  }) : api = api ?? TransitApi(),
       secure = secure ?? const FlutterSecureStorage() {
    this.api.onUnauthorized = () => clear(expired: true);
  }

  final TransitApi api;
  final FlutterSecureStorage secure;
  late final preferences = SharedPreferencesAsync();
  final cache = JourneyCache();
  Json? user;
  bool loading = true;
  bool onboarded = false;
  bool offline = false;
  bool expired = false;
  bool authBusy = false;
  String? startupError;
  int get owner => user!['id'] as int;
  String? get role => user?['role'] as String?;
  String get displayName => user?['name'] as String? ?? '';
  String routePreference = 'fastest';

  Future<void> restore() async {
    loading = true;
    startupError = null;
    notifyListeners();
    try {
      onboarded = await preferences.getBool('onboarded') ?? false;
      final saved = await secure.read(key: 'account');
      if (saved == null) return;
      final account = jsonDecode(saved) as Json;
      final token = account['token'] as String;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      ) as Json;
      if ((payload['exp'] as int) * 1000 <=
          DateTime.now().millisecondsSinceEpoch) {
        await clear(expired: true);
        return;
      }
      api.token = token;
      try {
        user = await api.request('GET', '/me');
        offline = false;
      } on ApiFailure catch (error) {
        if (error.status == 401) return;
        if (error.offline && (account['user'] as Json)['role'] == 'passenger') {
          user = account['user'] as Json;
          offline = true;
        } else {
          startupError = error.message;
        }
      }
      if (user != null) {
        routePreference =
            (await preferences.getString('routePreference.$owner')) ??
            'fastest';
      }
    } catch (_) {
      startupError = 'MetroMate could not restore the local session. Try again or sign in.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> finishOnboarding() async {
    await preferences.setBool('onboarded', true);
    onboarded = true;
    notifyListeners();
  }

  Future<void> authenticate(String endpoint, Json body) async {
    if (authBusy) return;
    authBusy = true;
    try {
      final response = await api.request(
        'POST',
        '/auth/$endpoint',
        body: body,
        protected: false,
      );
      final account = response['user'] as Json;
      final storedPreference = await preferences.getString(
        'routePreference.${account['id']}',
      );
      await secure.write(key: 'account', value: jsonEncode(response));
      api.token = response['token'] as String;
      user = account;
      offline = false;
      expired = false;
      onboarded = true;
      routePreference = storedPreference ?? 'fastest';
      notifyListeners();
    } finally {
      authBusy = false;
    }
  }

  Future<void> storePreference(String value) async {
    routePreference = value;
    await preferences.setString('routePreference.$owner', value);
  }

  Future<void> logout() async {
    await api.request('POST', '/auth/logout');
    await clear();
  }

  Future<void> clear({bool expired = false}) async {
    api.token = null;
    user = null;
    this.expired = expired;
    offline = false;
    startupError = null;
    try {
      await secure.delete(key: 'account');
    } finally {
      notifyListeners();
    }
  }
}
