import 'package:flutter/material.dart';
import 'package:fundbuero_shared/fund_item.dart';

class ItemFilter {
  const ItemFilter({
    this.query = '',
    this.location = '',
    this.category,
    this.status = 'all',
  });
  final String query;
  final String location;
  final ItemCategory? category;
  final String status;

  bool matches(FundItem item) =>
      '${item.title} ${item.description} ${item.location}'
          .toLowerCase()
          .contains(query.trim().toLowerCase()) &&
      item.location.toLowerCase().contains(location.trim().toLowerCase()) &&
      (category == null || item.category == category) &&
      (status == 'all' || item.status == status);
}

class ItemFilters extends StatefulWidget {
  const ItemFilters({
    super.key,
    required this.onChanged,
    this.showStatus = false,
  });
  final ValueChanged<ItemFilter> onChanged;
  final bool showStatus;
  @override
  State<ItemFilters> createState() => _ItemFiltersState();
}

class _ItemFiltersState extends State<ItemFilters> {
  String _query = '';
  String _location = '';
  ItemCategory? _category;
  String _status = 'all';
  void _changed() {
    setState(() {});
    widget.onChanged(
      ItemFilter(
        query: _query,
        location: _location,
        category: _category,
        status: _status,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        decoration: const InputDecoration(
          labelText: 'Fundstücke suchen',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (value) {
          _query = value;
          _changed();
        },
      ),
      ExpansionTile(
        title: const Text('Filter'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        maintainState: true,
        children: [
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Fundort filtern',
              hintText: 'Zum Beispiel Kabine',
            ),
            onChanged: (value) {
              _location = value;
              _changed();
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _category?.name ?? 'all',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kategorie filtern'),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Alle Kategorien'),
              ),
              for (final category in ItemCategory.values)
                DropdownMenuItem(
                  value: category.name,
                  child: Text(category.label),
                ),
            ],
            onChanged: (value) {
              _category = value == 'all'
                  ? null
                  : ItemCategory.values.byName(value!);
              _changed();
            },
          ),
          if (widget.showStatus) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Status filtern'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('Alle Status')),
                DropdownMenuItem(value: 'open', child: Text('Offen')),
                DropdownMenuItem(
                  value: 'assigned',
                  child: Text('Besitzer gefunden'),
                ),
                DropdownMenuItem(
                  value: 'returned',
                  child: Text('Zurückgegeben'),
                ),
              ],
              onChanged: (value) {
                _status = value!;
                _changed();
              },
            ),
          ],
        ],
      ),
    ],
  );
}
