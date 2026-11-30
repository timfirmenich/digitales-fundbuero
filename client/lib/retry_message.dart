import 'package:flutter/material.dart';

/// Fehlermeldung einer fehlgeschlagenen Anfrage mit Schaltfläche zum
/// erneuten Versuch. Wird von den Seiten verwendet, die ihren Inhalt über
/// [LoadingState] laden.
class RetryMessage extends StatelessWidget {
  const RetryMessage({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(message),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: onRetry, child: const Text('Erneut versuchen')),
    ],
  );
}
