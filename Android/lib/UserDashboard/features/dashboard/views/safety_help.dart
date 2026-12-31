import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/locale_controller.dart';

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
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: 640),
    backgroundColor: theme.colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: .35,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 8, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.health_and_safety_outlined,
                      color: theme.colorScheme.error,
                      size: 30,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('helpTitle'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('close-emergency-help'),
                      tooltip: MaterialLocalizations.of(sheetContext)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  key: const ValueKey('emergency-help-scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: _SafetyHelpContent(
                    contacts: contacts,
                    contact: contact,
                    source: source,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SafetyHelpContent extends StatelessWidget {
  const _SafetyHelpContent({
    required this.contacts,
    required this.contact,
    required this.source,
  });
  final List<CampusHelpContact> contacts;
  final Future<void> Function(CampusHelpContact item) contact;
  final Widget Function(CampusHelpContact item) source;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final offices = contacts.where((item) => item.number != '999').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (contacts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(s.t('contactsUnavailable')),
          ),
        for (final item in contacts.where((item) => item.number == '999'))
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Material(
              key: const ValueKey('immediate-danger-panel'),
              color: colors.errorContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.error),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: item.onContact == null ? null : () => contact(item),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: colors.onErrorContainer,
                            size: 21,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.t('designImmediateDanger'),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: colors.onErrorContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.nameKey == null ? item.name : s.t(item.nameKey!),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onErrorContainer,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.details,
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: colors.onErrorContainer,
                                fontSize: 52,
                                height: 1.15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.phone_in_talk_outlined,
                            size: 34,
                            color: colors.onErrorContainer,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.t('helpEmergencyTypes'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onErrorContainer,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (item.sourceUrl != null)
                            SizedBox(height: 32, child: source(item)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        key: const ValueKey('emergency-open-dialer'),
                        onPressed: item.onContact == null
                            ? null
                            : () => contact(item),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFD91E27),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.phone_outlined, size: 21),
                        label: Text(
                          '${s.t("openDialer")} \u00b7 ${item.details}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (offices.isNotEmpty) ...[
          Text(
            s.t('helpOfficeContacts'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < offices.length; i++) ...[
            _office(context, offices[i]),
            if (i < offices.length - 1)
              Divider(height: 1, color: colors.outlineVariant),
          ],
          const SizedBox(height: 14),
        ],
        Container(
          key: const ValueKey('emergency-safety-guidance'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('helpDangerHeading'),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                s.t('helpSafetySentence'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            s.t('helpReportWhenSafe'),
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _office(BuildContext context, CampusHelpContact item) {
    final s = CampusStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    final titleKey = switch (item.nameKey) {
      'campusSecurityOffice' => 'helpSecurityOffice',
      'campusSafetyOffice' => 'helpSafetyOffice',
      _ => item.nameKey,
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minLeadingWidth: 36,
      horizontalTitleGap: 10,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(
          item.nameKey == 'campusSafetyOffice'
              ? Icons.engineering_outlined
              : Icons.verified_user_outlined,
          color: colors.primary,
          size: 23,
        ),
      ),
      title: Text(
        titleKey == null ? item.name : s.t(titleKey),
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: item.isMock
          ? null
          : Text(
              item.details,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 11),
            ),
      trailing: IconButton(
        key: ValueKey('call-campus-${item.number}'),
        tooltip: item.isMock
            ? (titleKey == null ? item.name : s.t(titleKey))
            : s.t('openDialer'),
        icon: Icon(
          Icons.phone_outlined,
          color: item.isMock ? colors.onSurfaceVariant : colors.primary,
          size: 23,
        ),
        onPressed: item.isMock || item.onContact != null
            ? () => contact(item)
            : null,
      ),
      onTap: item.isMock || item.onContact != null ? () => contact(item) : null,
    );
  }
}
