import 'package:flutter/material.dart';

import '../../core/app_language.dart';

/// Flagge und eigener Name einer Sprache. Ohne den eigenen Namen fände sie nicht, wer die
/// eingestellte Sprache nicht versteht. TalkBack liest nur [spoken] vor, sonst den Namen.
class LanguageName extends StatelessWidget {
  final Locale language;
  final String? spoken;
  const LanguageName(this.language, {super.key, this.spoken});

  @override
  Widget build(BuildContext context) {
    final name = AppLanguage.nameOf(language);
    return Text('${AppLanguage.flagOf(language)} $name', semanticsLabel: spoken ?? name);
  }
}

Future<void> chooseLanguage(BuildContext context) => showDialog<void>(
      context: context,
      builder: (context) {
        final chosen = AppLanguage.chosen.value;
        Widget option(String? code, Widget title, {Widget? subtitle}) => ListTile(
              selected: code == chosen,
              leading: Icon(code == chosen ? Icons.radio_button_checked : Icons.radio_button_unchecked),
              title: title,
              subtitle: subtitle,
              onTap: () {
                Navigator.pop(context);
                AppLanguage.save(code);
              },
            );

        return SimpleDialog(
          title: Text(l10n.language),
          children: [
            option(
                null,
                Row(children: [
                  const Icon(Icons.smartphone),
                  const SizedBox(width: 4),
                  Expanded(child: Text(l10n.languageOfPhone)),
                ]),
                subtitle: LanguageName(AppLanguage.ofPhone())),
            for (final language in AppLanguage.all) option(language.languageCode, LanguageName(language)),
          ],
        );
      },
    );

/// Zeile in den Einstellungen.
class LanguageTile extends StatelessWidget {
  const LanguageTile({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppLanguage.chosen, AppLanguage.current]),
        builder: (context, _) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.language),
          title: Text(l10n.language),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (AppLanguage.chosen.value == null) Text(l10n.languageOfPhone),
              LanguageName(AppLanguage.current.value),
            ],
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => chooseLanguage(context),
        ),
      );
}

/// Knopf auf der Anmeldeseite, dort wird auch die Serveradresse eingerichtet.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () => chooseLanguage(context),
        icon: const Icon(Icons.language),
        label: LanguageName(AppLanguage.current.value, spoken: '${l10n.language}: ${l10n.languageName}'),
      );
}
