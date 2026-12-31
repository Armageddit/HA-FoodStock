import 'package:flutter/material.dart';

import '../../services/api_config.dart';
import '../../services/connection_check.dart';

/// Adressfeld mit „Verbindung prüfen“. Wird bei der Anmeldung, beim
/// Wiederverbinden und in den Einstellungen verwendet.
class ServerAddress extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;

  /// Wird nach einer erfolgreichen Prüfung aufgerufen.
  final VoidCallback? onReachable;
  const ServerAddress({super.key, required this.controller, this.enabled = true, this.onReachable});

  @override
  State<ServerAddress> createState() => _ServerAddressState();
}

class _ServerAddressState extends State<ServerAddress> {
  bool _checking = false;
  ConnectionReport? _report;

  Future<void> _check() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _report = null;
    });
    final report = await checkConnection(widget.controller.text);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _report = report;
    });
    if (report.ok) widget.onReachable?.call();
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          enabled: widget.enabled,
          decoration: const InputDecoration(
            labelText: 'FoodStock-Adresse',
            hintText: '192.168.1.10:8000',
            prefixIcon: Icon(Icons.home_outlined),
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          validator: ApiConfig.validate,
          onChanged: (_) {
            if (_report != null) setState(() => _report = null);
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _checking ? null : _check,
          icon: _checking ? const SmallSpinner() : const Icon(Icons.network_check),
          label: Text(_checking ? 'Prüfe …' : 'Verbindung prüfen'),
        ),
        if (report != null) ...[
          const SizedBox(height: 8),
          MessageBox(report.message, ok: report.ok),
        ],
      ],
    );
  }
}

class SmallSpinner extends StatelessWidget {
  const SmallSpinner({super.key});
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}

/// Farbig hinterlegte Meldung. Der Text lässt sich markieren und kopieren.
class MessageBox extends StatelessWidget {
  final String text;
  final bool ok;
  const MessageBox(this.text, {super.key, this.ok = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final background = ok ? Colors.green.shade50 : cs.errorContainer;
    final foreground = ok ? Colors.green.shade900 : cs.onErrorContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok ? Icons.check_circle_outline : Icons.error_outline, color: foreground, size: 20),
          const SizedBox(width: 8),
          Expanded(child: SelectableText(text, style: TextStyle(color: foreground))),
        ],
      ),
    );
  }
}
