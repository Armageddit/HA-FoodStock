import 'package:flutter/material.dart';

import '../../core/app_language.dart';

/// „Wie viele Stück sind in einer Packung?“ bei einem neuen Produkt. Für eine
/// einzelne Flasche genügt ein Tipp auf die 1.
class PackageQuestion extends StatelessWidget {
  static const _common = [1, 6, 10];

  /// Was Open Food Facts dazu nennt. Das wird nur angeboten und nie still
  /// übernommen: Auch auf Kaugummi steht „15 Stück“.
  final int? suggestion;
  final bool enabled;
  final ValueChanged<int> onAnswer;
  final VoidCallback onOther;
  const PackageQuestion(
      {super.key, this.suggestion, this.enabled = true, required this.onAnswer, required this.onOther});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    const size = Size(56, 48);
    final suggestion = this.suggestion;
    // Der Größe nach: So rückt nichts unter dem Finger weg, wenn der Vorschlag erst später kommt.
    final sizes = {..._common, ?suggestion}.toList()..sort();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: colors.primary, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.howManyInPackage, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final n in sizes)
                if (n == suggestion)
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: size),
                    onPressed: enabled ? () => onAnswer(n) : null,
                    child: Text('$n', semanticsLabel: l10n.sizeFromPublic(amount: l10n.pieces(n: n))),
                  )
                else
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: size),
                    onPressed: enabled ? () => onAnswer(n) : null,
                    child: Text('$n', semanticsLabel: l10n.pieces(n: n)),
                  ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: size),
                onPressed: enabled ? onOther : null,
                child: Text(l10n.otherSize),
              ),
            ],
          ),
          if (suggestion != null) ...[
            const SizedBox(height: 4),
            Text(l10n.sizeSuggested(n: suggestion)),
          ],
        ],
      ),
    );
  }
}
