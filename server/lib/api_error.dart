import 'dart:convert';
import 'package:shelf/shelf.dart';

class ApiError implements Exception {
  const ApiError(this.status, this.message);
  final int status;
  final String message;
}

String requiredText(
  Map<String, dynamic> data,
  String key,
  String label,
  int max,
) {
  final value = data[key];
  if (value is! String || value.trim().isEmpty || value.trim().length > max) {
    throw ApiError(400, '$label fehlt oder ist zu lang.');
  }
  return value.trim();
}

Future<Map<String, dynamic>> readJson(
  Request request, {
  int limit = 32768,
}) async {
  if (request.headers['content-type']?.split(';').first.trim().toLowerCase() !=
      'application/json') {
    throw const ApiError(415, 'Bitte JSON als Inhaltstyp verwenden.');
  }
  final bytes = <int>[];
  var tooLarge = false;
  await for (final chunk in request.read()) {
    if (!tooLarge && bytes.length + chunk.length > limit) {
      tooLarge = true;
    }
    if (!tooLarge) {
      bytes.addAll(chunk);
    }
  }
  if (tooLarge) {
    throw const ApiError(413, 'Die Anfrage ist zu groß.');
  }
  final data = jsonDecode(utf8.decode(bytes));
  if (data is! Map<String, dynamic>) {
    throw const ApiError(400, 'Die Anfrage muss ein JSON-Objekt enthalten.');
  }
  return data;
}
