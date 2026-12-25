import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';

/// Host-supplied contact. Mock entries never open the dialer.
class CampusHelpContact {
  const CampusHelpContact({
    required this.name,
    required this.details,
    this.onContact,
    this.nameKey,
    this.detailsKey,
    this.number,
    this.sourceUrl,
    this.isMock = false,
  });
  final String? nameKey, detailsKey, number, sourceUrl;
  final bool isMock;
  final String name;
  final String details;
  final Future<void> Function()? onContact;
}

Future<void> showSafetyHelp(
  BuildContext context, {
  List<CampusHelpContact> contacts = const [],
}) {
  final s = CampusStrings.of(context);
  final theme = Theme.of(context);
  Future<void> contact(CampusHelpContact item) async {
    if (item.isMock) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('mockContactNotice'))));
      return;
    }
    if (item.onContact == null) return;
    if (item.number != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(s.t('openDialer')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                item.details,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(s.t('designDialerNotice')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(s.t('cancel')),
            ),
            FilledButton(
              key: const ValueKey('confirm-open-dialer'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(s.t('openDialer')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      await item.onContact!();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.t('tryAgain'))));
      }
    }
  }

  Widget source(CampusHelpContact item) => IconButton(
    tooltip: s.t('contactSource'),
    icon: const Icon(Icons.open_in_new, size: 18),
    onPressed: () async {
      try {
        await launchUrl(
          Uri.parse(item.sourceUrl!),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    },
  );
  return showCampusSheet<void>(
    context: context,
    title: s.t('helpTitle'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (contacts.isEmpty) ...[
          Text(s.t('helpBody')),
          const SizedBox(height: 20),
          CampusPanel(child: Text(s.t('contactsUnavailable'))),
        ] else ...[
          for (final item in contacts.where((c) => c.number == '999'))
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Material(
                key: const ValueKey('immediate-danger-panel'),
                color: theme.colorScheme.errorContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: theme.colorScheme.error),
                ),
                child: InkWell(
                  onTap: item.onContact == null ? null : () => contact(item),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: theme.colorScheme.error,
                              size: 30,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.t('designImmediateDanger'),
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          color: theme
                                              .colorScheme
                                              .onErrorContainer,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.nameKey == null
                                        ? item.name
                                        : s.t(item.nameKey!),
                                  ),
                                ],
                              ),
                            ),
                            if (item.sourceUrl != null) source(item),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.details,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.error,
                            foregroundColor: theme.colorScheme.onError,
                          ),
                          onPressed: item.onContact == null
                              ? null
                              : () => contact(item),
                          icon: const Icon(Icons.phone_outlined, size: 20),
                          label: Text(s.t('openDialer')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          for (final item in contacts.where((c) => c.number != '999'))
            Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.support_agent_outlined, size: 22),
                  title: Text(
                    item.nameKey == null ? item.name : s.t(item.nameKey!),
                  ),
                  subtitle: Text(
                    item.isMock
                        ? '${item.details} \u00b7 ${s.t('mockContactLabel')}'
                        : item.details,
                  ),
                  trailing: IconButton(
                    key: ValueKey('call-campus-${item.number}'),
                    tooltip: item.isMock
                        ? s.t('mockContactLabel')
                        : s.t('openDialer'),
                    icon: const Icon(Icons.phone_outlined),
                    onPressed: item.isMock || item.onContact != null
                        ? () => contact(item)
                        : null,
                  ),
                  onTap: item.isMock || item.onContact != null
                      ? () => contact(item)
                      : null,
                ),
                const Divider(height: 16),
              ],
            ),
          const SizedBox(height: 16),
          Text(s.t('helpBody'), style: theme.textTheme.bodySmall),
        ],
      ],
    ),
    footer: FilledButton(
      onPressed: () => Navigator.pop(context),
      child: Text(s.t('close')),
    ),
  );
}
