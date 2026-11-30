import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';
import 'loading_state.dart';
import 'retry_message.dart';
import 'item_form.dart' show displayDate;
import 'item_card.dart';
import 'item_filters.dart';

class ArchivePage extends StatefulWidget {
  const ArchivePage({
    super.key,
    required this.api,
    required this.onOpen,
    this.mine = false,
  });
  final FundbueroApi api;
  final bool mine;
  final Future<void> Function(FundItem) onOpen;

  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage>
    with LoadingState<ArchivePage> {
  List<FundItem> _items = [];
  ItemFilter _filter = const ItemFilter();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => runLoad(
    () => widget.api.listItems(
      view: widget.mine ? ItemView.mine : ItemView.archive,
    ),
    (items) => _items = items,
  );

  Future<void> _open(FundItem item) async {
    await widget.onOpen(item);
    if (mounted) await _load();
  }

  Future<void> _reset(FundItem item) async {
    var busy = false;
    String? error;
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => PopScope(
          canPop: !busy,
          child: AlertDialog(
            title: const Text('Für Test zurücksetzen?'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alle Besitzansprüche und Chatnachrichten zu „${item.title}“ werden dauerhaft gelöscht. Das Fundstück und sein Foto bleiben erhalten und erscheinen wieder in der offenen Liste.',
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy
                    ? null
                    : () => Navigator.pop(dialogContext, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        update(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await widget.api.resetItem(item.id);
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext, true);
                          }
                        } on ApiException catch (e) {
                          if (dialogContext.mounted) {
                            update(() => error = e.message);
                          }
                        } finally {
                          if (dialogContext.mounted) update(() => busy = false);
                        }
                      },
                child: Text(busy ? 'Wird zurückgesetzt …' : 'Zurücksetzen'),
              ),
            ],
          ),
        ),
      ),
    );
    if (changed == true && mounted) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Fundstück zurückgesetzt. Es steht wieder unter Fundstücke bereit.',
            ),
          ),
        );
      }
    }
  }

  /// Angaben unter dem Foto im Archiv und unter „Meine Funde".
  List<Widget> _cardDetails(BuildContext context, FundItem item) => [
    const SizedBox(height: 16),
    Text(item.title, style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    Text(item.statusLabel),
    Text('Eingestellt von: ${item.creatorName ?? 'Nicht zugeordnet'}'),
    Text('Besitzer: ${item.ownerName ?? 'Unbekannt'}'),
    const SizedBox(height: 8),
    Text(item.description, maxLines: 3, overflow: TextOverflow.ellipsis),
    Text('${item.location} · ${displayDate(item.foundOn)}'),
    const SizedBox(height: 12),
    if (!widget.mine)
      OutlinedButton.icon(
        onPressed: () => _reset(item),
        icon: const Icon(Icons.restart_alt),
        label: const Text('Für Test zurücksetzen'),
      ),
  ];

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.mine ? 'Meine Fundstücke' : 'Archiv',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              IconButton(
                onPressed: loading ? null : _load,
                tooltip: widget.mine
                    ? 'Meine Funde aktualisieren'
                    : 'Archiv aktualisieren',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.mine
                ? 'Deine offenen, zugeordneten und zurückgegebenen Fundstücke.'
                : 'Diese Fundstücke haben ihren Besitzer gefunden. Ihr Besitzanspruch wurde angenommen.',
          ),
          const SizedBox(height: 16),
          ItemFilters(
            showStatus: true,
            onChanged: (filter) => setState(() => _filter = filter),
          ),
          const SizedBox(height: 24),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (error != null)
            RetryMessage(message: error!, onRetry: _load)
          else if (_items.isEmpty)
            Text(
              widget.mine
                  ? 'Du hast noch keine Fundstücke eingestellt.'
                  : 'Noch keine archivierten Fundstücke.',
            )
          else ...[
            Text(
              widget.mine
                  ? '${_items.length} eigene Fundstücke'
                  : '${_items.length} archivierte Fundstücke',
            ),
            const SizedBox(height: 12),
            if (!_items.any(_filter.matches))
              const Text('Keine passenden Fundstücke.'),
            for (final item in _items.where(_filter.matches))
              ItemCard(
                item: item,
                api: widget.api,
                onTap: () => _open(item),
                children: _cardDetails(context, item),
              ),
          ],
        ],
      ),
    ),
  );
}
