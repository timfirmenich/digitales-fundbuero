import 'dart:convert';
import 'dart:io';
import 'package:fundbuero_server/account_store.dart';
import 'package:fundbuero_server/claim_store.dart';
import 'package:fundbuero_server/message_store.dart';
import 'package:fundbuero_shared/fund_item.dart';
import 'package:fundbuero_shared/ownership_claim.dart';
import 'package:fundbuero_server/api.dart';
import 'package:fundbuero_server/item_store.dart';
import 'package:fundbuero_server/password_hasher.dart';
import 'package:fundbuero_shared/user_account.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const password = 'Nur-fuer-Tests-123!';
Map<String, dynamic> credentials(String username) => {
  'username': username,
  'displayName': username,
  'password': password,
};
Map<String, dynamic> validItem() => {
  'title': '  Trainingsjacke  ',
  'description': 'Schwarze Jacke',
  'location': 'Kabine 2',
  'foundOn': '2026-10-20',
  'category': 'clothing',
  'photoBase64': base64Encode(img.encodePng(img.Image(width: 4, height: 3))),
};

void main() {
  late ItemStore store;
  late HttpServer server;
  late http.Client client;
  late Uri base;
  late DateTime now;
  AuthSession? adminSession;

  setUp(() async {
    store = ItemStore(':memory:');
    now = DateTime.utc(2026, 10, 27, 12);
    server = await shelf_io.serve(
      createHandler(
        store,
        passwordHasher: const PasswordHasher(iterations: 1000),
        clock: () => now,
      ),
      '127.0.0.1',
      0,
    );
    base = Uri.parse('http://127.0.0.1:${server.port}');
    client = http.Client();
    adminSession = null;
  });

  tearDown(() async {
    client.close();
    await server.close(force: true);
    store.close();
  });

  Future<http.Response> send(
    String method,
    String path, {
    Object? body,
    AuthSession? session,
    Map<String, String>? headers,
  }) async {
    final request = http.Request(method, base.resolve(path));
    if (session != null) {
      request.headers['authorization'] = 'Bearer ${session.token}';
    }
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (headers != null) request.headers.addAll(headers);
    return http.Response.fromStream(await client.send(request));
  }

  Future<AuthSession> admin() async {
    if (adminSession != null) return adminSession!;
    final response = await send(
      'POST',
      '/api/auth/setup',
      body: credentials('admin'),
    );
    expect(response.statusCode, 201, reason: response.body);
    return adminSession = AuthSession.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<AuthSession> member({
    String username = 'mitglied',
    String role = 'member',
  }) async {
    final response = await send(
      'POST',
      '/api/admin/users',
      session: await admin(),
      body: {...credentials(username), 'role': role},
    );
    expect(response.statusCode, 201, reason: response.body);
    final login = await send(
      'POST',
      '/api/auth/login',
      body: credentials(username),
    );
    expect(login.statusCode, 200);
    return AuthSession.fromJson(jsonDecode(login.body) as Map<String, dynamic>);
  }

  Future<int> createItem(AuthSession owner) async {
    final response = await send(
      'POST',
      '/api/items',
      session: owner,
      body: validItem(),
    );
    expect(response.statusCode, 201, reason: response.body);
    return jsonDecode(response.body)['id'] as int;
  }

  Future<int> claim(int itemId, AuthSession claimant) async {
    final response = await send(
      'POST',
      '/api/items/$itemId/claims',
      session: claimant,
      body: {
        'message': 'Meine Initialen TF stehen innen.',
        'claimantId': 999,
        'status': 'accepted',
      },
    );
    expect(response.statusCode, 201, reason: response.body);
    final data = jsonDecode(response.body);
    expect(data['claimantId'], claimant.user.id);
    expect(data['status'], 'pending');
    return data['id'] as int;
  }

  Future<List<dynamic>> claims(AuthSession viewer, String view) async {
    final response = await send(
      'GET',
      '/api/claims?view=$view',
      session: viewer,
    );
    expect(response.statusCode, 200);
    return jsonDecode(response.body) as List;
  }

  test(
    'Eigene Fundstücke bearbeiten und löschen; fremde Änderungen werden verweigert',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final itemId = await createItem(finder);
      final before = store.photo(itemId)!;
      final changes = {
        ...validItem(),
        'title': 'Neue Trainingsjacke',
        'createdBy': alice.user.id,
      }..remove('photoBase64');
      expect(
        (await send(
          'PATCH',
          '/api/items/$itemId',
          session: alice,
          body: changes,
        )).statusCode,
        403,
      );
      expect(
        (await send('DELETE', '/api/items/$itemId', session: alice)).statusCode,
        403,
      );
      final updated = await send(
        'PATCH',
        '/api/items/$itemId',
        session: finder,
        body: changes,
      );
      expect(updated.statusCode, 200, reason: updated.body);
      expect(jsonDecode(updated.body)['title'], 'Neue Trainingsjacke');
      expect(jsonDecode(updated.body)['createdBy'], finder.user.id);
      expect(store.photo(itemId), before);
      expect(
        (await send(
          'PATCH',
          '/api/items/$itemId',
          session: finder,
          body: {...changes, 'title': ''},
        )).statusCode,
        400,
      );
      expect(
        (await send(
          'PATCH',
          '/api/items/$itemId',
          session: finder,
          body: {...changes, 'photoBase64': 'not-a-photo'},
        )).statusCode,
        400,
      );
      final own =
          jsonDecode(
                (await send(
                  'GET',
                  '/api/items?view=mine',
                  session: finder,
                )).body,
              )
              as List;
      expect(own.single['id'], itemId);
      expect(
        jsonDecode(
          (await send('GET', '/api/items?view=mine', session: alice)).body,
        ),
        isEmpty,
      );
      final requestId = await claim(itemId, alice);
      expect(
        (await send(
          'DELETE',
          '/api/items/$itemId',
          session: finder,
        )).statusCode,
        204,
      );
      expect(store.find(itemId), isNull);
      expect(store.photo(itemId), isNull);
      expect(
        (await send(
          'GET',
          '/api/claims/$requestId/messages',
          session: alice,
        )).statusCode,
        404,
      );
    },
  );

  test(
    'Tatsächliche Rückgabe ist getrennt von Annahme, berechtigt, dauerhaft und zurücksetzbar',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/return',
          session: finder,
        )).statusCode,
        409,
      );
      await send(
        'PATCH',
        '/api/claims/$id',
        session: finder,
        body: {'status': 'accepted'},
      );
      expect(
        (await send(
          'PATCH',
          '/api/items/$itemId',
          session: finder,
          body: validItem(),
        )).statusCode,
        409,
      );
      expect(
        (await claims(finder, 'received')).single['canConfirmReturn'],
        true,
      );
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/return',
          session: alice,
        )).statusCode,
        403,
      );
      final returned = await send(
        'POST',
        '/api/items/$itemId/return',
        session: finder,
      );
      expect(returned.statusCode, 200);
      expect(jsonDecode(returned.body)['returnedAt'], now.toIso8601String());
      expect(store.find(itemId)!.status, 'returned');
      expect(
        (await claims(finder, 'received')).single['canConfirmReturn'],
        false,
      );
      expect(
        (await claims(alice, 'sent')).single['returnedAt'],
        now.toIso8601String(),
      );
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/return',
          session: finder,
        )).statusCode,
        409,
      );
      expect(
        jsonDecode(
          (await send('GET', '/api/items?view=mine', session: finder)).body,
        ).single['returnedAt'],
        now.toIso8601String(),
      );
      expect(
        jsonDecode((await send('GET', '/api/items', session: finder)).body),
        isEmpty,
      );
      await send('POST', '/api/items/$itemId/reset', session: await admin());
      expect(store.find(itemId)!.returnedAt, isNull);
      expect(store.find(itemId)!.status, 'open');
    },
  );

  test(
    'Admin-Testreset löscht nur zugehörige Ansprüche und Chats, erhält Fundstück und Foto und erlaubt neue Tests',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final administrator = await admin();
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      final photoBefore = store.photo(itemId)!;
      final path = '/api/items/$itemId/reset';
      expect((await send('POST', path)).statusCode, 401);
      for (final actor in [finder, alice]) {
        expect((await send('POST', path, session: actor)).statusCode, 403);
      }
      expect(
        (await send('POST', path, session: administrator)).statusCode,
        409,
      );
      expect((await claims(alice, 'sent')).single['status'], 'pending');
      await send(
        'PATCH',
        '/api/claims/$id',
        session: finder,
        body: {'status': 'accepted'},
      );
      final messages = MessageStore(store.database);
      messages.send(id, alice.user, 'Dienstag am Vereinsheim', now);
      final otherItem = await createItem(finder);
      final otherClaim = await claim(otherItem, alice);
      await send(
        'PATCH',
        '/api/claims/$otherClaim',
        session: finder,
        body: {'status': 'accepted'},
      );
      messages.send(otherClaim, finder.user, 'Anderes Treffen', now);
      final reset = await send('POST', path, session: administrator);
      expect(reset.statusCode, 200, reason: reset.body);
      final data = jsonDecode(reset.body);
      expect(data['id'], itemId);
      expect(data['createdBy'], finder.user.id);
      expect(data['hasPhoto'], true);
      expect(data['isAssigned'], false);
      expect(data['ownerName'], isNull);
      expect(store.photo(itemId), photoBefore);
      expect((await claims(alice, 'sent')).single['id'], otherClaim);
      expect(
        (await send(
          'GET',
          '/api/claims/$id/messages',
          session: alice,
        )).statusCode,
        404,
      );
      expect(
        messages.list(otherClaim, finder.user).single.text,
        'Anderes Treffen',
      );
      expect(store.list().single.id, itemId);
      expect(store.list(archived: true).single.id, otherItem);
      final newClaim = await claim(itemId, alice);
      expect(newClaim, isNot(id));
      expect(
        (await send('POST', path, session: administrator)).statusCode,
        409,
      );
      await send(
        'PATCH',
        '/api/claims/$newClaim',
        session: finder,
        body: {'status': 'accepted'},
      );
      expect(messages.list(newClaim, alice.user), isEmpty);
      expect(
        (await send(
          'POST',
          '/api/items/999/reset',
          session: administrator,
        )).statusCode,
        404,
      );
    },
  );

  test(
    'Übergabe-Chat ist erst nach Annahme und nur für Einsteller und bestätigten Besitzer zugänglich',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final bob = await member(username: 'bob');
      final administrator = await admin();
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      final rejectedId = await claim(itemId, bob);
      final path = '/api/claims/$id/messages';
      expect((await send('GET', path)).statusCode, 401);
      expect(
        (await send('POST', path, body: {'text': 'Hallo'})).statusCode,
        401,
      );
      for (final actor in [finder, alice]) {
        expect((await send('GET', path, session: actor)).statusCode, 409);
        expect(
          (await send(
            'POST',
            path,
            session: actor,
            body: {'text': 'Hallo'},
          )).statusCode,
          409,
        );
      }
      expect((await claims(alice, 'sent')).single['canChat'], false);
      expect(
        (await send(
          'PATCH',
          '/api/claims/$id',
          session: administrator,
          body: {'status': 'accepted'},
        )).statusCode,
        200,
      );
      for (final actor in [bob, administrator]) {
        expect((await send('GET', path, session: actor)).statusCode, 404);
        expect(
          (await send(
            'POST',
            path,
            session: actor,
            body: {'text': 'Fremde Nachricht'},
          )).statusCode,
          404,
        );
      }
      expect(
        (await send(
          'GET',
          '/api/claims/$rejectedId/messages',
          session: bob,
        )).statusCode,
        409,
      );
      for (final actor in [finder, alice]) {
        final view = actor == finder ? 'received' : 'sent';
        final claimData = (await claims(
          actor,
          view,
        )).firstWhere((c) => c['id'] == id);
        expect(claimData['canChat'], true);
        expect(claimData['creatorId'], finder.user.id);
        expect(claimData['creatorName'], finder.user.displayName);
      }
      expect(
        (await claims(
          administrator,
          'received',
        )).firstWhere((c) => c['id'] == id)['canChat'],
        false,
      );
      final first = await send(
        'POST',
        path,
        session: finder,
        body: {
          'text': '  Dienstag um 18 Uhr am Vereinsheim?  ',
          'senderId': bob.user.id,
        },
      );
      expect(first.statusCode, 201);
      final message = jsonDecode(first.body);
      expect(message['senderId'], finder.user.id);
      expect(message['senderName'], finder.user.displayName);
      expect(message['text'], 'Dienstag um 18 Uhr am Vereinsheim?');
      expect(message['createdAt'], now.toIso8601String());
      expect(
        (await send(
          'POST',
          path,
          session: alice,
          body: {'text': 'Ja, das passt!'},
        )).statusCode,
        201,
      );
      final received =
          jsonDecode((await send('GET', path, session: alice)).body) as List;
      expect(received.length, 2);
      expect(received.last['senderId'], alice.user.id);
      final incremental =
          jsonDecode(
                (await send(
                  'GET',
                  '$path?after=${message['id']}',
                  session: finder,
                )).body,
              )
              as List;
      expect(incremental.single['text'], 'Ja, das passt!');
      expect(
        (await send(
          'DELETE',
          '/api/items/$itemId',
          session: administrator,
        )).statusCode,
        204,
      );
      expect(store.database.select('SELECT id FROM chat_messages'), isEmpty);
      expect((await send('GET', path, session: alice)).statusCode, 404);
    },
  );

  test(
    'Chat prüft Texte, Cursor und unbekannte Ansprüche ohne unerlaubte Daten zu speichern',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      await send(
        'PATCH',
        '/api/claims/$id',
        session: finder,
        body: {'status': 'accepted'},
      );
      final path = '/api/claims/$id/messages';
      for (final body in [
        {},
        {'text': ''},
        {'text': '  '},
        {'text': 4},
        {'text': 'a' * 2001},
      ]) {
        expect(
          (await send('POST', path, session: alice, body: body)).statusCode,
          400,
        );
      }
      for (final cursor in ['-1', 'foo', '1.5']) {
        expect(
          (await send('GET', '$path?after=$cursor', session: alice)).statusCode,
          400,
        );
      }
      expect(
        (await send(
          'GET',
          '/api/claims/999/messages',
          session: alice,
        )).statusCode,
        404,
      );
      expect(
        (await send(
          'POST',
          '/api/claims/999/messages',
          session: alice,
          body: {'text': 'Hallo'},
        )).statusCode,
        404,
      );
      expect(store.database.select('SELECT id FROM chat_messages'), isEmpty);
      final messages = MessageStore(store.database);
      for (var index = 0; index < 105; index++) {
        messages.send(id, alice.user, 'Nachricht $index', now);
      }
      final first =
          jsonDecode((await send('GET', path, session: finder)).body) as List;
      expect(first.length, 100);
      final second =
          jsonDecode(
                (await send(
                  'GET',
                  '$path?after=${first.last['id']}',
                  session: finder,
                )).body,
              )
              as List;
      expect(second.length, 5);
      expect(second.first['id'], greaterThan(first.last['id'] as int));
      expect(second.last['text'], 'Nachricht 104');
    },
  );

  test(
    'Private Ansprüche: nur Antragsteller, Ersteller und Admins sehen die Nachricht',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final bob = await member(username: 'bob');
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      expect((await claims(alice, 'sent')).single['id'], id);
      expect((await claims(alice, 'sent')).single['canReview'], false);
      expect((await claims(finder, 'received')).single['id'], id);
      expect((await claims(finder, 'received')).single['canReview'], true);
      expect(await claims(finder, 'sent'), isEmpty);
      expect(await claims(bob, 'sent'), isEmpty);
      expect(await claims(bob, 'received'), isEmpty);
      expect((await claims(await admin(), 'received')).single['id'], id);
      final publicItem =
          jsonDecode(
                (await send('GET', '/api/items/$itemId', session: bob)).body,
              )
              as Map;
      expect(publicItem.containsKey('message'), false);
      expect(publicItem['isAssigned'], false);
      for (final actor in [alice, bob]) {
        expect(
          (await send(
            'PATCH',
            '/api/claims/$id',
            session: actor,
            body: {'status': 'accepted'},
          )).statusCode,
          404,
        );
      }
      expect((await claims(alice, 'sent')).single['status'], 'pending');
    },
  );

  test(
    'Annahme verschiebt Fundstücke aus der offenen Liste in das geschützte Admin-Archiv',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final administrator = await admin();
      final assignedItem = await createItem(finder);
      final openItem = await createItem(finder);
      final rejectedItem = await createItem(finder);
      final acceptedClaim = await claim(assignedItem, alice);
      final rejectedClaim = await claim(rejectedItem, alice);
      expect((await send('GET', '/api/items?view=archive')).statusCode, 401);
      expect(
        (await send(
          'GET',
          '/api/items?view=archive',
          session: finder,
        )).statusCode,
        403,
      );
      expect(
        jsonDecode(
          (await send(
            'GET',
            '/api/items?view=archive',
            session: administrator,
          )).body,
        ),
        isEmpty,
      );
      expect(
        (await send(
          'PATCH',
          '/api/claims/$rejectedClaim',
          session: finder,
          body: {'status': 'rejected'},
        )).statusCode,
        200,
      );
      expect(
        (await send(
          'PATCH',
          '/api/claims/$acceptedClaim',
          session: finder,
          body: {'status': 'accepted'},
        )).statusCode,
        200,
      );
      for (final actor in [finder, alice, administrator]) {
        final response = await send('GET', '/api/items', session: actor);
        final visible = jsonDecode(response.body) as List;
        expect(
          visible.map((item) => item['id']),
          unorderedEquals([openItem, rejectedItem]),
        );
        expect(
          (await send('GET', '/api/items?view=open', session: actor)).body,
          response.body,
        );
      }
      for (final actor in [finder, alice]) {
        expect(
          (await send(
            'GET',
            '/api/items?view=archive',
            session: actor,
          )).statusCode,
          403,
        );
        expect(
          (await send(
            'GET',
            '/api/items/$assignedItem',
            session: actor,
          )).statusCode,
          actor == finder ? 200 : 403,
        );
        expect(
          (await send(
            'GET',
            '/api/items/$assignedItem/photo',
            session: actor,
          )).statusCode,
          actor == finder ? 200 : 403,
        );
      }
      final archive =
          jsonDecode(
                (await send(
                  'GET',
                  '/api/items?view=archive',
                  session: administrator,
                )).body,
              )
              as List;
      expect(archive.single['id'], assignedItem);
      expect(archive.single['isAssigned'], true);
      expect(archive.single['creatorName'], finder.user.displayName);
      expect(archive.single['ownerName'], alice.user.displayName);
      expect(
        (await send(
          'GET',
          '/api/items/$assignedItem',
          session: administrator,
        )).statusCode,
        200,
      );
      expect(
        (await send(
          'GET',
          '/api/items/$assignedItem/photo',
          session: administrator,
        )).statusCode,
        200,
      );
      expect(
        (await claims(
          alice,
          'sent',
        )).firstWhere((c) => c['id'] == acceptedClaim)['status'],
        'accepted',
      );
      expect(
        (await send(
          'GET',
          '/api/items?view=all',
          session: administrator,
        )).statusCode,
        400,
      );
      expect(
        (await send(
          'DELETE',
          '/api/items/$assignedItem',
          session: administrator,
        )).statusCode,
        204,
      );
      expect(
        jsonDecode(
          (await send(
            'GET',
            '/api/items?view=archive',
            session: administrator,
          )).body,
        ),
        isEmpty,
      );
    },
  );

  test(
    'Ersteller kann annehmen; andere offene Ansprüche werden automatisch abgelehnt',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final bob = await member(username: 'bob');
      final newcomer = await member(username: 'carol');
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      await claim(itemId, bob);
      final reviewed = await send(
        'PATCH',
        '/api/claims/$id',
        session: finder,
        body: {
          'status': 'accepted',
          'reply': 'Bitte am Dienstag beim Training abholen.',
        },
      );
      expect(reviewed.statusCode, 200, reason: reviewed.body);
      expect(jsonDecode(reviewed.body)['reviewerName'], 'finder');
      expect(
        (await claims(alice, 'sent')).single['reply'],
        contains('Dienstag'),
      );
      expect((await claims(bob, 'sent')).single['status'], 'rejected');
      expect(store.find(itemId)!.isAssigned, true);
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/claims',
          session: newcomer,
          body: {'message': 'Ich habe einen besonderen Namen innen.'},
        )).statusCode,
        409,
      );
      expect(
        (await send(
          'PATCH',
          '/api/claims/$id',
          session: await admin(),
          body: {'status': 'rejected'},
        )).statusCode,
        409,
      );
    },
  );

  test(
    'Admin kann ablehnen; andere Ansprüche und Fundstücke bleiben offen',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final bob = await member(username: 'bob');
      final itemId = await createItem(finder);
      final id = await claim(itemId, alice);
      await claim(itemId, bob);
      final reviewed = await send(
        'PATCH',
        '/api/claims/$id',
        session: await admin(),
        body: {
          'status': 'rejected',
          'reply': 'Die Merkmale passen leider nicht.',
        },
      );
      expect(reviewed.statusCode, 200);
      expect((await claims(alice, 'sent')).single['status'], 'rejected');
      expect((await claims(bob, 'sent')).single['status'], 'pending');
      expect(store.find(itemId)!.isAssigned, false);
    },
  );

  test(
    'Gleichzeitige Annahmen durch Ersteller und Admin vergeben ein Fundstück nur einmal',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final bob = await member(username: 'bob');
      final itemId = await createItem(finder);
      final first = await claim(itemId, alice);
      final second = await claim(itemId, bob);
      final administrator = await admin();
      final responses = await Future.wait([
        send(
          'PATCH',
          '/api/claims/$first',
          session: finder,
          body: {'status': 'accepted'},
        ),
        send(
          'PATCH',
          '/api/claims/$second',
          session: administrator,
          body: {'status': 'accepted'},
        ),
      ]);
      expect(responses.map((r) => r.statusCode), unorderedEquals([200, 409]));
      final all = await claims(administrator, 'received');
      expect(all.where((c) => c['status'] == 'accepted').length, 1);
      expect(all.where((c) => c['status'] == 'rejected').length, 1);
    },
  );

  test(
    'Anspruchvalidierung, doppelte Anfragen, eigene Einträge und Anmeldung',
    () async {
      final finder = await member(username: 'finder');
      final alice = await member(username: 'alice');
      final itemId = await createItem(finder);
      expect((await send('GET', '/api/claims')).statusCode, 401);
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/claims',
          body: {'message': 'Initialen innen'},
        )).statusCode,
        401,
      );
      expect(
        (await send(
          'PATCH',
          '/api/claims/1',
          body: {'status': 'accepted'},
        )).statusCode,
        401,
      );
      for (final body in [
        {},
        {'message': ''},
        {'message': 'Kurz'},
        {'message': 42},
        {'message': 'a' * 2001},
      ]) {
        expect(
          (await send(
            'POST',
            '/api/items/$itemId/claims',
            session: alice,
            body: body,
          )).statusCode,
          400,
        );
      }
      expect(
        (await send(
          'POST',
          '/api/items/999/claims',
          session: alice,
          body: {'message': 'Meine Initialen stehen innen.'},
        )).statusCode,
        404,
      );
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/claims',
          session: finder,
          body: {'message': 'Meine Initialen stehen innen.'},
        )).statusCode,
        409,
      );
      final id = await claim(itemId, alice);
      expect(
        (await send(
          'POST',
          '/api/items/$itemId/claims',
          session: alice,
          body: {'message': 'Meine Initialen stehen innen.'},
        )).statusCode,
        409,
      );
      expect(
        (await send('GET', '/api/claims?view=all', session: alice)).statusCode,
        400,
      );
      for (final body in [
        {'status': 'pending'},
        {'status': 'accepted', 'reply': 1},
        {'status': 'accepted', 'reply': 'a' * 1001},
      ]) {
        expect(
          (await send(
            'PATCH',
            '/api/claims/$id',
            session: finder,
            body: body,
          )).statusCode,
          400,
        );
      }
      expect(
        (await send(
          'PATCH',
          '/api/claims/999',
          session: finder,
          body: {'status': 'accepted'},
        )).statusCode,
        404,
      );
      expect((await claims(alice, 'sent')).single['status'], 'pending');
    },
  );

  test(
    'Ansprüche überstehen einen Neustart und werden mit dem Fundstück gelöscht',
    () {
      final directory = Directory.systemTemp.createTempSync(
        'fundbuero-claims-',
      );
      final path = '${directory.path}/test.sqlite';
      var persistent = ItemStore(path);
      try {
        final accounts = AccountStore(persistent.database);
        final finder = accounts.create(
          username: 'finder',
          displayName: 'Finder',
          passwordHash: 'test-hash',
          role: UserRole.member,
        );
        final alice = accounts.create(
          username: 'alice',
          displayName: 'Alice',
          passwordHash: 'test-hash',
          role: UserRole.member,
        );
        final item = persistent.add(
          title: 'Jacke',
          description: 'Schwarz',
          location: 'Kabine',
          foundOn: now,
          category: ItemCategory.clothing,
          createdBy: finder.id,
        );
        final claimStore = ClaimStore(persistent.database);
        final request = claimStore.create(
          item.id,
          alice,
          'Meine Initialen stehen innen.',
          now,
        );
        claimStore.review(
          request.id,
          finder,
          ClaimStatus.accepted,
          'Abholung beim Training',
          now,
        );
        MessageStore(
          persistent.database,
        ).send(request.id, finder, 'Treffen am Vereinsheim', now);
        persistent.markReturned(item.id, now);
        persistent.close();
        persistent = ItemStore(path);
        final saved = ClaimStore(
          persistent.database,
        ).list(alice, received: false).single;
        expect(saved.status, ClaimStatus.accepted);
        expect(saved.reply, 'Abholung beim Training');
        expect(
          MessageStore(persistent.database).list(request.id, alice).single.text,
          'Treffen am Vereinsheim',
        );
        expect(persistent.find(item.id)!.isAssigned, true);
        expect(persistent.list(), isEmpty);
        expect(persistent.list(archived: true).single.id, item.id);
        expect(persistent.list(archived: true).single.creatorName, 'Finder');
        expect(persistent.list(archived: true).single.ownerName, 'Alice');
        expect(persistent.list(archived: true).single.returnedAt, now);
        persistent.delete(item.id);
        expect(
          ClaimStore(persistent.database).list(alice, received: false),
          isEmpty,
        );
      } finally {
        persistent.close();
        directory.deleteSync(recursive: true);
      }
    },
  );

  test(
    'Admins löschen Fundstück und Foto; fremde Mitglieder bleiben ausgeschlossen',
    () async {
      final owner = await member();
      final stranger = await member(username: 'stranger');
      final created = await send(
        'POST',
        '/api/items',
        session: owner,
        body: validItem(),
      );
      expect(created.statusCode, 201);
      final id = jsonDecode(created.body)['id'] as int;
      final other = await send(
        'POST',
        '/api/items',
        session: owner,
        body: validItem(),
      );
      final otherId = jsonDecode(other.body)['id'] as int;
      expect((await send('DELETE', '/api/items/$id')).statusCode, 401);
      expect(
        (await send('DELETE', '/api/items/$id', session: stranger)).statusCode,
        403,
      );
      expect(store.find(id), isNotNull);
      expect(store.photo(id), isNotNull);
      final deleted = await send(
        'DELETE',
        '/api/items/$id',
        session: await admin(),
      );
      expect(deleted.statusCode, 204);
      expect(deleted.body, isEmpty);
      expect(store.find(id), isNull);
      expect(store.photo(id), isNull);
      expect(
        (await send('GET', '/api/items/$id', session: owner)).statusCode,
        404,
      );
      expect(
        (await send('GET', '/api/items/$id/photo', session: owner)).statusCode,
        404,
      );
      expect(
        (await send(
          'DELETE',
          '/api/items/$id',
          session: await admin(),
        )).statusCode,
        404,
      );
      expect(
        (await send(
          'DELETE',
          '/api/items/ungültig',
          session: await admin(),
        )).statusCode,
        404,
      );
      expect(store.find(otherId), isNotNull);
      expect(store.photo(otherId), isNotNull);
      final preflight = await send(
        'OPTIONS',
        '/api/items/$otherId',
        headers: {
          'origin': 'http://127.0.0.1:3001',
          'access-control-request-method': 'DELETE',
        },
      );
      expect(preflight.statusCode, 204);
      expect(
        preflight.headers['access-control-allow-methods'],
        contains('DELETE'),
      );
    },
  );

  test(
    'Erst-Einrichtung ist einmalig; Fundstücke und Fotos erfordern Anmeldung',
    () async {
      expect(jsonDecode((await send('GET', '/api/auth/status')).body), {
        'needsSetup': true,
      });
      for (final path in [
        '/api/items',
        '/api/items/1/photo',
        '/api/admin/users',
        '/api/auth/me',
      ]) {
        expect((await send('GET', path)).statusCode, 401);
      }
      final session = await admin();
      expect(session.user.isAdmin, isTrue);
      expect(jsonDecode((await send('GET', '/api/auth/status')).body), {
        'needsSetup': false,
      });
      expect(
        (await send(
          'POST',
          '/api/auth/setup',
          body: credentials('zweiter'),
        )).statusCode,
        409,
      );
      final users =
          jsonDecode(
                (await send('GET', '/api/admin/users', session: session)).body,
              )
              as List;
      expect(users.length, 1);
      expect(users.single.toString(), isNot(contains('password')));
    },
  );

  test(
    'Gleichzeitige Erst-Einrichtung erzeugt genau ein Admin-Konto',
    () async {
      final responses = await Future.wait([
        send('POST', '/api/auth/setup', body: credentials('erstes')),
        send('POST', '/api/auth/setup', body: credentials('zweites')),
      ]);
      expect(responses.map((r) => r.statusCode).toList()..sort(), [201, 409]);
      expect(AccountStore(store.database).list().length, 1);
    },
  );

  test(
    'Foto hochladen, Eigentümer setzen, normalisiert ausliefern und Details lesen',
    () async {
      final session = await member();
      final response = await send(
        'POST',
        '/api/items',
        session: session,
        body: {...validItem(), 'createdBy': (await admin()).user.id},
      );
      expect(response.statusCode, 201, reason: response.body);
      final item = jsonDecode(response.body) as Map<String, dynamic>;
      expect(item['title'], 'Trainingsjacke');
      expect(item['hasPhoto'], true);
      expect(item['createdBy'], session.user.id);
      expect(item['creatorName'], 'mitglied');
      final list = await send('GET', '/api/items', session: session);
      expect(jsonDecode(list.body), [item]);
      final photo = await send('GET', '/api/items/1/photo', session: session);
      expect(photo.statusCode, 200);
      expect(photo.headers['content-type'], 'image/jpeg');
      expect(img.decodeJpg(photo.bodyBytes)?.width, 4);
      expect(
        (await send('GET', '/api/items/42', session: session)).statusCode,
        404,
      );
      expect(
        (await send('GET', '/api/items/42/photo', session: session)).statusCode,
        404,
      );
    },
  );

  test('Fotos werden auf maximal 1600 Pixel verkleinert', () async {
    final bytes = img.encodePng(img.Image(width: 2000, height: 20));
    final response = await send(
      'POST',
      '/api/items',
      session: await admin(),
      body: {...validItem(), 'photoBase64': base64Encode(bytes)},
    );
    expect(response.statusCode, 201, reason: response.body);
    final image = img.decodeJpg(store.photo(1)!);
    expect(image!.width, 1600);
    expect(image.height, lessThanOrEqualTo(1600));
  });

  test(
    'Fehlende, gefälschte, beschädigte und zu große Fotos werden nicht gespeichert',
    () async {
      final session = await admin();
      for (final photo in [
        null,
        '',
        base64Encode(utf8.encode('<svg></svg>')),
        'kein base64',
        base64Encode([137, 80, 78, 71, 13, 10, 26, 10]),
      ]) {
        expect(
          (await send(
            'POST',
            '/api/items',
            session: session,
            body: {...validItem(), 'photoBase64': photo},
          )).statusCode,
          400,
        );
      }
      final oversized = 'A' * (4 * 1024 * 1024 + 4);
      expect(
        (await send(
          'POST',
          '/api/items',
          session: session,
          body: {...validItem(), 'photoBase64': oversized},
        )).statusCode,
        413,
      );
      expect(store.list(), isEmpty);
    },
  );

  test('Validierung, Größenlimit und Inhaltstyp bleiben abgesichert', () async {
    final session = await admin();
    for (final change in [
      {'title': ' '},
      {'description': ''},
      {'location': 7},
      {'foundOn': '2026-02-30'},
      {'foundOn': '2099-01-01'},
      {'category': 'invalid'},
      {'title': 'x' * 81},
    ]) {
      expect(
        (await send(
          'POST',
          '/api/items',
          session: session,
          body: {...validItem(), ...change},
        )).statusCode,
        400,
      );
    }
    expect(
      (await send('POST', '/api/items', session: session, body: [])).statusCode,
      400,
    );
    expect(
      (await send(
        'POST',
        '/api/items',
        session: session,
        body: {...validItem(), 'extra': 'x' * (4 * 1024 * 1024 + 32768)},
      )).statusCode,
      413,
    );
    expect(
      (await send(
        'POST',
        '/api/items',
        session: session,
        body: validItem(),
        headers: {'content-type': 'text/plain'},
      )).statusCode,
      415,
    );
    expect(store.list(), isEmpty);
  });

  test(
    'Mitglieder dürfen Konten weder ansehen noch erstellen oder sich hochstufen',
    () async {
      final session = await member();
      expect(
        (await send('GET', '/api/admin/users', session: session)).statusCode,
        403,
      );
      expect(
        (await send(
          'POST',
          '/api/admin/users',
          session: session,
          body: {...credentials('angreifer'), 'role': 'admin'},
        )).statusCode,
        403,
      );
      expect(
        (await send(
          'PATCH',
          '/api/admin/users/${session.user.id}',
          session: session,
          body: {'role': 'admin'},
        )).statusCode,
        403,
      );
      expect(
        AccountStore(store.database).find(session.user.id)!.isAdmin,
        isFalse,
      );
    },
  );

  test(
    'Admin kann Namen ändern; doppelte Namen und ungültige Kontodaten werden abgewiesen',
    () async {
      final session = await member();
      final actor = await admin();
      expect(
        (await send(
          'PATCH',
          '/api/admin/users/${session.user.id}',
          session: actor,
          body: {'displayName': 'Neuer Name'},
        )).statusCode,
        200,
      );
      expect(
        AccountStore(store.database).find(session.user.id)!.displayName,
        'Neuer Name',
      );
      expect(
        (await send(
          'POST',
          '/api/admin/users',
          session: actor,
          body: credentials('MITGLIED'),
        )).statusCode,
        409,
      );
      expect(
        (await send(
          'POST',
          '/api/admin/users',
          session: actor,
          body: {...credentials('neu'), 'password': 'kurz'},
        )).statusCode,
        400,
      );
      expect(
        (await send(
          'PATCH',
          '/api/admin/users/${session.user.id}',
          session: actor,
          body: {'isActive': 'false'},
        )).statusCode,
        400,
      );
      expect(
        (await send(
          'PATCH',
          '/api/admin/users/999',
          session: actor,
          body: {'role': 'member'},
        )).statusCode,
        404,
      );
    },
  );

  test('Sperren und Reaktivieren widerrufen alte Sitzungen', () async {
    final session = await member();
    final actor = await admin();
    final path = '/api/admin/users/${session.user.id}';
    expect(
      (await send(
        'PATCH',
        path,
        session: actor,
        body: {'isActive': false},
      )).statusCode,
      200,
    );
    expect((await send('GET', '/api/items', session: session)).statusCode, 401);
    expect(
      (await send(
        'POST',
        '/api/auth/login',
        body: credentials('mitglied'),
      )).statusCode,
      401,
    );
    expect(
      (await send(
        'PATCH',
        path,
        session: actor,
        body: {'isActive': true},
      )).statusCode,
      200,
    );
    expect((await send('GET', '/api/items', session: session)).statusCode, 401);
    expect(
      (await send(
        'POST',
        '/api/auth/login',
        body: credentials('mitglied'),
      )).statusCode,
      200,
    );
  });

  test(
    'Rollenänderungen werden serverseitig wirksam und beenden bisherige Sitzungen',
    () async {
      final session = await member();
      final actor = await admin();
      final path = '/api/admin/users/${session.user.id}';
      expect(
        (await send(
          'PATCH',
          path,
          session: actor,
          body: {'role': 'admin'},
        )).statusCode,
        200,
      );
      expect(
        (await send('GET', '/api/admin/users', session: session)).statusCode,
        401,
      );
      final response = await send(
        'POST',
        '/api/auth/login',
        body: credentials('mitglied'),
      );
      final promoted = AuthSession.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
      expect(
        (await send('GET', '/api/admin/users', session: promoted)).statusCode,
        200,
      );
    },
  );

  test(
    'Eigenes Admin-Konto kann nicht gesperrt oder herabgestuft werden',
    () async {
      final actor = await admin();
      for (final change in [
        {'isActive': false},
        {'role': 'member'},
        {'password': 'Neues-Test-Passwort-123'},
      ]) {
        expect(
          (await send(
            'PATCH',
            '/api/admin/users/${actor.user.id}',
            session: actor,
            body: change,
          )).statusCode,
          409,
        );
      }
      expect(
        (await send('GET', '/api/auth/me', session: actor)).statusCode,
        200,
      );
    },
  );

  test(
    'Gleichzeitiges gegenseitiges Herabstufen lässt einen aktiven Admin bestehen',
    () async {
      final first = await admin();
      final second = await member(username: 'zweiteradmin', role: 'admin');
      final responses = await Future.wait([
        send(
          'PATCH',
          '/api/admin/users/${second.user.id}',
          session: first,
          body: {'role': 'member'},
        ),
        send(
          'PATCH',
          '/api/admin/users/${first.user.id}',
          session: second,
          body: {'role': 'member'},
        ),
      ]);
      expect(responses.where((r) => r.statusCode == 200).length, 1);
      expect(
        AccountStore(
          store.database,
        ).list().where((u) => u.isAdmin && u.isActive).length,
        1,
      );
    },
  );

  test(
    'Eigenes Passwort ändern erneuert die Sitzung und widerruft andere Sitzungen',
    () async {
      final session = await member();
      expect(
        (await send(
          'POST',
          '/api/auth/password',
          session: session,
          body: {
            'currentPassword': 'falsch',
            'newPassword': 'Ganz-neues-Passwort-123!',
          },
        )).statusCode,
        400,
      );
      final response = await send(
        'POST',
        '/api/auth/password',
        session: session,
        body: {
          'currentPassword': password,
          'newPassword': 'Ganz-neues-Passwort-123!',
        },
      );
      expect(response.statusCode, 200, reason: response.body);
      final fresh = AuthSession.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
      expect(
        (await send('GET', '/api/auth/me', session: session)).statusCode,
        401,
      );
      expect(
        (await send('GET', '/api/auth/me', session: fresh)).statusCode,
        200,
      );
      expect(
        (await send(
          'POST',
          '/api/auth/login',
          body: credentials('mitglied'),
        )).statusCode,
        401,
      );
      expect(
        (await send(
          'POST',
          '/api/auth/login',
          body: {
            'username': 'mitglied',
            'password': 'Ganz-neues-Passwort-123!',
          },
        )).statusCode,
        200,
      );
    },
  );

  test('Admin kann fremde Passwörter zurücksetzen', () async {
    final session = await member();
    final response = await send(
      'PATCH',
      '/api/admin/users/${session.user.id}',
      session: await admin(),
      body: {'password': 'Admin-setzt-neu-123!'},
    );
    expect(response.statusCode, 200);
    expect((await send('GET', '/api/items', session: session)).statusCode, 401);
    expect(
      (await send(
        'POST',
        '/api/auth/login',
        body: credentials('mitglied'),
      )).statusCode,
      401,
    );
    expect(
      (await send(
        'POST',
        '/api/auth/login',
        body: {'username': 'mitglied', 'password': 'Admin-setzt-neu-123!'},
      )).statusCode,
      200,
    );
  });

  test(
    'Logout und Zeitablauf beenden den Zugang; Loginversuche sind begrenzt',
    () async {
      final actor = await admin();
      expect(
        (await send('POST', '/api/auth/logout', session: actor)).statusCode,
        204,
      );
      expect((await send('GET', '/api/items', session: actor)).statusCode, 401);
      final response = await send(
        'POST',
        '/api/auth/login',
        body: credentials('admin'),
      );
      final fresh = AuthSession.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
      now = now.add(const Duration(hours: 13));
      expect((await send('GET', '/api/items', session: fresh)).statusCode, 401);
      for (var i = 0; i < 20; i++) {
        expect(
          (await send(
            'POST',
            '/api/auth/login',
            body: {'username': 'unbekannt', 'password': password},
          )).statusCode,
          401,
        );
      }
      expect(
        (await send(
          'POST',
          '/api/auth/login',
          body: credentials('admin'),
        )).statusCode,
        429,
      );
    },
  );

  test('Passwörter und Tokens werden nicht im Klartext gespeichert', () async {
    final actor = await admin();
    await member();
    final hashes = store.database
        .select('SELECT password_hash FROM users')
        .map((r) => r['password_hash'])
        .toList();
    expect(hashes.toSet().length, 2);
    expect(hashes.join(), isNot(contains(password)));
    final tokens = store.database
        .select('SELECT token_hash FROM sessions')
        .map((r) => r['token_hash'])
        .toList();
    expect(tokens, isNot(contains(actor.token)));
  });

  test(
    'Migration erhält alte Fundstücke; Konten, Fotos und Sitzungen bleiben nach Neustart erhalten',
    () async {
      final directory = Directory.systemTemp.createTempSync(
        'fundbuero_migration_',
      );
      final path = '${directory.path}/items.sqlite';
      final legacy = sqlite3.open(path);
      legacy.execute(
        'CREATE TABLE items (id INTEGER PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL, '
        'location TEXT NOT NULL, found_on TEXT NOT NULL, category TEXT NOT NULL)',
      );
      legacy.execute(
        "INSERT INTO items VALUES (7, 'Alter Ball', 'Vor Migration', 'Platz', '2026-10-20', 'equipment')",
      );
      legacy.close();
      final migrated = ItemStore(path);
      expect(migrated.find(7)!.hasPhoto, false);
      final accounts = AccountStore(migrated.database);
      final hash = await const PasswordHasher(iterations: 1000).hash(password);
      final user = accounts.create(
        username: 'admin',
        displayName: 'Admin',
        passwordHash: hash,
        role: UserRole.admin,
        firstAdmin: true,
      );
      accounts.saveSession(
        'test-token-hash',
        user.id,
        now.add(const Duration(hours: 1)),
        now,
      );
      migrated.add(
        title: 'Neuer Ball',
        description: 'Mit Bild',
        location: 'Platz',
        foundOn: DateTime(2026, 10, 20),
        category: migrated.find(7)!.category,
        createdBy: user.id,
        photo: img.encodeJpg(img.Image(width: 2, height: 2)),
      );
      migrated.close();
      final reopened = ItemStore(path);
      expect(reopened.find(7)!.title, 'Alter Ball');
      expect(reopened.list().first.hasPhoto, true);
      expect(reopened.photo(8), isNotEmpty);
      expect(AccountStore(reopened.database).needsSetup, false);
      expect(
        AccountStore(
          reopened.database,
        ).sessionUser('test-token-hash', now)!.isAdmin,
        true,
      );
      reopened.close();
      directory.deleteSync(recursive: true);
    },
  );

  test(
    'CORS erlaubt Authorization für den lokalen Client und blockiert fremde Ursprünge',
    () async {
      final response = await send(
        'OPTIONS',
        '/api/items',
        headers: {'origin': 'http://127.0.0.1:3001'},
      );
      expect(response.statusCode, 204);
      expect(
        response.headers['access-control-allow-headers'],
        contains('Authorization'),
      );
      expect(
        (await send(
          'POST',
          '/api/auth/setup',
          body: credentials('admin'),
          headers: {'origin': 'https://example.org'},
        )).statusCode,
        403,
      );
      expect(AccountStore(store.database).needsSetup, true);
    },
  );
}
