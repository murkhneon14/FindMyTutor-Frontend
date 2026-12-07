import 'dart:async';
import 'dart:convert';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api.dart';
import 'banner_service.dart';
import 'location_service.dart';

/// App-wide cache for data that several screens need.
///
/// * GET responses are kept in memory for a short time and requests that are
///   already running are shared, so `/me` is fetched once instead of once per
///   screen.
/// * The last profile and banners are also saved on the phone so screens can
///   show them instantly on the next launch while fresh data loads
///   (stale-while-revalidate).
/// * [preload] is called from the splash screen to warm everything up.
class AppCache {
  AppCache._();
  static final AppCache instance = AppCache._();

  static const String _mePrefsKey = 'app_cache_me_body';
  static const String _bannersPrefsKey = 'app_cache_banners';
  static const Duration defaultMaxAge = Duration(minutes: 2);

  final Map<String, _CachedResponse> _responses = {};
  final Map<String, Future<http.Response>> _inFlight = {};

  /// Last banners shown, available synchronously once [loadSaved] has run.
  List<Map<String, dynamic>> banners = const [];

  /// Last `/me` response body, available synchronously once [loadSaved] has run.
  Map<String, dynamic>? savedMe;

  bool _savedLoaded = false;

  String _key(String url, String? token) => '$url|${token ?? ''}';

  /// GET [url], reusing a recent successful response or a running request.
  ///
  /// Set [force] to skip the memory cache (for example after the user edited
  /// their profile). Set [consume] to drop the cached copy after it is used
  /// once, for data that the caller will change and save itself.
  Future<http.Response> get(
    String url, {
    String? token,
    Duration maxAge = defaultMaxAge,
    Duration timeout = const Duration(seconds: 10),
    bool force = false,
    bool consume = false,
  }) async {
    final key = _key(url, token);
    if (!force) {
      final cached = _responses[key];
      if (cached != null &&
          DateTime.now().difference(cached.at) < maxAge) {
        if (consume) _responses.remove(key);
        return cached.response;
      }
      final running = _inFlight[key];
      if (running != null) {
        final response = await running;
        if (consume) _responses.remove(key);
        return response;
      }
    }

    final future = http
        .get(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
        )
        .timeout(timeout);
    _inFlight[key] = future;
    try {
      final response = await future;
      if (response.statusCode == 200 && !consume) {
        _responses[key] = _CachedResponse(response, DateTime.now());
      } else {
        _responses.remove(key);
      }
      return response;
    } finally {
      if (identical(_inFlight[key], future)) _inFlight.remove(key);
    }
  }

  /// Fetch `/me` (shared by splash, Explore, Spaces and Account) and save the
  /// body on the phone for instant display next time.
  Future<http.Response> getMe(
    String token, {
    bool force = false,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final response = await get(
      ApiConfig.me,
      token: token,
      force: force,
      timeout: timeout,
    );
    if (response.statusCode == 200) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          savedMe = decoded;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_mePrefsKey, response.body);
        }
      } catch (_) {}
    }
    return response;
  }

  /// Read the profile and banners saved during the previous launch.
  Future<void> loadSaved() async {
    if (_savedLoaded) return;
    _savedLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final meRaw = prefs.getString(_mePrefsKey);
      if (meRaw != null && savedMe == null) {
        final decoded = jsonDecode(meRaw);
        if (decoded is Map<String, dynamic>) savedMe = decoded;
      }
      final bannersRaw = prefs.getString(_bannersPrefsKey);
      if (bannersRaw != null && banners.isEmpty) {
        final decoded = jsonDecode(bannersRaw);
        if (decoded is List) {
          banners = decoded
              .whereType<Map>()
              .map((b) => Map<String, dynamic>.from(b))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('AppCache: could not read saved data: $e');
    }
  }

  Future<List<Map<String, dynamic>>>? _bannersInFlight;
  String? _bannersInFlightKey;

  /// Fetch banners, sharing a request that is already running for the same
  /// place, and save the result for the next launch.
  Future<List<Map<String, dynamic>>> fetchBanners({
    double? latitude,
    double? longitude,
    String? state,
  }) async {
    final key = state ??
        '${latitude?.toStringAsFixed(2)},${longitude?.toStringAsFixed(2)}';
    if (_bannersInFlight != null && _bannersInFlightKey == key) {
      return _bannersInFlight!;
    }
    final future = BannerService.getNearbyBanners(
      latitude: latitude,
      longitude: longitude,
      state: state,
    );
    _bannersInFlight = future;
    _bannersInFlightKey = key;
    try {
      final result = await future;
      if (result.isNotEmpty) {
        banners = result;
        _warmImages(result);
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_bannersPrefsKey, jsonEncode(result));
        } catch (_) {}
      }
      return result;
    } finally {
      if (identical(_bannersInFlight, future)) {
        _bannersInFlight = null;
        _bannersInFlightKey = null;
      }
    }
  }

  /// Download banner images into the disk cache used by CachedNetworkImage.
  void _warmImages(List<Map<String, dynamic>> items) {
    for (final b in items) {
      final url = b['imageUrl']?.toString() ?? '';
      if (url.startsWith('http')) {
        unawaited(
          DefaultCacheManager().downloadFile(url).then(
            (_) {},
            onError: (Object e) =>
                debugPrint('AppCache: could not cache banner image: $e'),
          ),
        );
      }
    }
  }

  /// Warm up everything the main tabs need. Safe to call more than once and
  /// never throws. The splash screen waits for it with a short time limit.
  Future<void> preload(String? token) async {
    await loadSaved();
    final tasks = <Future<void>>[
      _preloadLocationAndBanners(),
      _quiet(get('${ApiConfig.spacesPublic}?page=1&limit=30')),
    ];
    if (token != null && token.isNotEmpty) {
      tasks.add(_quiet(getMe(token)));
      // Spaces reads this once with `consume: true`, which drops the copy so
      // later loads always see the user's latest saved Space.
      tasks.add(_quiet(get(ApiConfig.spacesMe, token: token)));
    }
    await Future.wait(tasks);
  }

  Future<void> _preloadLocationAndBanners() async {
    try {
      // Only use location if permission was already given; never show the
      // permission prompt on the splash screen.
      if (!await LocationService.hasLocationPermission()) return;
      final position = await LocationService.getCurrentLocation();
      if (position == null) return;
      await fetchBanners(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (e) {
      debugPrint('AppCache: banner preload failed: $e');
    }
  }

  Future<void> _quiet(Future<Object?> future) async {
    try {
      await future;
    } catch (e) {
      debugPrint('AppCache: preload request failed: $e');
    }
  }

  /// Forget everything (call on sign out).
  void clear() {
    _responses.clear();
    _inFlight.clear();
    banners = const [];
    savedMe = null;
    _savedLoaded = false;
  }
}

class _CachedResponse {
  _CachedResponse(this.response, this.at);
  final http.Response response;
  final DateTime at;
}
