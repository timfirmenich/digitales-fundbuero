import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';
import 'loading_state.dart';
import 'claim_dialog.dart';
import 'claims_page.dart';
import 'delete_item_dialog.dart';
import 'admin_page.dart';
import 'archive_page.dart';
import 'password_dialog.dart';
import 'photo_selection.dart';
import 'item_card.dart';
import 'item_details_dialog.dart';
import 'item_form.dart';
import 'item_filters.dart';
import 'item_action_dialog.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.api, this.pickPhoto});
  final FundbueroApi? api;
  final PhotoPicker? pickPhoto;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with LoadingState<HomePage> {
  late final FundbueroApi _api = widget.api ?? FundbueroApi();
  List<FundItem> _items = [];
  ItemFilter _filter = const ItemFilter();
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _load() =>
      runLoad(() => _api.listItems(), (items) => _items = items);

  void _selectTab(int index) {
    final previous = _selectedTab;
    setState(() => _selectedTab = index);
    if (index == 0 && previous != 0) _load();
  }

  Future<void> _create() async {
    final item = await showDialog<FundItem>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ItemForm(api: _api, pickPhoto: widget.pickPhoto),
    );
    if (item != null && mounted) {
      setState(() {
        _items = [item, ..._items];
        error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Das Fundstück wurde gespeichert.')),
      );
    }
  }

  Future<void> _edit(FundItem item, BuildContext detailContext) async {
    final changed = await showDialog<FundItem>(
      context: detailContext,
      barrierDismissible: false,
      builder: (_) =>
          ItemForm(api: _api, item: item, pickPhoto: widget.pickPhoto),
    );
    if (changed == null || !mounted) return;
    if (detailContext.mounted) Navigator.pop(detailContext);
    await _load();
  }

  Future<void> _return(FundItem item, BuildContext detailContext) async {
    final changed = await showDialog<bool>(
      context: detailContext,
      barrierDismissible: false,
      builder: (_) => ItemActionDialog(
        title: 'Übergabe bestätigen?',
        message:
            'Bestätige erst nach der tatsächlichen Übergabe von „${item.title}“. Der Eintrag bleibt als zurückgegeben im Archiv erhalten.',
        confirmLabel: 'Als zurückgegeben markieren',
        action: () => _api.markReturned(item.id),
      ),
    );
    if (changed != true || !mounted) return;
    if (detailContext.mounted) Navigator.pop(detailContext);
    await _load();
  }

  Future<void> _delete(FundItem item, BuildContext detailContext) async {
    final deleted = await showDialog<bool>(
      context: detailContext,
      barrierDismissible: false,
      builder: (_) => DeleteItemDialog(api: _api, item: item),
    );
    if (deleted != true || !mounted) return;
    if (detailContext.mounted) Navigator.pop(detailContext);
    setState(() => _items.removeWhere((entry) => entry.id == item.id));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Das Fundstück wurde gelöscht.')),
    );
  }

  Future<void> _claim(FundItem item, BuildContext detailContext) async {
    final sent = await showDialog<bool>(
      context: detailContext,
      barrierDismissible: false,
      builder: (_) => ClaimDialog(api: _api, item: item),
    );
    if (sent != true || !mounted) return;
    if (detailContext.mounted) Navigator.pop(detailContext);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Dein Besitzanspruch wurde gesendet. Den Status findest du unter Ansprüche.',
        ),
      ),
    );
  }

  Future<void> _details(FundItem item) => showDialog<void>(
    context: context,
    builder: (_) => ItemDetailsDialog(
      item: item,
      api: _api,
      onClaim: _claim,
      onEdit: _edit,
      onReturn: _return,
      onDelete: _delete,
    ),
  );

  /// Angaben unter dem Foto in der offenen Fundliste.
  List<Widget> _cardDetails(BuildContext context, FundItem item) => [
    if (item.isAssigned)
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text('Besitzer gefunden'),
      ),
    const SizedBox(height: 16),
    Text(
      item.category.label,
      style: TextStyle(color: Theme.of(context).colorScheme.primary),
    ),
    const SizedBox(height: 12),
    Text(
      item.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleLarge,
    ),
    const SizedBox(height: 8),
    Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis),
    const SizedBox(height: 20),
    Text(item.location, maxLines: 1, overflow: TextOverflow.ellipsis),
    Text(
      displayDate(item.foundOn),
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];

  /// Die offene Fundliste: Kopfbereich, Filter und Kacheln.
  Widget _buildItemList(BuildContext context) {
    final filtered = _items.where(_filter.matches).toList();
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 24,
              runSpacing: 20,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fundstücke im Verein',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Gefundenes melden und verlorene Gegenstände wiederfinden.',
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: loading ? null : _create,
                  icon: const Icon(Icons.add),
                  label: const Text('Fundstück melden'),
                ),
              ],
            ),
            const SizedBox(height: 28),
            ItemFilters(
              onChanged: (filter) => setState(() => _filter = filter),
            ),
            const SizedBox(height: 24),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 40),
                      const SizedBox(height: 12),
                      Text(error!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Erneut versuchen'),
                      ),
                    ],
                  ),
                ),
              )
            else if (filtered.isEmpty)
              Card(
                elevation: 0,
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 56,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.sports_soccer,
                        size: 56,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _items.isEmpty
                            ? 'Noch keine Fundstücke'
                            : 'Keine passenden Fundstücke',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _items.isEmpty
                            ? 'Du hast etwas gefunden? Melde es hier für deinen Verein.'
                            : 'Versuche einen anderen Suchbegriff oder eine andere Kategorie.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Text('${filtered.length} Fundstücke'),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = (constraints.maxWidth / 330).floor().clamp(
                    1,
                    3,
                  );
                  final width =
                      (constraints.maxWidth - (columns - 1) * 16) / columns;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final item in filtered)
                        SizedBox(
                          width: width,
                          child: ItemCard(
                            item: item,
                            api: _api,
                            margin: EdgeInsets.zero,
                            onTap: () => _details(item),
                            children: _cardDetails(context, item),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Die Reiter der Hauptnavigation. Symbol, Beschriftung und angezeigte
  /// Seite stehen je Reiter an einer Stelle, damit Navigationsleiste und
  /// Inhalt nicht auseinanderlaufen und keine Index-Annahmen noetig sind.
  List<_NavTab> get _tabs => [
    _NavTab(Icons.inventory_2_outlined, 'Fundstücke', _buildItemList),
    _NavTab(
      Icons.front_hand_outlined,
      'Ansprüche',
      (context) => ClaimsPage(api: _api, onChanged: _load),
    ),
    if (_isAdmin)
      _NavTab(
        Icons.admin_panel_settings_outlined,
        'Admin',
        (context) => AdminPage(api: _api),
      ),
    if (_isAdmin)
      _NavTab(
        Icons.archive_outlined,
        'Archiv',
        (context) => ArchivePage(api: _api, onOpen: _details),
      ),
    _NavTab(
      Icons.person_search_outlined,
      'Meine Funde',
      (context) => ArchivePage(api: _api, onOpen: _details, mine: true),
    ),
  ];

  bool get _isAdmin => _api.session?.user.isAdmin == true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.inventory_2_outlined),
            SizedBox(width: 12),
            Expanded(child: Text('Fundbüro', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          if (_selectedTab == 0)
            IconButton(
              tooltip: 'Aktualisieren',
              onPressed: loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          if (_api.session != null) ...[
            IconButton(
              tooltip: 'Mein Konto',
              icon: const Icon(Icons.person_outline),
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => PasswordDialog(api: _api),
              ),
            ),
            IconButton(
              tooltip: 'Abmelden',
              icon: const Icon(Icons.logout),
              onPressed: () => _api.logout(),
            ),
          ],
          const SizedBox(width: 12),
        ],
      ),
      bottomNavigationBar: _api.session != null
          ? NavigationBar(
              selectedIndex: _selectedTab,
              onDestinationSelected: (index) => _selectTab(index),
              destinations: [
                for (final tab in _tabs)
                  NavigationDestination(icon: Icon(tab.icon), label: tab.label),
              ],
            )
          : null,
      body: _tabs[_selectedTab.clamp(0, _tabs.length - 1)].build(context),
    );
  }
}

/// Ein Reiter der Hauptnavigation: Symbol, Beschriftung und die Seite,
/// die bei Auswahl angezeigt wird.
class _NavTab {
  const _NavTab(this.icon, this.label, this.build);
  final IconData icon;
  final String label;
  final Widget Function(BuildContext context) build;
}
