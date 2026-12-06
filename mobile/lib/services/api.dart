import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/transit.dart';

class ApiFailure implements Exception {
  const ApiFailure(
    this.message, {
    this.status,
    this.code,
    this.offline = false,
  });
  final String message;
  final int? status;
  final String? code;
  final bool offline;
  @override
  String toString() => message;
}

class TransitApi {
  TransitApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://10.0.2.2:8787/api',
          );
  final http.Client _client;
  final String baseUrl;
  final _uptime = Stopwatch()..start();
  late final _cloud = Uri.parse(baseUrl).scheme == 'https';
  Duration? _cloudReadyAt;
  Future<void>? _cloudWarmup;
  String? token;
  Future<void> Function()? onUnauthorized;

  Future<void> _ensureCloudReady() async {
    if (!_cloud) return;
    final readyAt = _cloudReadyAt;
    if (readyAt != null &&
        _uptime.elapsed - readyAt < const Duration(minutes: 14)) {
      return;
    }
    final pending = _cloudWarmup ??= _waitForHealth();
    try {
      await pending;
    } finally {
      if (identical(_cloudWarmup, pending)) _cloudWarmup = null;
    }
  }

  Future<void> _waitForHealth() async {
    final deadline = _uptime.elapsed + const Duration(seconds: 75);
    while (_uptime.elapsed < deadline) {
      try {
        final remaining = deadline - _uptime.elapsed;
        final response = await _client
            .get(
              Uri.parse('$baseUrl/health'),
              headers: {'Accept': 'application/json'},
            )
            .timeout(
              remaining < const Duration(seconds: 12)
                  ? remaining
                  : const Duration(seconds: 12),
            );
        if (response.statusCode == 200) {
          if (jsonDecode(response.body) case {'status': 'ready'}) {
            _cloudReadyAt = _uptime.elapsed;
            return;
          }
        }
      } on TimeoutException {
        // The first request can wait for the hosted service or database.
      } on FormatException {
        // During startup the hosting proxy can return an HTML loading page.
      } on SocketException {
        throw _offlineFailure;
      } on http.ClientException {
        throw _offlineFailure;
      }
      final remaining = deadline - _uptime.elapsed;
      if (remaining > Duration.zero) {
        await Future<void>.delayed(
          remaining < const Duration(seconds: 2)
              ? remaining
              : const Duration(seconds: 2),
        );
      }
    }
    throw const ApiFailure(
      'MetroMate is still starting. Wait a moment and try again.',
      offline: true,
    );
  }

  static const _offlineFailure = ApiFailure(
    'MetroMate could not connect. Check your connection and try again.',
    offline: true,
  );

  Future<Json> request(
    String method,
    String path, {
    Json? body,
    bool protected = true,
  }) async {
    await _ensureCloudReady();
    final usedToken = token;
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (protected && usedToken != null) 'Authorization': 'Bearer $usedToken',
    };
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      if (_cloud) _cloudReadyAt = null;
      throw const ApiFailure(
        'The server is taking too long. Try again.',
        offline: true,
      );
    } on SocketException {
      _cloudReadyAt = null;
      throw _offlineFailure;
    } on http.ClientException {
      _cloudReadyAt = null;
      throw _offlineFailure;
    }
    if (_cloud && response.statusCode >= 500) _cloudReadyAt = null;
    if (response.statusCode == 204) return {};
    Json payload;
    try {
      payload = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    } on FormatException {
      throw const ApiFailure(
        'The server returned an unreadable response. Try again.',
      );
    } on TypeError {
      throw const ApiFailure(
        'The server returned an unexpected response. Try again.',
      );
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return payload;
    final error = payload['error'] as Json?;
    if (response.statusCode == 401 && protected && usedToken == token) {
      await onUnauthorized?.call();
    }
    throw ApiFailure(
      error?['message'] as String? ??
          'MetroMate could not complete this request.',
      status: response.statusCode,
      code: error?['code'] as String?,
    );
  }

  Future<List<Stop>> stops() async =>
      records((await request('GET', '/stops'))['stops'])
          .map(Stop.fromJson)
          .toList();
}
