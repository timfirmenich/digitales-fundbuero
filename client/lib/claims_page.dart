import 'package:flutter/material.dart';
import 'package:fundbuero_shared/ownership_claim.dart';

import 'claim_dialog.dart';
import 'chat_page.dart';
import 'item_action_dialog.dart';
import 'fundbuero_api.dart';
import 'loading_state.dart';
import 'retry_message.dart';
import 'item_form.dart' show displayDate;

class ClaimsPage extends StatefulWidget {
  const ClaimsPage({super.key, required this.api, required this.onChanged});
  final FundbueroApi api;
  final VoidCallback onChanged;

  @override
  State<ClaimsPage> createState() => _ClaimsPageState();
}

class _ClaimsPageState extends State<ClaimsPage> with LoadingState<ClaimsPage> {
  List<OwnershipClaim> _claims = [];
  bool _received = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() {
    setState(() => _claims = []);
    return runLoad(
      () => widget.api.listClaims(received: _received),
      (claims) => _claims = claims,
    );
  }

  Future<void> _review(OwnershipClaim claim, ClaimStatus decision) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          ClaimDialog(api: widget.api, claim: claim, decision: decision),
    );
    if (changed == true && mounted) {
      widget.onChanged();
      await _load();
    }
  }

  Future<void> _return(OwnershipClaim claim) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ItemActionDialog(
        title: 'Übergabe bestätigen?',
        message:
            'Wurde „${claim.itemTitle}“ tatsächlich an ${claim.claimantName} übergeben?',
        confirmLabel: 'Als zurückgegeben markieren',
        action: () => widget.api.markReturned(claim.itemId),
      ),
    );
    if (changed == true && mounted) {
      widget.onChanged();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Besitzansprüche',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          const Text(
            'Verfolge deine gesendeten Ansprüche oder prüfe eingegangene Anfragen zu deinen Fundstücken.',
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Gesendet'),
                selected: !_received,
                onSelected: (_) {
                  _received = false;
                  _load();
                },
              ),
              ChoiceChip(
                label: Text(
                  widget.api.session?.user.isAdmin == true
                      ? 'Alle Anfragen'
                      : 'Empfangen',
                ),
                selected: _received,
                onSelected: (_) {
                  _received = true;
                  _load();
                },
              ),
              IconButton(
                tooltip: 'Anfragen aktualisieren',
                onPressed: loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (error != null)
            RetryMessage(message: error!, onRetry: _load)
          else if (_claims.isEmpty)
            const Text('Noch keine Anfragen vorhanden.')
          else
            for (final claim in _claims)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        claim.itemTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${claim.status.label} · ${displayDate(claim.createdAt.toLocal())}',
                      ),
                      if (_received) Text('Von ${claim.claimantName}'),
                      const SizedBox(height: 16),
                      SelectableText(claim.message),
                      if (claim.reply?.isNotEmpty == true) ...[
                        const SizedBox(height: 12),
                        Text('Antwort: ${claim.reply}'),
                      ],
                      if (claim.returnedAt != null)
                        Text(
                          'Zurückgegeben am: ${displayDate(claim.returnedAt!.toLocal())}',
                        ),
                      if (claim.canConfirmReturn)
                        OutlinedButton(
                          onPressed: () => _return(claim),
                          child: const Text('Übergabe bestätigen'),
                        ),
                      if (claim.reviewerName != null)
                        Text('Bearbeitet von ${claim.reviewerName}'),
                      if (claim.status == ClaimStatus.accepted) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Zur Abholung freigegeben. Bitte die Übergabe mit der einstellenden Person abstimmen.',
                        ),
                        if (claim.canChat) ...[
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ChatPage(api: widget.api, claim: claim),
                              ),
                            ),
                            icon: const Icon(Icons.chat_bubble_outline),
                            label: const Text('Übergabe-Chat öffnen'),
                          ),
                        ],
                      ],
                      if (_received &&
                          claim.canReview &&
                          claim.status == ClaimStatus.pending) ...[
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () =>
                                  _review(claim, ClaimStatus.accepted),
                              icon: const Icon(Icons.check),
                              label: const Text('Annehmen'),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  _review(claim, ClaimStatus.rejected),
                              child: const Text('Ablehnen'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
        ],
      ),
    ),
  );
}
