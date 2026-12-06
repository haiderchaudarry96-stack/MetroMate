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
  String? token;
  Future<void> Function()? onUnauthorized;

  Future<Json> request(
    String method,
    String path, {
    Json? body,
    bool protected = true,
  }) async {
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
      throw const ApiFailure('The server is taking too long. Try again.');
    } on SocketException {
      throw const ApiFailure(
        'MetroMate could not connect. Check your connection and try again.',
        offline: true,
      );
    } on http.ClientException {
      throw const ApiFailure(
        'MetroMate could not connect. Check your connection and try again.',
        offline: true,
      );
    }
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
