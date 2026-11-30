import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart' as crypto;
import 'package:fundbuero_shared/user_account.dart';
import 'package:shelf/shelf.dart';
import 'account_store.dart';
import 'api_error.dart';
import 'password_hasher.dart';

class AuthService {
  AuthService(this.store, {PasswordHasher? hasher, DateTime Function()? clock})
    : hasher = hasher ?? const PasswordHasher(),
      _now = clock ?? DateTime.now;
  final AccountStore store;
  final PasswordHasher hasher;
  final DateTime Function() _now;
  final Map<String, List<DateTime>> _attempts = {};

  static const _maxPasswordLength = 128;
  static const _attemptWindow = Duration(minutes: 1);
  static const _maxAttemptsPerWindow = 20;
  static const _sessionLifetime = Duration(hours: 12);
  static const _tokenBytes = 32;
  static const _bearerPrefix = 'Bearer ';

  void _throttle(Request request, String action) {
    final info =
        request.context['shelf.io.connection_info'] as HttpConnectionInfo?;
    final key = '$action:${info?.remoteAddress.address ?? 'local'}';
    final now = _now();
    final attempts = _attempts.putIfAbsent(key, () => []);
    attempts.removeWhere((time) => now.difference(time) >= _attemptWindow);
    if (attempts.length >= _maxAttemptsPerWindow) {
      throw const ApiError(
        429,
        'Zu viele Versuche. Bitte in einer Minute erneut versuchen.',
      );
    }
    attempts.add(now);
  }

  String _username(Map<String, dynamic> data) {
    final value = requiredText(
      data,
      'username',
      'Benutzername',
      40,
    ).toLowerCase();
    if (!RegExp(r'^[a-z0-9._-]{3,40}$').hasMatch(value)) {
      throw const ApiError(
        400,
        'Der Benutzername benötigt 3 bis 40 Zeichen: Buchstaben, Zahlen, Punkt, Bindestrich oder Unterstrich.',
      );
    }
    return value;
  }

  String _password(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! String ||
        value.length < minPasswordLength ||
        value.length > _maxPasswordLength ||
        value.trim().isEmpty) {
      throw ApiError(
        400,
        'Das Passwort muss $minPasswordLength bis $_maxPasswordLength Zeichen lang sein.',
      );
    }
    return value;
  }

  UserRole _role(Object? value) {
    for (final role in UserRole.values) {
      if (role.name == value) return role;
    }
    throw const ApiError(400, 'Ungültige Rolle.');
  }

  String _token(Request request) {
    final authorization = request.headers['authorization'];
    if (authorization == null || !authorization.startsWith(_bearerPrefix)) {
      throw const ApiError(401, 'Bitte anmelden.');
    }
    return authorization.substring(_bearerPrefix.length);
  }

  String _digest(String token) =>
      crypto.sha256.convert(utf8.encode(token)).toString();

  UserAccount requireUser(Request request, {bool admin = false}) {
    final user = store.sessionUser(_digest(_token(request)), _now());
    if (user == null) {
      throw const ApiError(
        401,
        'Die Sitzung ist abgelaufen. Bitte erneut anmelden.',
      );
    }
    if (admin && !user.isAdmin) {
      throw const ApiError(
        403,
        'Für diese Aktion sind Admin-Rechte erforderlich.',
      );
    }
    return user;
  }

  AuthSession _session(UserAccount user) {
    final token = base64UrlEncode(secureBytes(_tokenBytes)).replaceAll('=', '');
    final now = _now();
    final expiresAt = now.add(_sessionLifetime);
    store.saveSession(_digest(token), user.id, expiresAt, now);
    return AuthSession(token: token, user: user, expiresAt: expiresAt.toUtc());
  }

  Future<AuthSession> setup(Request request, Map<String, dynamic> data) async {
    _throttle(request, 'setup');
    if (!store.needsSetup) {
      throw const ApiError(
        409,
        'Das Admin-Konto wurde bereits eingerichtet. Bitte anmelden.',
      );
    }
    final username = _username(data);
    final displayName = requiredText(data, 'displayName', 'Name', 80);
    final password = _password(data, 'password');
    final hash = await hasher.hash(password);
    final user = store.create(
      username: username,
      displayName: displayName,
      passwordHash: hash,
      role: UserRole.admin,
      firstAdmin: true,
    );
    return _session(user);
  }

  Future<AuthSession> login(Request request, Map<String, dynamic> data) async {
    _throttle(request, 'login');
    final username = _username(data);
    final password = data['password'];
    if (password is! String ||
        password.isEmpty ||
        password.length > _maxPasswordLength) {
      throw const ApiError(400, 'Bitte Benutzername und Passwort angeben.');
    }
    final credentials = store.credentials(username);
    final correct = await hasher.verify(password, credentials?.passwordHash);
    // Re-read after hashing so a concurrently deactivated account cannot log in.
    final current = store.credentials(username);
    if (!correct ||
        current == null ||
        !current.user.isActive ||
        current.passwordHash != credentials?.passwordHash) {
      throw const ApiError(401, 'Benutzername oder Passwort ist falsch.');
    }
    return _session(current.user);
  }

  void logout(Request request) => store.deleteSession(_digest(_token(request)));

  Future<UserAccount> createUser(
    Request request,
    Map<String, dynamic> data,
  ) async {
    requireUser(request, admin: true);
    final username = _username(data);
    final displayName = requiredText(data, 'displayName', 'Name', 80);
    final role = _role(data['role'] ?? 'member');
    final hash = await hasher.hash(_password(data, 'password'));
    // Re-check after hashing: the session may have been revoked meanwhile.
    requireUser(request, admin: true);
    return store.create(
      username: username,
      displayName: displayName,
      passwordHash: hash,
      role: role,
    );
  }

  Future<UserAccount> updateUser(
    Request request,
    int id,
    Map<String, dynamic> data,
  ) async {
    requireUser(request, admin: true);
    final displayName = data.containsKey('displayName')
        ? requiredText(data, 'displayName', 'Name', 80)
        : null;
    final role = data.containsKey('role') ? _role(data['role']) : null;
    if (data.containsKey('isActive') && data['isActive'] is! bool) {
      throw const ApiError(
        400,
        'Der Kontostatus muss aktiv oder inaktiv sein.',
      );
    }
    final hash = data.containsKey('password')
        ? await hasher.hash(_password(data, 'password'))
        : null;
    // Re-check after hashing: the session may have been revoked meanwhile.
    final actor = requireUser(request, admin: true);
    return store.update(
      actorId: actor.id,
      id: id,
      displayName: displayName,
      role: role,
      isActive: data['isActive'] as bool?,
      passwordHash: hash,
    );
  }

  Future<AuthSession> changePassword(
    Request request,
    Map<String, dynamic> data,
  ) async {
    _throttle(request, 'password');
    final user = requireUser(request);
    final previous = data['currentPassword'];
    if (previous is! String ||
        previous.isEmpty ||
        previous.length > _maxPasswordLength) {
      throw const ApiError(400, 'Bitte das aktuelle Passwort eingeben.');
    }
    final next = _password(data, 'newPassword');
    final credentials = store.credentials(user.username)!;
    if (!await hasher.verify(previous, credentials.passwordHash)) {
      throw const ApiError(400, 'Das aktuelle Passwort ist falsch.');
    }
    final hash = await hasher.hash(next);
    // Re-check after hashing: the session may have been revoked meanwhile.
    requireUser(request);
    store.changePassword(user.id, credentials.passwordHash, hash);
    return _session(store.find(user.id)!);
  }
}
