import 'package:flutter/material.dart';
import 'package:fundbuero_shared/user_account.dart';

import 'fundbuero_api.dart';

class PasswordDialog extends StatefulWidget {
  const PasswordDialog({super.key, required this.api});
  final FundbueroApi api;
  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.changePassword(_current.text, _next.text);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    String? Function(String?) validator,
  ) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextFormField(
      controller: c,
      enabled: !_busy,
      obscureText: true,
      maxLength: 128,
      decoration: InputDecoration(labelText: label),
      validator: validator,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = widget.api.session?.user;
    if (user == null) return const SizedBox.shrink();
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Mein Konto'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(user.displayName),
                  Text('@${user.username}'),
                  _field(
                    _current,
                    'Aktuelles Passwort',
                    (v) => v == null || v.isEmpty ? 'Bitte ausfüllen.' : null,
                  ),
                  _field(
                    _next,
                    'Neues Passwort',
                    (v) => v == null || v.length < minPasswordLength
                        ? 'Bitte mindestens 12 Zeichen verwenden.'
                        : null,
                  ),
                  _field(
                    _confirm,
                    'Neues Passwort wiederholen',
                    (v) => v != _next.text
                        ? 'Die Passwörter stimmen nicht überein.'
                        : null,
                  ),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Wird gespeichert …' : 'Passwort ändern'),
          ),
        ],
      ),
    );
  }
}
