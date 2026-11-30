import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fundbuero_shared/fund_item.dart';
import 'package:fundbuero_shared/chat_message.dart';
import 'package:fundbuero_shared/ownership_claim.dart';
import 'package:fundbuero_shared/user_account.dart';
import 'package:http/http.dart' as http;

/// Die drei sich gegenseitig ausschließenden Listenansichten der API.
enum ItemView {
  open('/api/items'),
  archive('/api/items?view=archive'),
  mine('/api/items?view=mine');

  const ItemView(this.path);
  final String path;
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class FundbueroApi {
  FundbueroApi({http.Client? client, String? baseUrl, this.session})
    : _client = client ?? http.Client(),
      baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://127.0.0.1:8082',
          );

  final http.Client _client;
  final String baseUrl;
  AuthSession? session;
  void Function()? onSessionChanged;

  void _setSession(AuthSession? value) {
    session = value;
    onSessionChanged?.call();
  }

  Future<bool> needsSetup() async =>
      (await _send('GET', '/api/auth/status'))['needsSetup'] as bool;

  Future<void> signIn(String username, String password) async {
    _setSession(
      AuthSession.fromJson(
        await _send('POST', '/api/auth/login', {
          'username': username,
          'password': password,
        }),
      ),
    );
  }

  Future<void> setup(String username, String name, String password) async {
    _setSession(
      AuthSession.fromJson(
        await _send('POST', '/api/auth/setup', {
          'username': username,
          'displayName': name,
          'password': password,
        }),
      ),
    );
  }

  Future<void> logout() async {
    try {
      await _send('POST', '/api/auth/logout');
    } on ApiException {
      // Local sign-out still succeeds if the server is unreachable.
    } finally {
      _setSession(null);
    }
  }

  Future<void> changePassword(String current, String next) async {
    _setSession(
      AuthSession.fromJson(
        await _send('POST', '/api/auth/password', {
          'currentPassword': current,
          'newPassword': next,
        }),
      ),
    );
  }

  Future<List<FundItem>> listItems({ItemView view = ItemView.open}) async =>
      (await _send('GET', view.path) as List)
          .map((item) => FundItem.fromJson(item as Map<String, dynamic>))
          .toList();

  Future<FundItem> addItem({
    required String title,
    required String description,
    required String location,
    required DateTime foundOn,
    required ItemCategory category,
    required Uint8List photoBytes,
  }) async => FundItem.fromJson(
    await _send('POST', '/api/items', {
      'title': title,
      'description': description,
      'location': location,
      'foundOn': dateOnly(foundOn),
      'category': category.name,
      'photoBase64': base64Encode(photoBytes),
    }),
  );

  Future<FundItem> updateItem(
    int id, {
    required String title,
    required String description,
    required String location,
    required DateTime foundOn,
    required ItemCategory category,
    Uint8List? photoBytes,
  }) async => FundItem.fromJson(
    await _send('PATCH', '/api/items/$id', {
      'title': title,
      'description': description,
      'location': location,
      'foundOn': dateOnly(foundOn),
      'category': category.name,
      if (photoBytes != null) 'photoBase64': base64Encode(photoBytes),
    }),
  );

  Future<void> markReturned(int id) async {
    await _send('POST', '/api/items/$id/return');
  }

  String photoUrl(int id) => '$baseUrl/api/items/$id/photo';

  Future<OwnershipClaim> createClaim(int itemId, String message) async =>
      OwnershipClaim.fromJson(
        await _send('POST', '/api/items/$itemId/claims', {'message': message}),
      );

  Future<List<OwnershipClaim>> listClaims({bool received = false}) async =>
      (await _send('GET', '/api/claims?view=${received ? 'received' : 'sent'}')
              as List)
          .map(
            (claim) => OwnershipClaim.fromJson(claim as Map<String, dynamic>),
          )
          .toList();

  Future<OwnershipClaim> reviewClaim(
    int id,
    ClaimStatus status,
    String reply,
  ) async => OwnershipClaim.fromJson(
    await _send('PATCH', '/api/claims/$id', {
      'status': status.name,
      'reply': reply,
    }),
  );

  Future<List<ChatMessage>> listMessages(int claimId, {int after = 0}) async =>
      (await _send('GET', '/api/claims/$claimId/messages?after=$after') as List)
          .map(
            (message) => ChatMessage.fromJson(message as Map<String, dynamic>),
          )
          .toList();

  Future<ChatMessage> sendMessage(int claimId, String text) async =>
      ChatMessage.fromJson(
        await _send('POST', '/api/claims/$claimId/messages', {'text': text}),
      );

  Future<void> deleteItem(int id) async {
    await _send('DELETE', '/api/items/$id');
  }

  Future<void> resetItem(int id) async {
    await _send('POST', '/api/items/$id/reset');
  }

  Map<String, String> get photoHeaders => {
    if (session != null) 'authorization': 'Bearer ${session!.token}',
  };

  Future<List<UserAccount>> listUsers() async =>
      (await _send('GET', '/api/admin/users') as List)
          .map((user) => UserAccount.fromJson(user as Map<String, dynamic>))
          .toList();

  Future<UserAccount> createUser({
    required String username,
    required String displayName,
    required String password,
    required UserRole role,
  }) async => UserAccount.fromJson(
    await _send('POST', '/api/admin/users', {
      'username': username,
      'displayName': displayName,
      'password': password,
      'role': role.name,
    }),
  );

  Future<UserAccount> updateUser({
    required int id,
    required String displayName,
    required UserRole role,
    required bool isActive,
    String? password,
  }) async {
    final user = UserAccount.fromJson(
      await _send('PATCH', '/api/admin/users/$id', {
        'displayName': displayName,
        'role': role.name,
        'isActive': isActive,
        'password': ?password,
      }),
    );
    final current = session;
    if (current != null && current.user.id == user.id) {
      _setSession(
        AuthSession(
          token: current.token,
          user: user,
          expiresAt: current.expiresAt,
        ),
      );
    }
    return user;
  }

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final token = session?.token;
    try {
      final request = http.Request(method, Uri.parse(baseUrl + path));
      if (token != null) request.headers['authorization'] = 'Bearer $token';
      if (body != null) {
        request.headers['content-type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 204) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400) {
        if (response.statusCode == 401 &&
            token != null &&
            session?.token == token) {
          _setSession(null);
        }
        throw ApiException(
          data is Map && data['error'] is String
              ? data['error'] as String
              : 'Die Anfrage ist fehlgeschlagen.',
          statusCode: response.statusCode,
        );
      }
      return data;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Der Server antwortet nicht. Bitte erneut versuchen.',
      );
    } on FormatException {
      throw const ApiException(
        'Die Serverantwort konnte nicht gelesen werden.',
      );
    } on http.ClientException {
      throw ApiException(
        'Keine Verbindung zum Server unter $baseUrl. Ist das Backend gestartet?',
      );
    }
  }

  void close() => _client.close();
}
