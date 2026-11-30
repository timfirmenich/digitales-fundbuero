import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fundbuero_client/fundbuero_api.dart';
import 'package:http/testing.dart';

import 'widget_test.dart' show host, json, session;

final item = <String, dynamic>{
  'id': 42,
  'title': 'Trainingsjacke',
  'description': 'Schwarze Jacke',
  'location': 'Kabine 2',
  'foundOn': '2026-10-20',
  'category': 'clothing',
  'hasPhoto': false,
  'createdBy': 2,
};
Map<String, dynamic> claim({bool review = false, String status = 'pending'}) =>
    {
      'id': 7,
      'itemId': 42,
      'itemTitle': 'Trainingsjacke',
      'claimantId': 3,
      'claimantName': 'Alice',
      'message': 'Meine Initialen stehen innen.',
      'status': status,
      'createdAt': '2026-10-27T12:00:00Z',
      'canReview': review,
    };

void main() {
  testWidgets(
    'Mitglied sendet Merkmale und verfolgt den Anspruch ohne Prüfaktionen',
    (tester) async {
      var sent = false;
      final api = FundbueroApi(
        session: session(),
        client: MockClient((req) async {
          if (req.method == 'POST') {
            expect(req.url.path, '/api/items/42/claims');
            expect(req.body, contains('TF innen am Kragen'));
            sent = true;
            return json(claim(), 201);
          }
          if (req.url.path == '/api/claims') {
            expect(req.url.queryParameters['view'], 'sent');
            return json([claim()]);
          }
          return json([item]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Besitzanspruch stellen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anspruch senden'));
      await tester.pumpAndSettle();
      expect(sent, false);
      expect(
        find.text('Bitte mindestens 10 Zeichen eingeben.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextFormField), 'TF innen am Kragen');
      await tester.tap(find.text('Anspruch senden'));
      await tester.pumpAndSettle();
      expect(sent, true);
      await tester.tap(find.text('Ansprüche'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Offen ·'), findsOneWidget);
      expect(find.text('Annehmen'), findsNothing);
      expect(find.text('Ablehnen'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final admin in [false, true]) {
    testWidgets(
      '${admin ? 'Admin' : 'Ersteller'} prüft Ansprüche mit Abbruch, Fehler und Antwort',
      (tester) async {
        var attempts = 0;
        var status = 'pending';
        final api = FundbueroApi(
          session: session(admin: admin),
          client: MockClient((req) async {
            if (req.method == 'PATCH') {
              expect(req.url.path, '/api/claims/7');
              expect(req.body, contains(admin ? 'rejected' : 'accepted'));
              attempts++;
              if (attempts == 1) {
                return json({'error': 'Bitte erneut versuchen.'}, 500);
              }
              status = admin ? 'rejected' : 'accepted';
              return json(claim(review: true, status: status));
            }
            if (req.url.path == '/api/claims') {
              return json(
                req.url.queryParameters['view'] == 'received'
                    ? [
                        {
                          ...claim(review: true, status: status),
                          if (status != 'pending')
                            'reply': 'Dienstag beim Training',
                        },
                      ]
                    : [],
              );
            }
            return json([item]);
          }),
        );
        addTearDown(api.close);
        await tester.pumpWidget(host(api));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ansprüche'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(admin ? 'Alle Anfragen' : 'Empfangen'));
        await tester.pumpAndSettle();
        expect(find.text('Von Alice'), findsOneWidget);
        final action = find.text(admin ? 'Ablehnen' : 'Annehmen');
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        await tester.tap(action);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abbrechen'));
        await tester.pumpAndSettle();
        expect(attempts, 0);
        await tester.tap(action);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField),
          'Dienstag beim Training',
        );
        await tester.tap(find.text('Bestätigen'));
        await tester.pumpAndSettle();
        expect(find.text('Bitte erneut versuchen.'), findsOneWidget);
        await tester.tap(find.text('Bestätigen'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(admin ? 'Abgelehnt ·' : 'Angenommen ·'),
          findsOneWidget,
        );
        expect(find.text('Antwort: Dienstag beim Training'), findsOneWidget);
        expect(find.text('Annehmen'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Eigene und vergebene Fundstücke bieten keine neue Anfrage an', (
    tester,
  ) async {
    final api = FundbueroApi(
      session: session(),
      client: MockClient(
        (_) async => json([
          {...item, 'createdBy': 1},
          {...item, 'id': 43, 'title': 'Schuhe', 'isAssigned': true},
        ]),
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    for (final title in ['Trainingsjacke', 'Schuhe']) {
      await tester.ensureVisible(find.text(title));
      await tester.pumpAndSettle();
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      expect(find.text('Besitzanspruch stellen'), findsNothing);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Anspruchsformular und Übersicht passen auf ein Smartphone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FundbueroApi(
      session: session(),
      client: MockClient(
        (req) async => json(req.url.path == '/api/items' ? [item] : [claim()]),
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Trainingsjacke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trainingsjacke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Besitzanspruch stellen'));
    await tester.pumpAndSettle();
    expect(find.text('Anspruch senden'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ansprüche'));
    await tester.pumpAndSettle();
    expect(find.text('Besitzansprüche'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
