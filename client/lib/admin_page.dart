import 'package:flutter/material.dart';
import 'package:fundbuero_shared/user_account.dart';

import 'fundbuero_api.dart';
import 'loading_state.dart';
import 'retry_message.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.api});
  final FundbueroApi api;
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> with LoadingState<AdminPage> {
  List<UserAccount> _users = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() =>
      runLoad(() => widget.api.listUsers(), (users) => _users = users);

  Future<void> _edit([UserAccount? user]) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountForm(api: widget.api, user: user),
    );
    if (changed == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              Text(
                'Konten verwalten',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              FilledButton.icon(
                onPressed: loading ? null : () => _edit(),
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Konto anlegen'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Erstelle Vereinskonten und verwalte Rollen und Zugänge.'),
          const SizedBox(height: 24),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (error != null)
            RetryMessage(message: error!, onRetry: _load)
          else ...[
            Row(
              children: [
                Expanded(child: Text('${_users.length} Konten')),
                IconButton(
                  onPressed: _load,
                  tooltip: 'Konten aktualisieren',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            for (final user in _users)
              Card(
                child: ListTile(
                  leading: Icon(
                    user.isActive
                        ? (user.isAdmin
                              ? Icons.admin_panel_settings_outlined
                              : Icons.person_outline)
                        : Icons.person_off_outlined,
                  ),
                  title: Text(
                    user.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '@${user.username} · ${user.role.label}${user.isActive ? ' · Aktiv' : ' · Deaktiviert'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    onPressed: () => _edit(user),
                    tooltip: 'Konto bearbeiten: ${user.username}',
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ),
              ),
          ],
        ],
      ),
    ),
  );
}

class AccountForm extends StatefulWidget {
  const AccountForm({super.key, required this.api, this.user});
  final FundbueroApi api;
  final UserAccount? user;
  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final _form = GlobalKey<FormState>();
  late final _username = TextEditingController(
    text: widget.user?.username ?? '',
  );
  late final _name = TextEditingController(
    text: widget.user?.displayName ?? '',
  );
  final _password = TextEditingController();
  late UserRole _role = widget.user?.role ?? UserRole.member;
  late bool _active = widget.user?.isActive ?? true;
  bool _busy = false;
  String? _error;
  bool get _self => widget.user?.id == widget.api.session?.user.id;

  @override
  void dispose() {
    _username.dispose();
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.user == null) {
        await widget.api.createUser(
          username: _username.text.trim(),
          displayName: _name.text.trim(),
          password: _password.text,
          role: _role,
        );
      } else {
        await widget.api.updateUser(
          id: widget.user!.id,
          displayName: _name.text.trim(),
          role: _role,
          isActive: _active,
          password: _password.text.isEmpty ? null : _password.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(widget.user == null ? 'Konto anlegen' : 'Konto bearbeiten'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Bitte ausfüllen.' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _username,
                  enabled: !_busy && widget.user == null,
                  maxLength: 40,
                  decoration: const InputDecoration(labelText: 'Benutzername'),
                  validator: (v) =>
                      v == null ||
                          !RegExp(r'^[a-zA-Z0-9._-]{3,40}$').hasMatch(v.trim())
                      ? '3 bis 40 Zeichen: Buchstaben, Zahlen, Punkt, - oder _.'
                      : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<UserRole>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Rolle'),
                  items: [
                    for (final role in UserRole.values)
                      DropdownMenuItem(value: role, child: Text(role.label)),
                  ],
                  onChanged: _busy || _self
                      ? null
                      : (value) => setState(() => _role = value!),
                ),
                if (widget.user != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Zugang aktiv'),
                    value: _active,
                    onChanged: _busy || _self
                        ? null
                        : (value) => setState(() => _active = value),
                  ),
                if (!_self) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: true,
                    maxLength: 128,
                    decoration: InputDecoration(
                      labelText: widget.user == null
                          ? 'Startpasswort'
                          : 'Neues Passwort',
                      helperText: widget.user == null
                          ? 'Mindestens 12 Zeichen'
                          : 'Leer lassen, um das Passwort beizubehalten',
                    ),
                    validator: (v) {
                      if (widget.user != null && (v == null || v.isEmpty)) {
                        return null;
                      }
                      return v == null || v.length < minPasswordLength
                          ? 'Bitte mindestens 12 Zeichen verwenden.'
                          : null;
                    },
                  ),
                ],
                if (_self)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text(
                      'Dein eigenes Passwort kannst du unter Mein Konto ändern.',
                    ),
                  ),
                if (widget.user != null && !_self)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Bei einer Rollenänderung, Sperrung oder einem neuen Passwort wird das Konto abgemeldet.',
                    ),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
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
          child: Text(_busy ? 'Wird gespeichert …' : 'Speichern'),
        ),
      ],
    ),
  );
}
