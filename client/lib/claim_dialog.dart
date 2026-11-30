import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';
import 'package:fundbuero_shared/ownership_claim.dart';

import 'fundbuero_api.dart';

class ClaimDialog extends StatefulWidget {
  const ClaimDialog({
    super.key,
    required this.api,
    this.item,
    this.claim,
    this.decision,
  }) : assert(
         (item != null && claim == null && decision == null) ||
             (item == null && claim != null && decision != null),
       );
  final FundbueroApi api;
  final FundItem? item;
  final OwnershipClaim? claim;
  final ClaimStatus? decision;

  @override
  State<ClaimDialog> createState() => _ClaimDialogState();
}

class _ClaimDialogState extends State<ClaimDialog> {
  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  bool _busy = false;
  String? _error;
  bool get _creating => widget.item != null;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_creating) {
        await widget.api.createClaim(widget.item!.id, _message.text.trim());
      } else {
        await widget.api.reviewClaim(
          widget.claim!.id,
          widget.decision!,
          _message.text.trim(),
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
      title: Text(
        _creating
            ? 'Besitzanspruch stellen'
            : 'Anspruch ${widget.decision == ClaimStatus.accepted ? 'annehmen' : 'ablehnen'}?',
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _creating ? widget.item!.title : widget.claim!.itemTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Text(
                  _creating
                      ? 'Woran erkennst du deinen Gegenstand? Deine Nachricht sehen nur du, die einstellende Person und Admins.'
                      : 'Anfrage von ${widget.claim!.claimantName}: ${widget.claim!.message}',
                ),
                if (!_creating && widget.decision == ClaimStatus.accepted) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Andere offene Ansprüche zu diesem Fundstück werden abgelehnt. Die Annahme gibt den Gegenstand zur Abholung frei.',
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _message,
                  enabled: !_busy,
                  maxLength: _creating ? 2000 : 1000,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(
                    labelText: _creating
                        ? 'Erkennungsmerkmale'
                        : 'Antwort (optional)',
                    hintText: _creating
                        ? 'Zum Beispiel Initialen, Größe oder besondere Merkmale'
                        : 'Zum Beispiel Hinweise zur Abholung',
                  ),
                  validator: (value) =>
                      _creating && (value?.trim().length ?? 0) < 10
                      ? 'Bitte mindestens 10 Zeichen eingeben.'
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
          child: Text(
            _busy
                ? 'Wird gespeichert …'
                : (_creating ? 'Anspruch senden' : 'Bestätigen'),
          ),
        ),
      ],
    ),
  );
}
