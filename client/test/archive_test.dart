import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fundbuero_client/fundbuero_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'claims_test.dart' show item, claim;
import 'widget_test.dart' show host, json, session;

void main() {
  testWidgets(
    'Annahme entfernt Eintrag aus offenen Fundstücken; Admin öffnet und löscht ihn im Archiv',
    (tester) async {
      var accepted = false;
      var deleted = false;
      final api = FundbueroApi(
        session: session(admin: true),
        client: MockClient((req) async {
          if (req.method == 'PATCH') {
            accepted = true;
            return json(claim(review: true, status: 'accepted'));
          }
          if (req.method == 'DELETE') {
            deleted = true;
            return http.Response('', 204);
          }
          if (req.url.path == '/api/claims') {
            return json(
              req.url.queryParameters['view'] == 'received'
                  ? [
                      claim(
                        review: true,
                        status: accepted ? 'accepted' : 'pending',
                      ),
                    ]
                  : [],
            );
          }
          expect(req.url.path, '/api/items');
          if (req.url.queryParameters['view'] == 'archive') {
            return json(
              accepted && !deleted
                  ? [
                      {
                        ...item,
                        'isAssigned': true,
                        'creatorName': 'Tim Firmenich',
                        'ownerName': 'Alice',
                      },
                    ]
                  : [],
            );
          }
          return json(accepted ? [] : [item]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      expect(find.text('Trainingsjacke'), findsOneWidget);
      await tester.tap(find.text('Ansprüche'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alle Anfragen'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Annehmen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annehmen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bestätigen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fundstücke'));
      await tester.pumpAndSettle();
      expect(find.text('Trainingsjacke'), findsNothing);
      expect(find.text('Noch keine Fundstücke'), findsOneWidget);
      await tester.tap(find.text('Archiv'));
      await tester.pumpAndSettle();
      expect(find.text('Trainingsjacke'), findsOneWidget);
      expect(find.text('1 archivierte Fundstücke'), findsOneWidget);
      expect(find.text('Eingestellt von: Tim Firmenich'), findsOneWidget);
      expect(find.text('Besitzer: Alice'), findsOneWidget);
      expect(find.text('Fundstück melden'), findsNothing);
      await tester.ensureVisible(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      expect(find.text('Besitzanspruch stellen'), findsNothing);
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Endgültig löschen'));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine archivierten Fundstücke.'), findsOneWidget);
      expect(find.text('Trainingsjacke'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Testreset lässt sich abbrechen, nach Fehler wiederholen und zeigt das Fundstück wieder offen',
    (tester) async {
      var reset = false;
      var attempts = 0;
      final api = FundbueroApi(
        session: session(admin: true),
        client: MockClient((request) async {
          if (request.method == 'POST') {
            expect(request.url.path, '/api/items/42/reset');
            attempts++;
            if (attempts == 1) {
              return json({'error': 'Zurücksetzen fehlgeschlagen.'}, 500);
            }
            reset = true;
            return json({...item, 'isAssigned': false});
          }
          return json(
            request.url.queryParameters['view'] == 'archive'
                ? (reset
                      ? []
                      : [
                          {...item, 'isAssigned': true},
                        ])
                : (reset ? [item] : []),
          );
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archiv'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Für Test zurücksetzen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Für Test zurücksetzen'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Alle Besitzansprüche und Chatnachrichten'),
        findsOneWidget,
      );
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(attempts, 0);
      await tester.tap(find.text('Für Test zurücksetzen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zurücksetzen'));
      await tester.pumpAndSettle();
      expect(find.text('Zurücksetzen fehlgeschlagen.'), findsOneWidget);
      await tester.tap(find.text('Zurücksetzen'));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine archivierten Fundstücke.'), findsOneWidget);
      await tester.tap(find.text('Fundstücke'));
      await tester.pumpAndSettle();
      expect(find.text('Trainingsjacke'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Archivfehler lässt sich erneut laden und leeres Archiv wird erklärt',
    (tester) async {
      var online = false;
      final api = FundbueroApi(
        session: session(admin: true),
        client: MockClient((req) async {
          if (req.url.queryParameters['view'] == 'archive' && !online) {
            return json({'error': 'Archiv konnte nicht geladen werden.'}, 500);
          }
          return json([]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archiv'));
      await tester.pumpAndSettle();
      expect(find.text('Archiv konnte nicht geladen werden.'), findsOneWidget);
      online = true;
      await tester.tap(find.text('Erneut versuchen'));
      await tester.pumpAndSettle();
      expect(find.text('Noch keine archivierten Fundstücke.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mitglieder haben keinen Archiv-Tab und rufen das Archiv nicht ab',
    (tester) async {
      var archiveRequests = 0;
      final api = FundbueroApi(
        session: session(),
        client: MockClient((req) async {
          if (req.url.queryParameters['view'] == 'archive') archiveRequests++;
          return json([]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      expect(find.text('Archiv'), findsNothing);
      expect(archiveRequests, 0);
    },
  );

  testWidgets('Admin-Archiv passt auf einen Smartphone-Bildschirm', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FundbueroApi(
      session: session(admin: true),
      client: MockClient(
        (req) async => json(
          req.url.queryParameters['view'] == 'archive'
              ? [
                  {
                    ...item,
                    'isAssigned': true,
                    'creatorName': 'Tim Firmenich',
                    'ownerName': 'Alice',
                  },
                ]
              : [],
        ),
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archiv'));
    await tester.pumpAndSettle();
    expect(find.text('Trainingsjacke'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
