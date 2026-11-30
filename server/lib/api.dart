import 'dart:convert';
import 'package:fundbuero_shared/fund_item.dart';
import 'package:fundbuero_shared/ownership_claim.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'account_store.dart';
import 'claim_store.dart';
import 'api_error.dart';
import 'auth_service.dart';
import 'item_store.dart';
import 'message_store.dart';
import 'password_hasher.dart';
import 'photo_processor.dart';

Response _json(int status, Object data) => Response(
  status,
  body: jsonEncode(data),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

({
  String title,
  String description,
  String location,
  DateTime foundOn,
  ItemCategory category,
})
_itemData(Map<String, dynamic> data, DateTime now) {
  final title = requiredText(data, 'title', 'Titel', 80);
  final description = requiredText(data, 'description', 'Beschreibung', 2000);
  final location = requiredText(data, 'location', 'Fundort', 120);
  final dateText = requiredText(data, 'foundOn', 'Funddatum', 10);
  final foundOn = DateTime.tryParse(dateText);
  if (foundOn == null ||
      dateOnly(foundOn) != dateText ||
      foundOn.isAfter(now)) {
    throw const ApiError(
      400,
      'Bitte ein gültiges Funddatum bis heute angeben.',
    );
  }
  final categories = ItemCategory.values.where(
    (category) => category.name == data['category'],
  );
  if (categories.isEmpty) {
    throw const ApiError(400, 'Bitte eine gültige Kategorie auswählen.');
  }
  return (
    title: title,
    description: description,
    location: location,
    foundOn: foundOn,
    category: categories.first,
  );
}

Handler createHandler(
  ItemStore store, {
  PasswordHasher? passwordHasher,
  DateTime Function()? clock,
}) {
  final accounts = AccountStore(store.database);
  final auth = AuthService(accounts, hasher: passwordHasher, clock: clock);
  final photos = PhotoProcessor();
  final claims = ClaimStore(store.database);
  final messages = MessageStore(store.database);
  final now = clock ?? DateTime.now;
  FundItem manageable(Request request, String id, {bool openOnly = false}) {
    final actor = auth.requireUser(request);
    final itemId = int.tryParse(id);
    final item = itemId == null ? null : store.find(itemId);
    if (item == null) throw const ApiError(404, 'Fundstück nicht gefunden.');
    if (!actor.isAdmin && item.createdBy != actor.id) {
      throw const ApiError(403, 'Du kannst nur eigene Fundstücke verwalten.');
    }
    if (openOnly && item.isAssigned) {
      throw const ApiError(
        409,
        'Zugeordnete Fundstücke können nicht mehr bearbeitet werden.',
      );
    }
    return item;
  }

  final router = Router()
    ..get('/api/health', (_) => _json(200, {'status': 'ok'}))
    ..get(
      '/api/auth/status',
      (_) => _json(200, {'needsSetup': accounts.needsSetup}),
    )
    ..post(
      '/api/auth/setup',
      (Request r) async =>
          _json(201, (await auth.setup(r, await readJson(r))).toJson()),
    )
    ..post(
      '/api/auth/login',
      (Request r) async =>
          _json(200, (await auth.login(r, await readJson(r))).toJson()),
    )
    ..post('/api/auth/logout', (Request r) {
      auth.logout(r);
      return Response(204);
    })
    ..get(
      '/api/auth/me',
      (Request r) => _json(200, auth.requireUser(r).toJson()),
    )
    ..post(
      '/api/auth/password',
      (Request r) async => _json(
        200,
        (await auth.changePassword(r, await readJson(r))).toJson(),
      ),
    )
    ..get('/api/admin/users', (Request r) {
      auth.requireUser(r, admin: true);
      return _json(200, accounts.list().map((u) => u.toJson()).toList());
    })
    ..post(
      '/api/admin/users',
      (Request r) async =>
          _json(201, (await auth.createUser(r, await readJson(r))).toJson()),
    )
    ..patch('/api/admin/users/<id|[0-9]+>', (Request r, String id) async {
      final userId = int.tryParse(id);
      if (userId == null) throw const ApiError(404, 'Konto nicht gefunden.');
      return _json(
        200,
        (await auth.updateUser(r, userId, await readJson(r))).toJson(),
      );
    })
    ..get('/api/claims', (Request r) {
      final user = auth.requireUser(r);
      final view = r.url.queryParameters['view'] ?? 'sent';
      if (view != 'sent' && view != 'received') {
        throw const ApiError(400, 'Ungültige Anfrageübersicht.');
      }
      return _json(
        200,
        claims
            .list(user, received: view == 'received')
            .map((c) => c.toJson())
            .toList(),
      );
    })
    ..get('/api/claims/<id|[0-9]+>/messages', (Request r, String id) {
      final claimId = int.tryParse(id);
      if (claimId == null) throw const ApiError(404, 'Chat nicht gefunden.');
      final after = int.tryParse(r.url.queryParameters['after'] ?? '0');
      if (after == null || after < 0) {
        throw const ApiError(400, 'Ungültiger Nachrichtenstand.');
      }
      final user = auth.requireUser(r);
      return _json(
        200,
        messages
            .list(claimId, user, after: after)
            .map((m) => m.toJson())
            .toList(),
      );
    })
    ..post('/api/claims/<id|[0-9]+>/messages', (Request r, String id) async {
      final data = await readJson(r);
      final text = requiredText(data, 'text', 'Nachricht', 2000);
      final claimId = int.tryParse(id);
      if (claimId == null) throw const ApiError(404, 'Chat nicht gefunden.');
      final user = auth.requireUser(r);
      return _json(201, messages.send(claimId, user, text, now()).toJson());
    })
    ..post('/api/items/<id|[0-9]+>/claims', (Request r, String id) async {
      final data = await readJson(r);
      final message = requiredText(data, 'message', 'Nachricht', 2000);
      if (message.length < 10) {
        throw const ApiError(
          400,
          'Bitte beschreibe die Erkennungsmerkmale mit mindestens 10 Zeichen.',
        );
      }
      final itemId = int.tryParse(id);
      if (itemId == null) {
        throw const ApiError(404, 'Fundstück nicht gefunden.');
      }
      final user = auth.requireUser(r);
      return _json(201, claims.create(itemId, user, message, now()).toJson());
    })
    ..patch('/api/claims/<id|[0-9]+>', (Request r, String id) async {
      final data = await readJson(r);
      final status = switch (data['status']) {
        'accepted' => ClaimStatus.accepted,
        'rejected' => ClaimStatus.rejected,
        _ => throw const ApiError(
          400,
          'Bitte Annehmen oder Ablehnen auswählen.',
        ),
      };
      final reply = data['reply'];
      if (reply != null && (reply is! String || reply.trim().length > 1000)) {
        throw const ApiError(
          400,
          'Die Antwort darf höchstens 1000 Zeichen lang sein.',
        );
      }
      final claimId = int.tryParse(id);
      if (claimId == null) throw const ApiError(404, 'Anfrage nicht gefunden.');
      final user = auth.requireUser(r);
      return _json(
        200,
        claims
            .review(claimId, user, status, (reply as String?)?.trim(), now())
            .toJson(),
      );
    })
    ..get('/api/items', (Request r) {
      final view = r.url.queryParameters['view'] ?? 'open';
      if (view != 'open' && view != 'archive' && view != 'mine') {
        throw const ApiError(400, 'Ungültige Fundstückübersicht.');
      }
      if (view == 'archive') auth.requireUser(r, admin: true);
      return _json(
        200,
        store
            .list(
              archived: view == 'archive',
              createdBy: view == 'mine' ? auth.requireUser(r).id : null,
            )
            .map((i) => i.toJson())
            .toList(),
      );
    })
    ..get('/api/items/<id|[0-9]+>/photo', (Request r, String id) {
      final itemId = int.tryParse(id);
      if (itemId != null && store.find(itemId)?.isAssigned == true) {
        manageable(r, id);
      }
      final bytes = itemId == null ? null : store.photo(itemId);
      if (bytes == null) throw const ApiError(404, 'Foto nicht gefunden.');
      return Response.ok(
        bytes,
        headers: {
          'content-type': 'image/jpeg',
          'content-disposition': 'inline; filename="fundstueck-$id.jpg"',
        },
      );
    })
    ..get('/api/items/<id|[0-9]+>', (Request r, String id) {
      final itemId = int.tryParse(id);
      final item = itemId == null ? null : store.find(itemId);
      if (item == null) throw const ApiError(404, 'Fundstück nicht gefunden.');
      if (item.isAssigned) manageable(r, id);
      return _json(200, item.toJson());
    })
    // Temporary admin-only helper for repeating manual tests.
    ..post('/api/items/<id|[0-9]+>/reset', (Request r, String id) {
      auth.requireUser(r, admin: true);
      final itemId = int.tryParse(id);
      if (itemId == null) {
        throw const ApiError(404, 'Fundstück nicht gefunden.');
      }
      return _json(200, store.resetArchive(itemId).toJson());
    })
    ..patch('/api/items/<id|[0-9]+>', (Request r, String id) async {
      manageable(r, id, openOnly: true);
      final data = await readJson(r, limit: 4 * 1024 * 1024 + 32768);
      final fields = _itemData(data, now());
      final photo = data.containsKey('photoBase64')
          ? await photos.normalize(data['photoBase64'])
          : null;
      final item = manageable(r, id, openOnly: true);
      return _json(
        200,
        store
            .update(
              item.id,
              title: fields.title,
              description: fields.description,
              location: fields.location,
              foundOn: fields.foundOn,
              category: fields.category,
              photo: photo,
            )
            .toJson(),
      );
    })
    ..post('/api/items/<id|[0-9]+>/return', (Request r, String id) {
      final item = manageable(r, id);
      return _json(200, store.markReturned(item.id, now()).toJson());
    })
    ..delete('/api/items/<id|[0-9]+>', (Request r, String id) {
      final item = manageable(r, id);
      store.delete(item.id);
      return Response(204);
    })
    ..post('/api/items', (Request r) async {
      final data = await readJson(r, limit: 4 * 1024 * 1024 + 32768);
      final fields = _itemData(data, now());
      final photo = await photos.normalize(data['photoBase64']);
      final user = auth.requireUser(r);
      final item = store.add(
        title: fields.title,
        description: fields.description,
        location: fields.location,
        foundOn: fields.foundOn,
        category: fields.category,
        photo: photo,
        createdBy: user.id,
      );
      return _json(
        201,
        item.toJson(),
      ).change(headers: {'location': '/api/items/${item.id}'});
    });

  const publicRoutes = {
    'GET api/health',
    'GET api/auth/status',
    'POST api/auth/setup',
    'POST api/auth/login',
  };
  return (request) async {
    final origin = request.headers['origin'];
    const allowed = {'http://localhost:3001', 'http://127.0.0.1:3001'};
    if (origin != null && !allowed.contains(origin)) {
      return _json(403, {
        'error': 'Dieser Browser-Ursprung ist nicht erlaubt.',
      });
    }
    Response response;
    try {
      if (request.method == 'OPTIONS') {
        response = Response(204);
      } else {
        if (!publicRoutes.contains('${request.method} ${request.url.path}')) {
          auth.requireUser(request);
        }
        response = await router.call(request);
        if (response.statusCode == 404) {
          response = _json(404, {
            'error': 'Eintrag oder API-Endpunkt nicht gefunden.',
          });
        }
      }
    } on ApiError catch (error) {
      response = _json(error.status, {'error': error.message});
    } on FormatException {
      response = _json(400, {'error': 'Die Anfrage enthält ungültiges JSON.'});
    } catch (_) {
      response = _json(500, {
        'error': 'Der Server konnte die Anfrage nicht verarbeiten.',
      });
    }
    return response.change(
      headers: {
        'access-control-allow-origin': ?origin,
        'access-control-allow-methods': 'GET, POST, PATCH, DELETE, OPTIONS',
        'access-control-allow-headers': 'Content-Type, Authorization',
        'vary': 'Origin',
        'cache-control': 'no-store',
        'x-content-type-options': 'nosniff',
      },
    );
  };
}
