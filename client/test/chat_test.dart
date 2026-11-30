import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fundbuero_client/fundbuero_api.dart';
import 'package:http/testing.dart';

import 'claims_test.dart' show claim;
import 'widget_test.dart' show host, json, session;

Map<String, dynamic> acceptedClaim({bool canChat = true}) => {
  ...claim(status: 'accepted'),
  'canChat': canChat,
  'creatorId': 2,
  'creatorName': 'Tim',
  'claimantId': 1,
};
Map<String, dynamic> message(int id, int sender, String text) => {
  'id': id,
  'claimId': 7,
  'senderId': sender,
  'senderName': sender == 1 ? 'Mitglied' : 'Tim',
  'text': text,
  'createdAt': '2026-10-27T12:00:00Z',
};
Future<void> openChat(WidgetTester tester) async {
  await tester.tap(find.text('Ansprüche'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Übergabe-Chat öffnen'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Übergabe-Chat öffnen'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Verspätete Sendebestätigung stellt einen gelöschten Chat nicht wieder her',
    (tester) async {
      final pendingSend = Completer<http.Response>();
      var removed = false;
      final api = FundbueroApi(
        session: session(),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/messages')) {
            if (request.method == 'POST') {
              return pendingSend.future;
            }
            if (removed) {
              return json({'error': 'Chat nicht mehr verfügbar.'}, 404);
            }
            return json([message(1, 2, 'Alte Nachricht')]);
          }
          return json(
            request.url.path == '/api/claims' ? [acceptedClaim()] : [],
          );
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await openChat(tester);
      await tester.enterText(find.byType(TextField), 'Neue Nachricht');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nachricht senden'));
      await tester.pump(const Duration(milliseconds: 100));
      removed = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 100));
      pendingSend.complete(json(message(2, 1, 'Neue Nachricht'), 201));
      await tester.pumpAndSettle();
      expect(
        find.text('Dieser Chat ist nicht mehr verfügbar.'),
        findsOneWidget,
      );
      expect(find.byType(SelectableText), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Neue Nachricht',
      );
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Chat erhält Entwurf bei Sendefehler, holt ungelesene Nachrichten nach und stoppt nach Schließen',
    (tester) async {
      var attempts = 0;
      var incoming = false;
      var reads = 0;
      final history = <Map<String, dynamic>>[];
      final api = FundbueroApi(
        session: session(),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/messages')) {
            if (request.method == 'POST') {
              attempts++;
              if (attempts == 1) {
                return json({'error': 'Senden fehlgeschlagen.'}, 500);
              }
              history.addAll([
                message(2, 2, 'Am Vereinsheim?'),
                message(3, 1, 'Dienstag um 18 Uhr passt mir.'),
              ]);
              return json(history.last, 201);
            }
            reads++;
            if (incoming && history.length == 2) {
              history.add(message(4, 2, 'Ja, bis Dienstag!'));
            }
            final after = int.parse(request.url.queryParameters['after']!);
            return json(
              history.where((m) => (m['id'] as int) > after).toList(),
            );
          }
          return json(
            request.url.path == '/api/claims' ? [acceptedClaim()] : [],
          );
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await openChat(tester);
      expect(find.text('Privater Chat mit Tim'), findsOneWidget);
      expect(find.textContaining('Noch keine Nachrichten.'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton &&
                    widget.tooltip == 'Nachricht senden',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byType(TextField),
        'Dienstag um 18 Uhr passt mir.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nachricht senden'));
      await tester.pumpAndSettle();
      expect(find.text('Senden fehlgeschlagen.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Dienstag um 18 Uhr passt mir.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nachricht senden'));
      await tester.pumpAndSettle();
      expect(find.text('Am Vereinsheim?'), findsOneWidget);
      expect(find.text('Dienstag um 18 Uhr passt mir.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      incoming = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Ja, bis Dienstag!'), findsOneWidget);
      expect(find.text('Dienstag um 18 Uhr passt mir.'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      final previousReads = reads;
      await tester.pump(const Duration(seconds: 8));
      expect(reads, previousReads);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Chat bleibt für offene Ansprüche und unbeteiligte Admins verborgen',
    (tester) async {
      final api = FundbueroApi(
        session: session(admin: true),
        client: MockClient(
          (request) async => json(
            request.url.path == '/api/claims'
                ? [
                    acceptedClaim(canChat: false),
                    {...claim(), 'canChat': false},
                  ]
                : [],
          ),
        ),
      );
      addTearDown(api.close);
      await tester.pumpWidget(host(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ansprüche'));
      await tester.pumpAndSettle();
      expect(find.text('Übergabe-Chat öffnen'), findsNothing);
    },
  );

  testWidgets('Abgelaufene Sitzung schließt den geöffneten Chat', (
    tester,
  ) async {
    var expired = false;
    final api = FundbueroApi(
      session: session(),
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/status') {
          return json({'needsSetup': false});
        }
        if (request.url.path.endsWith('/messages')) {
          return expired
              ? json({'error': 'Bitte erneut anmelden.'}, 401)
              : json([]);
        }
        return json(request.url.path == '/api/claims' ? [acceptedClaim()] : []);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api, gate: true));
    await tester.pumpAndSettle();
    await openChat(tester);
    expired = true;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Anmelden'), findsOneWidget);
    expect(find.text('Übergabe-Chat'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chat passt auf ein Smartphone mit eingeblendeter Tastatur', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final api = FundbueroApi(
      session: session(),
      client: MockClient(
        (request) async => json(
          request.url.path.endsWith('/messages')
              ? [message(1, 2, 'Treffen morgen am Vereinsheim?')]
              : request.url.path == '/api/claims'
              ? [acceptedClaim()]
              : [],
        ),
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(host(api));
    await tester.pumpAndSettle();
    await openChat(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ja, um 18 Uhr.');
    expect(find.byTooltip('Nachricht senden').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
