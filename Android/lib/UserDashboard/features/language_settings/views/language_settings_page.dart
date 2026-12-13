import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';

class LanguageSettingsPage extends StatelessWidget {
  const LanguageSettingsPage({super.key, required this.controller});
  final LocaleController controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final s = CampusStrings.of(context);
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      return Scaffold(
        appBar: AppBar(title: Text(s.t('compactLanguage'))),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                CampusPanel(
                  color: scheme.primaryContainer,
                  child: Row(
                    children: [
                      Icon(
                        Icons.language_outlined,
                        size: 34,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('languageIntro'),
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              s.t('languageIntroBody'),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                CampusPanel(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      for (final language in [
                        ('en', 'English', 'English'),
                        ('ms', 'Bahasa Melayu', 'Malay'),
                        (
                          'zh',
                          '\u7b80\u4f53\u4e2d\u6587',
                          'Simplified Chinese',
                        ),
                      ])
                        Semantics(
                          selected:
                              controller.locale.languageCode == language.$1,
                          child: Material(
                            color: controller.locale.languageCode == language.$1
                                ? scheme.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            child: ListTile(
                              key: ValueKey('language-${language.$1}'),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              title: Text(language.$2),
                              subtitle: Text(language.$3),
                              trailing: Icon(
                                controller.locale.languageCode == language.$1
                                    ? Icons.check_circle
                                    : Icons.radio_button_off,
                                color: scheme.primary,
                              ),
                              onTap: controller.saving
                                  ? null
                                  : () async {
                                      try {
                                        await controller.select(
                                          Locale(language.$1),
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                CampusStrings(controller.locale)
                                                    .t('languageChanged'),
                                              ),
                                            ),
                                          );
                                        }
                                      } catch (_) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    CampusStrings.of(context)
                                                        .t('languageError'),
                                                  ),
                                                ),
                                              );
                                        }
                                      }
                                    },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(s.t('languageFooter'), style: theme.textTheme.bodySmall),
                if (controller.saving) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
      );
    },
  );
}
