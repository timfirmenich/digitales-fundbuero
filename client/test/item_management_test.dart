import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fundbuero_client/fundbuero_api.dart';
import 'package:http/testing.dart';

import 'claims_test.dart' show item;
import 'widget_test.dart' show host, json, session;

void main() {
  testWidgets('Ersteller bearbeitet eigenen Eintrag ohne neues Foto', (
    tester,
  ) async {
    var data = {...item, 'createdBy': 1};
    final api = FundbueroApi(
      session: session(),
      client: MockClient((request) async {
        if (request.method == 'PATCH') {
          expect(request.url.path, '/api/items/42');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('photoBase64'), false);
          data = {...data, ...body};
          return json(data);
        }
        return json([data]);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Trainingsjacke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trainingsjacke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bearbeiten'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Blaue Trainingsjacke',
    );
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Blaue Trainingsjacke'), findsOneWidget);
    expect(find.text('Bitte ein Foto auswählen.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Eigene Übersicht filtert Fundort und Status und bestätigt tatsächliche Übergabe',
    (tester) async {
      var returned = false;
      final api = FundbueroApi(
        session: session(),
        client: MockClient((request) async {
          if (request.method == 'POST') {
            expect(request.url.path, '/api/items/42/return');
            returned = true;
            return json({
              ...item,
              'createdBy': 1,
              'isAssigned': true,
              'returnedAt': '2026-11-30T12:00:00Z',
            });
          }
          return json(
            request.url.queryParameters['view'] == 'mine'
                ? [
                    {
                      ...item,
                      'createdBy': 1,
                      'isAssigned': true,
                      if (returned) 'returnedAt': '2026-11-30T12:00:00Z',
                    },
                    {
                      ...item,
                      'id': 43,
                      'title': 'Fußball',
                      'createdBy': 1,
                      'location': 'Sportplatz',
                      'category': 'equipment',
                    },
                  ]
                : [],
          );
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meine Funde'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'Kabine');
      await tester.ensureVisible(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.text('Fußball'), findsNothing);
      await tester.ensureVisible(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trainingsjacke'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übergabe bestätigen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(returned, false);
      await tester.tap(find.text('Übergabe bestätigen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Als zurückgegeben markieren'));
      await tester.pumpAndSettle();
      expect(returned, true);
      await tester.ensureVisible(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<String>).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offen').last);
      await tester.pumpAndSettle();
      expect(find.text('Trainingsjacke'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
