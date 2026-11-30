import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';
import 'photo_selection.dart';
import 'item_photo.dart';

String displayDate(DateTime date) =>
    dateOnly(date).split('-').reversed.join('.');

class ItemForm extends StatefulWidget {
  const ItemForm({super.key, required this.api, this.pickPhoto, this.item});
  final FundbueroApi api;
  final PhotoPicker? pickPhoto;
  final FundItem? item;

  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.item?.title);
  late final _description = TextEditingController(
    text: widget.item?.description,
  );
  late final _location = TextEditingController(text: widget.item?.location);
  late DateTime _foundOn = widget.item?.foundOn ?? DateTime.now();
  late ItemCategory _category = widget.item?.category ?? ItemCategory.other;
  bool _saving = false;
  String? _error;
  PhotoSelection? _photo;
  String? _photoError;
  bool _selecting = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _selecting) return;
    final valid = _form.currentState!.validate();
    setState(
      () => _photoError = _photo == null && widget.item == null
          ? 'Bitte ein Foto auswählen.'
          : null,
    );
    if (!valid || (_photo == null && widget.item == null)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final FundItem item;
      if (widget.item == null) {
        item = await widget.api.addItem(
          title: _title.text.trim(),
          description: _description.text.trim(),
          location: _location.text.trim(),
          foundOn: _foundOn,
          category: _category,
          photoBytes: _photo!.bytes,
        );
      } else {
        item = await widget.api.updateItem(
          widget.item!.id,
          title: _title.text.trim(),
          description: _description.text.trim(),
          location: _location.text.trim(),
          foundOn: _foundOn,
          category: _category,
          photoBytes: _photo?.bytes,
        );
      }
      if (mounted) Navigator.pop(context, item);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhoto() async {
    if (_saving || _selecting) return;
    setState(() {
      _selecting = true;
      _photoError = null;
    });
    try {
      final photo = await (widget.pickPhoto ?? selectPhoto)();
      if (photo != null && mounted) {
        if (photo.bytes.isEmpty || photo.bytes.length > maxPhotoBytes) {
          throw const ApiException(
            'Bitte ein Foto mit höchstens 3 MB auswählen.',
          );
        }
        setState(() => _photo = photo);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _photoError =
              'Die Fotoauswahl ist noch nicht geladen. Bitte das Frontend im Terminal '
              'mit Strg+C beenden, ./scripts/start_client.sh erneut starten und die Browserseite neu laden.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _photoError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _photoError = 'Die Datei konnte nicht geöffnet werden.');
      }
    } finally {
      if (mounted) setState(() => _selecting = false);
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _foundOn,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date != null && mounted) setState(() => _foundOn = date);
  }

  Widget _field(
    TextEditingController controller,
    String label,
    int max, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      enabled: !_saving,
      maxLength: max,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Bitte ausfüllen.' : null,
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_selecting,
    child: AlertDialog(
      title: Text(
        widget.item == null ? 'Fundstück melden' : 'Fundstück bearbeiten',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Beschreibe den Gegenstand und wo du ihn gefunden hast.',
                ),
                const SizedBox(height: 20),

                if (_photo == null && widget.item != null) ...[
                  ItemPhoto(item: widget.item!, api: widget.api),
                  const SizedBox(height: 8),
                  const Text(
                    'Ohne neues Foto bleibt das bisherige Bild erhalten.',
                  ),
                ],
                if (_photo != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _photo!.bytes,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox(
                        height: 80,
                        child: Center(child: Text('Vorschau nicht verfügbar')),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _photo!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: _saving || _selecting ? null : _pickPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                    _selecting
                        ? 'Wird geöffnet …'
                        : (_photo == null ? 'Foto auswählen' : 'Foto wechseln'),
                  ),
                ),
                const Text('JPEG oder PNG · höchstens 3 MB'),
                if (_photoError != null)
                  Text(
                    _photoError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 20),
                _field(_title, 'Titel', 80),
                _field(_description, 'Beschreibung', 2000, lines: 3),
                _field(_location, 'Fundort', 120),
                DropdownButtonFormField<ItemCategory>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Kategorie'),
                  items: [
                    for (final category in ItemCategory.values)
                      DropdownMenuItem(
                        value: category,
                        child: Text(category.label),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _category = value!),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('Funddatum: ${displayDate(_foundOn)}'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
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
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _saving || _selecting ? null : _save,
          child: Text(_saving ? 'Wird gespeichert …' : 'Speichern'),
        ),
      ],
    ),
  );
}
