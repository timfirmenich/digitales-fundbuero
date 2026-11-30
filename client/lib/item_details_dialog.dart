import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';
import 'item_form.dart' show displayDate;
import 'item_photo.dart';

/// Aktion auf einem Fundstück. Der übergebene Kontext ist der des Dialogs,
/// damit die aufrufende Seite ihn nach Erfolg schließen kann.
typedef ItemAction = Future<void> Function(FundItem item, BuildContext context);

/// Detailansicht eines Fundstücks mit den Aktionen, die der angemeldeten
/// Person erlaubt sind. Welche Schaltflächen sichtbar sind, ist eine
/// Bedienungshilfe; verbindlich prüft der Server.
class ItemDetailsDialog extends StatelessWidget {
  const ItemDetailsDialog({
    super.key,
    required this.item,
    required this.api,
    required this.onClaim,
    required this.onEdit,
    required this.onReturn,
    required this.onDelete,
  });

  final FundItem item;
  final FundbueroApi api;
  final ItemAction onClaim;
  final ItemAction onEdit;
  final ItemAction onReturn;
  final ItemAction onDelete;

  bool get _manages {
    final user = api.session?.user;
    return user != null && (user.isAdmin || item.createdBy == user.id);
  }

  bool get _canClaim {
    final user = api.session?.user;
    return user != null && item.createdBy != user.id && !item.isAssigned;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(item.title),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(child: _facts(context)),
    ),
    actions: _actions(context),
  );

  Widget _facts(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      ItemPhoto(item: item, api: api, height: 240),
      const SizedBox(height: 16),
      Text(item.category.label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 16),
      Text(item.description),
      const SizedBox(height: 24),
      Text('Fundort: ${item.location}'),
      Text('Gefunden am: ${displayDate(item.foundOn)}'),
      if (item.creatorName != null)
        Text('Eingestellt von: ${item.creatorName}'),
      if (item.isAssigned && item.ownerName != null)
        Text('Besitzer: ${item.ownerName}'),
      Text('Status: ${item.statusLabel}'),
      if (item.returnedAt != null)
        Text('Zurückgegeben am: ${displayDate(item.returnedAt!.toLocal())}'),
      if (item.isAssigned) ...[
        const SizedBox(height: 16),
        const Text(
          'Für dieses Fundstück wurde bereits ein Anspruch angenommen.',
        ),
      ],
    ],
  );

  List<Widget> _actions(BuildContext context) => [
    if (_canClaim)
      FilledButton.icon(
        onPressed: () => onClaim(item, context),
        icon: const Icon(Icons.front_hand_outlined),
        label: const Text('Besitzanspruch stellen'),
      ),
    if (_manages && !item.isAssigned)
      TextButton.icon(
        onPressed: () => onEdit(item, context),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Bearbeiten'),
      ),
    if (_manages && item.isAssigned && item.returnedAt == null)
      FilledButton(
        onPressed: () => onReturn(item, context),
        child: const Text('Übergabe bestätigen'),
      ),
    if (_manages)
      TextButton.icon(
        onPressed: () => onDelete(item, context),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Löschen'),
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
      ),
    TextButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('Schließen'),
    ),
  ];
}
