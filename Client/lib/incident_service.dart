import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:client/incident.dart';
import 'package:http/http.dart' as http;

class IncidentService {
  static String get baseUrl =>
      Platform.isAndroid ? 'http://10.0.2.2:5000' : 'http://127.0.0.1:5000';

  static const Duration timeout = Duration(seconds: 5);
  static const Map<String, String> jsonHeaders = {
    'Content-Type': 'application/json',
  };

  Incident parseIncident(dynamic item) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Invalid incident format');
    }
    try {
      return Incident.fromJson(item);
    } on TypeError {
      throw const FormatException('Invalid incident fields');
    }
  }

  void checkResponse(http.Response response, int expectedStatus) {
    if (response.statusCode == expectedStatus) return;

    String message = 'HTTP error: ${response.statusCode}';
    try {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic> && data['error'] is String) {
        message = data['error'] as String;
      }
    } catch (_) {}

    throw HttpStatusException(response.statusCode, message);
  }

  Future<List<Incident>> getIncidents([
    String? status,
    String? priority,
    String? category,
  ]) async {
    final query = <String, String>{};
    if (status != null) query['status'] = status;
    if (priority != null) query['priority'] = priority;
    if (category != null) query['category'] = category;

    final uri = Uri.parse('$baseUrl/incidents').replace(
      queryParameters: query.isEmpty ? null : query,
    );

    final response = await http.get(uri).timeout(timeout);
    checkResponse(response, 200);

    final data = jsonDecode(response.body);
    if (data is! List) {
      throw const FormatException('A list of incidents was expected');
    }

    return data.map(parseIncident).toList();
  }

  Future<Incident> getIncident(int id) async {
    final response = await http
        .get(Uri.parse('$baseUrl/incidents/$id'))
        .timeout(timeout);

    checkResponse(response, 200);
    return parseIncident(jsonDecode(response.body));
  }

  Future<void> createIncident(
    String title,
    String description,
    String category,
    String priority,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/incidents'),
          headers: jsonHeaders,
          body: jsonEncode({
            'title': title,
            'description': description,
            'category': category,
            'priority': priority,
          }),
        )
        .timeout(timeout);

    checkResponse(response, 201);
  }

  Future<void> replaceIncident(
    int id,
    String title,
    String description,
    String category,
    String priority,
  ) async {
    final response = await http
        .put(
          Uri.parse('$baseUrl/incidents/$id'),
          headers: jsonHeaders,
          body: jsonEncode({
            'title': title,
            'description': description,
            'category': category,
            'priority': priority,
          }),
        )
        .timeout(timeout);

    checkResponse(response, 200);
  }

  Future<void> patchIncident(int id, Map<String, dynamic> fields) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/incidents/$id'),
          headers: jsonHeaders,
          body: jsonEncode(fields),
        )
        .timeout(timeout);

    checkResponse(response, 200);
  }

  Future<void> deleteIncident(int id) async {
    final response = await http
        .delete(Uri.parse('$baseUrl/incidents/$id'))
        .timeout(timeout);

    checkResponse(response, 204);
  }
}

class HttpStatusException implements Exception {
  final int statusCode;
  final String message;

  HttpStatusException(this.statusCode, this.message);

  @override
  String toString() => 'HTTP error $statusCode: $message';
}

String getErrorMessage(Object error) {
  if (error is TimeoutException) {
    return 'Waiting time exceeded.';
  }
  if (error is SocketException) {
    return 'Unable to connect to the server.';
  }
  if (error is http.ClientException) {
    return 'HTTP communication error.';
  }
  if (error is FormatException) {
    return 'Invalid JSON response.';
  }
  if (error is HttpStatusException) {
    return error.message;
  }
  return 'Unexpected error: $error';
}
