import 'package:flutter/material.dart';

import 'fundbuero_api.dart';

/// Gemeinsamer Lade- und Fehlerzustand für Seiten, die ihren Inhalt beim
/// Öffnen und beim Aktualisieren über die API holen.
///
/// Nimmt den Seiten drei wiederkehrende Pflichten ab: den Zustand vor und nach
/// der Anfrage zu setzen, `ApiException` in eine anzeigbare Meldung zu
/// übersetzen und vor jedem `setState` zu prüfen, ob die Seite überhaupt noch
/// im Baum hängt. Zusätzlich wird jede Anfrage durchnummeriert: Trifft die
/// Antwort eines überholten Aufrufs ein, wird sie verworfen, damit ein langsamer
/// erster Abruf ein neueres Ergebnis nicht überschreibt.
mixin LoadingState<T extends StatefulWidget> on State<T> {
  /// true, solange eine Anfrage läuft.
  bool loading = true;

  /// Meldung der letzten fehlgeschlagenen Anfrage, sonst null.
  String? error;

  int _request = 0;

  /// Holt Daten über [fetch] und übergibt das Ergebnis an [apply].
  /// [apply] läuft bereits innerhalb von `setState`.
  Future<void> runLoad<R>(
    Future<R> Function() fetch,
    void Function(R value) apply,
  ) async {
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final value = await fetch();
      if (_isCurrent(request)) setState(() => apply(value));
    } on ApiException catch (e) {
      if (_isCurrent(request)) setState(() => error = e.message);
    } finally {
      if (_isCurrent(request)) setState(() => loading = false);
    }
  }

  bool _isCurrent(int request) => mounted && request == _request;
}
