import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../services/api_config.dart';
import 'dialogs.dart';
import 'package_question.dart';

/// Fragt zu einem weiteren Barcode nach der Packungsgröße, so wie das Formular bei
/// einem neuen Produkt. [text] sagt, um welchen es geht. null, wenn abgebrochen wurde.
Future<int?> askBarcodeSize(BuildContext context, {required String title, required String text, int? suggestion}) =>
    showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(text),
              const SizedBox(height: 12),
              PackageQuestion(
                suggestion: suggestion,
                onAnswer: (size) => closeWith(context, size),
                onOther: () async {
                  final size = await askPackageSize(context,
                      current: null, note: l10n.remembersForBarcode(app: ApiConfig.productName));
                  if (size != null && context.mounted) closeWith(context, size);
                },
              ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel))],
      ),
    );
