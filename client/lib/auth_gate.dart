import 'package:flutter/material.dart';
import 'package:fundbuero_shared/user_account.dart';

import 'fundbuero_api.dart';
import 'loading_state.dart';
import 'home_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.api});
  final FundbueroApi? api;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with LoadingState<AuthGate> {
  late final FundbueroApi _api = widget.api ?? FundbueroApi();
  bool _setup = false;

  @override
  void initState() {
    super.initState();
    _api.onSessionChanged = () {
      if (_api.session != null) _setup = false;
      if (mounted) {
        if (_api.session == null) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
        setState(() {});
      }
    };
    _load();
  }

  Future<void> _load() =>
      runLoad(() => _api.needsSetup(), (setup) => _setup = setup);

  @override
  void dispose() {
    _api.onSessionChanged = null;
    if (widget.api == null) _api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_api.session != null) return HomePage(api: _api);
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _load,
                  child: const Text('Erneut versuchen'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return LoginPage(api: _api, needsSetup: _setup);
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.api, required this.needsSetup});
  final FundbueroApi api;
  final bool needsSetup;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late bool _setup = widget.needsSetup;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_username, _name, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_setup) {
        await widget.api.setup(
          _username.text.trim(),
          _name.text.trim(),
          _password.text,
        );
      } else {
        await widget.api.signIn(_username.text.trim(), _password.text);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Digitales Fundbüro')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        _setup
                            ? Icons.admin_panel_settings_outlined
                            : Icons.lock_outline,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _setup
                            ? 'Admin-Konto einrichten'
                            : 'Willkommen im Fundbüro',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _setup
                            ? 'Lege das erste Admin-Konto für deinen Verein an. Weitere Konten kannst du anschließend im Admin-Tab erstellen.'
                            : 'Melde dich mit deinem Vereinskonto an. Zugangsdaten erhältst du von einem Admin.',
                      ),
                      const SizedBox(height: 24),
                      if (_setup) ...[
                        TextFormField(
                          controller: _name,
                          enabled: !_busy,
                          maxLength: 80,
                          decoration: const InputDecoration(labelText: 'Name'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Bitte einen Namen eingeben.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _username,
                        enabled: !_busy,
                        autofillHints: const [AutofillHints.username],
                        maxLength: 40,
                        decoration: const InputDecoration(
                          labelText: 'Benutzername',
                        ),
                        validator: (v) =>
                            v == null ||
                                !RegExp(r'^[a-zA-Z0-9._-]{3,40}$')
                                    .hasMatch(v.trim())
                            ? '3 bis 40 Zeichen: Buchstaben, Zahlen, Punkt, - oder _.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: !_showPassword,
                        maxLength: 128,
                        autofillHints: [
                          _setup
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        decoration: InputDecoration(
                          labelText: 'Passwort',
                          helperText: _setup ? 'Mindestens 12 Zeichen' : null,
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? 'Passwort verbergen'
                                : 'Passwort anzeigen',
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                        validator: (v) =>
                            v == null ||
                                v.isEmpty ||
                                (_setup && v.length < minPasswordLength)
                            ? (_setup
                                  ? 'Bitte mindestens 12 Zeichen verwenden.'
                                  : 'Bitte das Passwort eingeben.')
                            : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      if (_setup) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirm,
                          enabled: !_busy,
                          obscureText: true,
                          maxLength: 128,
                          decoration: const InputDecoration(
                            labelText: 'Passwort wiederholen',
                          ),
                          validator: (v) => v != _password.text
                              ? 'Die Passwörter stimmen nicht überein.'
                              : null,
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        if (_setup)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _setup = false;
                                    _error = null;
                                  }),
                            child: const Text('Zur Anmeldung'),
                          ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _busy
                              ? 'Bitte warten …'
                              : (_setup ? 'Admin-Konto erstellen' : 'Anmelden'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
