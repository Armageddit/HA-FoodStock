import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_version.dart';
import '../services/api_config.dart';
import '../services/storage_location_service.dart';
import '../models/storage_location.dart';
import 'ocr_testbench_page.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback onLogout;
  const SettingsPage({super.key, required this.onLogout});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _urlCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _storageService = StorageLocationService();
  bool _busy = false;
  bool _saved = false;
  List<StorageLocation> _locations = [];
  bool _loadingLocations = true;
  final _locationNameCtrl = TextEditingController();
  final _locationDescCtrl = TextEditingController();
  final bool _locationDialogBusy = false;
  bool _showOcrDebug = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUrl();
    _loadLocations();
    _loadOcrDebugPref();
  }

  Future<void> _loadOcrDebugPref() async {
    final prefs = await SharedPreferences.getInstance();
    final showDebug = prefs.getBool('show_ocr_debug') ?? false;
    if (mounted) setState(() => _showOcrDebug = showDebug);
  }

  Future<void> _toggleOcrDebug(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_ocr_debug', value);
    if (mounted) setState(() => _showOcrDebug = value);
  }

  Future<void> _loadCurrentUrl() async {
    await ApiConfig.load();
    if (mounted) _urlCtrl.text = ApiConfig.baseUrl;
  }

  Future<void> _loadLocations() async {
    try {
      final locations = await _storageService.getLocations();
      if (mounted) {
        setState(() {
          _locations = locations;
          _loadingLocations = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingLocations = false);
      }
    }
  }

  void _showOcrTestbench() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (ctx) => const OcrTestbenchPage()),
    );
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _locationNameCtrl.dispose();
    _locationDescCtrl.dispose();
    super.dispose();
  }

  String? _validateUrl(String? v) {
    if (v == null || v.trim().isEmpty) return 'Bitte URL eingeben.';
    final trimmed = v.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return 'Nur http:// oder https:// erlaubt.';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'Ungültige URL.';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final url = _urlCtrl.text.trim();
    await ApiConfig.setBaseUrl(url);
    if (mounted) {
      setState(() {
        _busy = false;
        _saved = true;
      });
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _saved = false);
    }
  }

  void _showLocationDialog({StorageLocation? existing}) {
    if (existing != null) {
      _locationNameCtrl.text = existing.name;
      _locationDescCtrl.text = existing.description ?? '';
    } else {
      _locationNameCtrl.text = '';
      _locationDescCtrl.text = '';
    }
    showDialog(
      context: context,
      builder: (ctx) => _LocationDialog(
        nameCtrl: _locationNameCtrl,
        descCtrl: _locationDescCtrl,
        existing: existing,
        busy: _locationDialogBusy,
        onDelete: existing != null ? _deleteLocation : null,
        parentState: this,
      ),
    );
  }


  Future<void> _deleteLocation(int id) async {
    try {
      await _storageService.deleteLocation(id);
      await _loadLocations();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lagerort gelöscht.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.link, color: cs.primary),
                        const SizedBox(width: 8),
                        Text('FoodStock Home URL',
                            style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _urlCtrl,
                      decoration: const InputDecoration(
                        hintText: 'https://foodstock.example.com',
                        prefixIcon: Icon(Icons.cloud_outlined),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      enableSuggestions: false,
                      validator: _validateUrl,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Die Basis-URL des FoodStock-Backend-Servers.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: _busy
                              ? const SizedBox(
                                  height: 18, width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Speichern'),
                        ),
                        if (_saved) ...[
                          const SizedBox(width: 12),
                          Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.green[600], size: 18),
                              const SizedBox(width: 4),
                              Text('Gespeichert',
                                  style: TextStyle(color: Colors.green[600])),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // ── Lagerorte ────────────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.storage, color: cs.primary),
                      const SizedBox(width: 8),
                      Text('Lagerorte',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      FilledButton(
                        onPressed: _loadingLocations ? null : () => _showLocationDialog(),
                        child: const Text('Hinzufügen'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_loadingLocations)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_locations.isEmpty)
                    Text(
                      'Noch keine Lagerorte vorhanden. Erstellen Sie den ersten Lagerort.',
                      style: TextStyle(color: cs.onSurface.withAlpha(100)),
                    )
                  else
                    ..._locations.map((loc) => ListTile(
                          leading: Icon(Icons.location_on,
                              color: loc.active ? cs.primary : Colors.grey),
                          title: Text(loc.name.isEmpty ? 'Lagerort ${loc.id}' : loc.name),
                          subtitle: loc.description != null && loc.description!.isNotEmpty
                              ? Text(loc.description!)
                              : null,
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                _showLocationDialog(existing: loc);
                              } else if (value == 'delete') {
                                _showDeleteConfirmation(loc.id, loc.name);
                              }
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                              const PopupMenuItem(value: 'delete', child: Text('Löschen')),
                            ],
                          ),
                          onTap: () => _showLocationDialog(existing: loc),
                        )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(Icons.info_outline, color: cs.primary),
              title: const Text('Version'),
              subtitle: const Text(appVersion),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              secondary: Icon(Icons.bug_report, color: cs.onSurface.withAlpha(120)),
              title: const Text('Developer / OCR-Debug-Modus'),
              subtitle: const Text('Zeigt OCR-Rohtext und Crop-Debug-Bilder im Scan-Formular an.'),
              value: _showOcrDebug,
              onChanged: _toggleOcrDebug,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(Icons.science_outlined, color: cs.primary),
              title: const Text('OCR-Testlabor'),
              subtitle: const Text('Isolierte Testumgebung: Live-Kamera, ROI, OCR-Rohtext, geparstes Datum (ohne Backend).'),
              onTap: _showOcrTestbench,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(Icons.logout, color: cs.error),
              title: const Text('Abmelden'),
              subtitle: const Text('Token löschen und neu anmelden.'),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Abmelden?'),
                    content: const Text('Du wirst zur Anmeldeseite zurückgeleitet.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Abbrechen'),
                      ),
                      FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          widget.onLogout();
                        },
                        child: const Text('Abmelden'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(int id, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lagerort löschen?'),
        content: Text('Möchtest du "$name" wirklich löschen? Dies kann nicht rückgängig gemacht werden.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteLocation(id);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
  }
}

class _LocationDialog extends StatefulWidget {
  final TextEditingController nameCtrl;
  final TextEditingController descCtrl;
  final StorageLocation? existing;
  final bool busy;
  final Future<void> Function(int)? onDelete;
  final _SettingsPageState parentState;

  const _LocationDialog({
    required this.nameCtrl,
    required this.descCtrl,
    this.existing,
    required this.busy,
    this.onDelete,
    required this.parentState,
  });

  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late bool _busy;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.nameCtrl.text);
    _descCtrl = TextEditingController(text: widget.descCtrl.text);
    _busy = widget.busy;
  }

  @override
  void didUpdateWidget(covariant _LocationDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busy != widget.busy) {
      _busy = widget.busy;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String? _validateName(String? v) {
    if (v == null || v.trim().isEmpty) return 'Name ist erforderlich.';
    return null;
  }

  Future<void> _save() async {
    if (_validateName(_nameCtrl.text) != null) {
      setState(() => _busy = false);
      return;
    }
    setState(() => _busy = true);
    try {
      final name = _nameCtrl.text.trim();
      final desc = _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim();
      if (widget.existing != null) {
        await widget.parentState._storageService.updateLocation(
          widget.existing!.id,
          name: name,
          description: desc,
        );
      } else {
        await widget.parentState._storageService.createLocation(
          name: name,
          description: desc,
        );
      }
      await widget.parentState._loadLocations();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    return AlertDialog(
      title: Text(isEditing ? 'Lagerort bearbeiten' : 'Lagerort hinzufügen'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
                hintText: 'z.B. Hauptlager, Regal A3',
              ),
              autofocus: true,
              validator: _validateName,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Beschreibung (optional)',
                border: OutlineInputBorder(),
                hintText: 'z.B. Kühlbereich, first-in-first-out',
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.onDelete != null)
          TextButton(
            onPressed: _busy ? null : () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Löschen?'),
                  content: Text('Lagerort "${widget.existing!.name}" löschen?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Abbrechen'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(backgroundColor: Colors.red),
                      child: const Text('Löschen'),
                    ),
                  ],
                ),
              );
              if (confirmed == true && mounted) {
                Navigator.pop(context);
                widget.onDelete!(widget.existing!.id);
              }
            },
            child: const Text('Löschen'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  height: 18, width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEditing ? 'Aktualisieren' : 'Erstellen'),
        ),
      ],
    );
  }
}
