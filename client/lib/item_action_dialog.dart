import 'package:flutter/material.dart';

import 'fundbuero_api.dart';

class ItemActionDialog extends StatefulWidget {
  const ItemActionDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.action,
  });
  final String title;
  final String message;
  final String confirmLabel;
  final Future<void> Function() action;
  @override
  State<ItemActionDialog> createState() => _ItemActionDialogState();
}

class _ItemActionDialogState extends State<ItemActionDialog> {
  bool _busy = false;
  String? _error;
  Future<void> _confirm() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.action();
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.message),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _busy ? null : _confirm,
          child: Text(_busy ? 'Wird gespeichert …' : widget.confirmLabel),
        ),
      ],
    ),
  );
}
