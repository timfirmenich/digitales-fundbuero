import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fundbuero_client/auth_gate.dart';
import 'package:fundbuero_client/fundbuero_api.dart';
import 'package:fundbuero_client/home_page.dart';
import 'package:fundbuero_client/photo_selection.dart';
import 'package:fundbuero_shared/user_account.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const password = 'Nur-fuer-Tests-123!';
final photo = PhotoSelection(
  name: 'foto.png',
  bytes: base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAFElEQVR4nGOUyfJjwAaYsIoOWgkAqs4A5LMYZpkAAAAASUVORK5CYII=',
  ),
);

AuthSession session({bool admin = false, String token = 'test-session'}) =>
    AuthSession(
      token: token,
      user: UserAccount(
        id: 1,
        username: admin ? 'admin' : 'mitglied',
        displayName: admin ? 'Admin' : 'Mitglied',
        role: admin ? UserRole.admin : UserRole.member,
        isActive: true,
      ),
      expiresAt: DateTime.utc(2099),
    );

http.Response json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget host(FundbueroApi api, {bool gate = false}) => MaterialApp(
  locale: const Locale('de'),
  supportedLocales: const [Locale('de')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: gate
      ? AuthGate(api: api)
      : HomePage(api: api, pickPhoto: () async => photo),
);

void main() {
  final existingItem = {
    'id': 42,
    'title': 'Trainingsjacke',
    'description': 'Schwarze Jacke',
    'location': 'Kabine 2',
    'foundOn': '2026-10-20',
    'category': 'clothing',
    'hasPhoto': false,
  };

  testWidgets(
    'Admin bestätigt Löschen, kann abbrechen und Fehler erneut versuchen',
    (tester) async {
      var deleted = false;
      var attempts = 0;
      final api = FundbueroApi(
        session: session(admin: true),
        client: MockClient((request) async {
          if (request.method == 'DELETE') {
            expect(request.url.path, '/api/items/42');
            expect(request.headers['authorization'], 'Bearer test-session');
            attempts++;
            if (attempts == 1) {
              return json({'error': 'Löschen fehlgeschlagen.'}, 500);
            }
            deleted = true;
            return http.Response('', 204);
          }
          return json(deleted ? [] : [existingItem]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('dauerhaft gelöscht'), findsOneWidget);
      expect(attempts, 0);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text('Fundort: Kabine 2'), findsOneWidget);
      expect(attempts, 0);
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Endgültig löschen'));
      await tester.pumpAndSettle();
      expect(find.text('Löschen fehlgeschlagen.'), findsOneWidget);
      expect(deleted, isFalse);
      await tester.tap(find.text('Endgültig löschen'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Noch keine Fundstücke'), findsOneWidget);
      expect(find.text('Trainingsjacke'), findsNothing);
      expect(find.text('Das Fundstück wurde gelöscht.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Mitglieder sehen keine Löschaktion bei fremden Fundstücken', (
    tester,
  ) async {
    final api = FundbueroApi(
      session: session(),
      client: MockClient(
        (_) async => json([
          {...existingItem, 'createdBy': 2},
        ]),
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Trainingsjacke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trainingsjacke'));
    await tester.pumpAndSettle();
    expect(find.text('Fundort: Kabine 2'), findsOneWidget);
    expect(find.text('Löschen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Fundstück erfordert Foto, sendet Bilddaten und öffnet die Details',
    (tester) async {
      var posts = 0;
      final api = FundbueroApi(
        session: session(),
        client: MockClient((request) async {
          if (request.method == 'GET') return json([]);
          posts++;
          expect(request.headers['authorization'], 'Bearer test-session');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(base64Decode(body['photoBase64'] as String), photo.bytes);
          return json({
            'id': 1,
            ...body,
            'hasPhoto': true,
            'createdBy': 1,
            'creatorName': 'Mitglied',
          }, 201);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine Fundstücke'), findsOneWidget);
      await tester.tap(find.text('Fundstück melden'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speichern'));
      await tester.pumpAndSettle();
      expect(posts, 0);
      expect(find.text('Bitte ein Foto auswählen.'), findsOneWidget);
      await tester.ensureVisible(find.text('Foto auswählen'));
      await tester.tap(find.text('Foto auswählen'));
      await tester.pumpAndSettle();
      expect(find.text('foto.png'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Trainingsjacke',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Schwarze Jacke',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'Kabine 2');
      await tester.tap(find.text('Speichern'));
      await tester.pumpAndSettle();
      expect(posts, 1);
      await tester.ensureVisible(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      expect(find.text('Fundort: Kabine 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Fehlendes Dateiauswahl-Plugin erklärt den nötigen Neustart', (
    tester,
  ) async {
    final api = FundbueroApi(
      session: session(),
      client: MockClient((_) async => json([])),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          api: api,
          pickPhoto: () async => throw MissingPluginException('openFile'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fundstück melden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Foto auswählen'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Die Fotoauswahl ist noch nicht geladen.'),
      findsOneWidget,
    );
    expect(find.text('Die Datei konnte nicht geöffnet werden.'), findsNothing);
    expect(
      find.widgetWithText(OutlinedButton, 'Foto auswählen'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Verbindungsfehler lässt sich erneut versuchen', (tester) async {
    var online = false;
    final api = FundbueroApi(
      session: session(),
      client: MockClient((request) async {
        if (!online) throw http.ClientException('offline');
        return json([]);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    expect(find.textContaining('Keine Verbindung'), findsOneWidget);
    online = true;
    await tester.ensureVisible(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();
    expect(find.text('Noch keine Fundstücke'), findsOneWidget);
  });

  testWidgets('Formular mit Foto passt auf ein Smartphone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FundbueroApi(
      session: session(),
      client: MockClient((_) async => json([])),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fundstück melden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Foto auswählen'));
    await tester.pumpAndSettle();
    expect(find.text('Speichern'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Erstes Admin-Konto einrichten und danach zur normalen Anmeldung abmelden',
    (tester) async {
      final api = FundbueroApi(
        client: MockClient((request) async {
          switch (request.url.path) {
            case '/api/auth/status':
              return json({'needsSetup': true});
            case '/api/auth/setup':
              return json(session(admin: true).toJson(), 201);
            case '/api/items':
              return json([]);
            case '/api/auth/logout':
              return http.Response('', 204);
            default:
              return json({'error': 'Unbekannt'}, 404);
          }
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api, gate: true));
      await tester.pumpAndSettle();
      expect(find.text('Admin-Konto einrichten'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), 'Tim');
      await tester.enterText(find.byType(TextFormField).at(1), 'admin');
      await tester.enterText(find.byType(TextFormField).at(2), password);
      await tester.enterText(find.byType(TextFormField).at(3), password);
      await tester.ensureVisible(find.text('Admin-Konto erstellen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Admin-Konto erstellen'));
      await tester.pumpAndSettle();
      expect(find.text('Admin'), findsOneWidget);
      await tester.tap(find.byTooltip('Abmelden'));
      await tester.pumpAndSettle();
      expect(find.text('Anmelden'), findsOneWidget);
      expect(find.text('Admin-Konto einrichten'), findsNothing);
    },
  );

  testWidgets(
    'Mitglied anmelden ohne Admin-Tab und ohne Abruf der Kontenliste',
    (tester) async {
      var adminRequests = 0;
      final api = FundbueroApi(
        client: MockClient((request) async {
          if (request.url.path.startsWith('/api/admin')) adminRequests++;
          if (request.url.path == '/api/auth/status') {
            return json({'needsSetup': false});
          }
          if (request.url.path == '/api/auth/login') {
            return json(session().toJson());
          }
          return json([]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api, gate: true));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'mitglied');
      await tester.enterText(find.byType(TextFormField).at(1), password);
      await tester.tap(find.text('Anmelden'));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine Fundstücke'), findsOneWidget);
      expect(find.text('Admin'), findsNothing);
      expect(adminRequests, 0);
    },
  );

  testWidgets('Admin legt Konto an und deaktiviert es über die Oberfläche', (
    tester,
  ) async {
    final users = <Map<String, dynamic>>[session(admin: true).user.toJson()];
    var active = true;
    final api = FundbueroApi(
      session: session(admin: true),
      client: MockClient((request) async {
        if (request.url.path == '/api/items') return json([]);
        if (request.method == 'GET') return json(users);
        final data = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.method == 'POST') {
          users.add({
            'id': 2,
            'username': data['username'],
            'displayName': data['displayName'],
            'role': data['role'],
            'isActive': true,
          });
          return json(users.last, 201);
        }
        active = data['isActive'] as bool;
        users[1] = {...users[1], ...data};
        return json(users[1]);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konto anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Neues Mitglied');
    await tester.enterText(find.byType(TextFormField).at(1), 'neuesmitglied');
    await tester.enterText(find.byType(TextFormField).at(2), password);
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Neues Mitglied'), findsOneWidget);
    await tester.tap(find.byTooltip('Konto bearbeiten: neuesmitglied'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(active, false);
    expect(find.textContaining('Deaktiviert'), findsOneWidget);
  });

  testWidgets('Falsches Passwort zeigt Fehler und erhält den Benutzernamen', (
    tester,
  ) async {
    final api = FundbueroApi(
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/status') {
          return json({'needsSetup': false});
        }
        return json({'error': 'Benutzername oder Passwort ist falsch.'}, 401);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api, gate: true));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'mitglied');
    await tester.enterText(find.byType(TextFormField).at(1), 'falsch');
    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();
    expect(find.text('Benutzername oder Passwort ist falsch.'), findsOneWidget);
    expect(find.text('mitglied'), findsOneWidget);
  });

  testWidgets('Abgelaufene Sitzung kehrt zur Anmeldung zurück', (tester) async {
    final api = FundbueroApi(
      session: session(),
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/status') {
          return json({'needsSetup': false});
        }
        return json({'error': 'Bitte erneut anmelden.'}, 401);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api, gate: true));
    await tester.pumpAndSettle();
    expect(find.text('Anmelden'), findsOneWidget);
    expect(find.text('Fundstücke im Verein'), findsNothing);
    expect(api.session, isNull);
  });

  testWidgets('Abgelaufene Sitzung schließt auch offene Kontodialoge', (
    tester,
  ) async {
    final api = FundbueroApi(
      session: session(),
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/status') {
          return json({'needsSetup': false});
        }
        if (request.method == 'GET') return json([]);
        return json({'error': 'Bitte erneut anmelden.'}, 401);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api, gate: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mein Konto'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), password);
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Neues-Passwort-123!',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Neues-Passwort-123!',
    );
    await tester.tap(find.text('Passwort ändern'));
    await tester.pumpAndSettle();
    expect(find.text('Aktuelles Passwort'), findsNothing);
    expect(find.text('Anmelden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Eigenes Passwort ändern erneuert die Sitzung und schließt den Dialog',
    (tester) async {
      final api = FundbueroApi(
        session: session(),
        client: MockClient((request) async {
          if (request.method == 'GET') return json([]);
          expect(request.url.path, '/api/auth/password');
          return json(session(token: 'neue-sitzung').toJson());
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mein Konto'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), password);
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Ganz-neues-Passwort-123!',
      );
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Ganz-neues-Passwort-123!',
      );
      await tester.tap(find.text('Passwort ändern'));
      await tester.pumpAndSettle();
      expect(api.session!.token, 'neue-sitzung');
      expect(find.text('Aktuelles Passwort'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
