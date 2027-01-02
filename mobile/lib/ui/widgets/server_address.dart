import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../services/api_config.dart';
import '../../services/connection_check.dart';

/// Adressfeld mit „Verbindung prüfen“. Wird bei der Anmeldung, beim
/// Wiederverbinden und in den Einstellungen verwendet.
class ServerAddress extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;

  /// Wird zu Beginn jeder Prüfung aufgerufen.
  final VoidCallback? onCheck;
  const ServerAddress({super.key, required this.controller, this.enabled = true, this.onCheck});

  @override
  State<ServerAddress> createState() => _ServerAddressState();
}

class _ServerAddressState extends State<ServerAddress> {
  bool _checking = false;
  ConnectionReport? _report;

  Future<void> _check() async {
    FocusScope.of(context).unfocus();
    widget.onCheck?.call();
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
          decoration: InputDecoration(
            labelText: l10n.address(app: ApiConfig.productName),
            hintText: '192.168.1.10:8000',
            prefixIcon: const Icon(Icons.home_outlined),
            border: const OutlineInputBorder(),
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
          label: Text(_checking ? l10n.checking : l10n.checkConnection),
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
    final dark = cs.brightness == Brightness.dark;
    final background = ok ? (dark ? const Color(0xFF12351A) : Colors.green.shade50) : cs.errorContainer;
    final foreground = ok ? (dark ? Colors.green.shade100 : Colors.green.shade900) : cs.onErrorContainer;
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
