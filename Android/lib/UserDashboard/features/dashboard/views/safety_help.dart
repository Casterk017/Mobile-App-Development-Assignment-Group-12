import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';

/// Host-supplied, verified contact. Calling/navigation belongs to the host.
class CampusHelpContact {
  const CampusHelpContact({
    required this.name,
    required this.details,
    this.onContact,
  });
  final String name;
  final String details;
  final Future<void> Function()? onContact;
}

Future<void> showSafetyHelp(
  BuildContext context, {
  List<CampusHelpContact> contacts = const [],
}) {
  final s = CampusStrings.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Column(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              Icons.support_agent_outlined,
              size: 28,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(s.t('helpTitle'), textAlign: TextAlign.center),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('helpBody')),
            const SizedBox(height: 20),
            if (contacts.isEmpty)
              CampusPanel(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CampusIconTile(Icons.people_outline),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.t('contactsTitle'),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.t('contactsUnavailable'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            for (final contact in contacts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(contact.name),
                subtitle: Text(contact.details),
                trailing: contact.onContact == null
                    ? null
                    : const Icon(Icons.open_in_new),
                onTap: contact.onContact == null
                    ? null
                    : () async {
                        try {
                          await contact.onContact!();
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.t('tryAgain'))),
                            );
                          }
                        }
                      },
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
          ),
          onPressed: () => Navigator.pop(context),
          child: Text(s.t('close')),
        ),
      ],
    ),
  );
}
