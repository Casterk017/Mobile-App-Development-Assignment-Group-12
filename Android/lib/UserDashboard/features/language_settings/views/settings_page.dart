import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../../../app/theme_controller.dart';
import 'language_settings_page.dart';
import '../../profile/models/student_profile_ui_model.dart';
import '../../profile/views/edit_profile_page.dart';
import '../../dashboard/views/safety_help.dart';

class StudentSettingsPage extends StatefulWidget {
  const StudentSettingsPage({
    super.key,
    required this.username,
    required this.localeController,
    this.themeController,
    this.helpContacts = const [],
    this.onSignOut,
    this.onNameChanged,
    this.profile,
    this.onProfileChanged,
  });
  final String username;
  final StudentProfileUiModel? profile;
  final Future<void> Function(StudentProfileUiModel)? onProfileChanged;
  final ThemeController? themeController;
  final List<CampusHelpContact> helpContacts;
  final LocaleController localeController;
  final Future<void> Function()? onSignOut;
  final Future<void> Function(String name)? onNameChanged;
  @override
  State<StudentSettingsPage> createState() => _StudentSettingsPageState();
}

class _StudentSettingsPageState extends State<StudentSettingsPage> {
  bool _signingOut = false;
  late String _displayName;
  late StudentProfileUiModel _profile;

  @override
  void initState() {
    super.initState();
    _displayName = widget.username;
    _profile =
        widget.profile ??
        StudentProfileUiModel(displayName: widget.username, studentId: '');
  }

  @override
  void didUpdateWidget(covariant StudentSettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username != widget.username) _displayName = widget.username;
    if (oldWidget.profile != widget.profile && widget.profile != null) {
      _profile = widget.profile!;
    }
  }

  Future<void> _editProfile() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final updated = await Navigator.of(context).push<StudentProfileUiModel>(
      MaterialPageRoute(
        builder: (_) => EditProfilePage(
          profile: _profile.copyWith(displayName: _displayName),
          onSave: (profile) async {
            if (widget.onProfileChanged != null) {
              await widget.onProfileChanged!(profile);
            } else {
              await widget.onNameChanged?.call(profile.displayName);
            }
          },
        ),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() {
      _profile = updated;
      _displayName = updated.displayName;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(CampusStrings.of(context).t('profileUpdated'))),
    );
  }

  Future<void> _signOut() async {
    final s = CampusStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('signOutTitle')),
        content: Text(s.t('signOutBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('cancel')),
          ),
          TextButton(
            key: const ValueKey('confirm-sign-out'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('signOut')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (widget.onSignOut == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('signOutUnavailable'))));
      return;
    }
    setState(() => _signingOut = true);
    try {
      await widget.onSignOut!();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(CampusStrings.of(context).t('signOutError'))),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final initials = _displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Container(
                key: const ValueKey('settings-profile-panel'),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 23,
                      backgroundColor: scheme.secondaryContainer,
                      child: Text(
                        initials,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName,
                            key: const ValueKey('settings-user-name'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.t('referenceStudentAccount'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _signingOut ? null : _editProfile,
                      tooltip: s.t('editProfile'),
                      icon: Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              _SettingsSection(title: s.t('accountSection')),
              CampusPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ListTile(
                  key: const ValueKey('edit-profile'),
                  contentPadding: EdgeInsets.zero,
                  leading: const CampusIconTile(Icons.person_outline, size: 30),
                  title: Text(s.t('editProfile')),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: _signingOut ? null : _editProfile,
                ),
              ),

              _SettingsSection(title: s.t('compactPreferences')),
              CampusPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    ListenableBuilder(
                      listenable: widget.localeController,
                      builder: (context, _) => ListTile(
                        key: const ValueKey('language-settings'),
                        contentPadding: EdgeInsets.zero,
                        leading: const CampusIconTile(
                          Icons.language_outlined,
                          size: 30,
                        ),
                        title: Text(s.t('compactLanguage')),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(switch (widget
                                .localeController
                                .locale
                                .languageCode) {
                              'ms' => 'Bahasa Melayu',
                              'zh' => '\u7b80\u4f53\u4e2d\u6587',
                              _ => 'English',
                            }, style: theme.textTheme.bodySmall),
                            const SizedBox(width: 8),
                            const Icon(Icons.chevron_right, size: 20),
                          ],
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => LanguageSettingsPage(
                              controller: widget.localeController,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    if (widget.themeController case final appearance?)
                      ListenableBuilder(
                        listenable: appearance,
                        builder: (context, _) => LayoutBuilder(
                          builder: (context, constraints) {
                            final stacked =
                                constraints.maxWidth < 600 ||
                                MediaQuery.textScalerOf(context).scale(1) >
                                    1.3 ||
                                Localizations.localeOf(context).languageCode !=
                                    'en';
                            final selector = Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final mode in ThemeMode.values)
                                    Expanded(
                                      child: Semantics(
                                        selected: appearance.mode == mode,
                                        child: TextButton(
                                          key: ValueKey('theme-${mode.name}'),
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(48, 48),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            backgroundColor:
                                                appearance.mode == mode
                                                ? scheme.primaryContainer
                                                : Colors.transparent,
                                            foregroundColor:
                                                appearance.mode == mode
                                                ? scheme.onPrimaryContainer
                                                : scheme.onSurface,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            textStyle:
                                                theme.textTheme.labelSmall,
                                          ),
                                          onPressed: appearance.saving
                                              ? null
                                              : () async {
                                                  try {
                                                    await appearance.select(
                                                      mode,
                                                    );
                                                  } catch (_) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            s.t(
                                                              'preferenceError',
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  }
                                                },
                                          child: Text(
                                            s.t(switch (mode) {
                                              ThemeMode.system =>
                                                'compactSystem',
                                              ThemeMode.light => 'themeLight',
                                              ThemeMode.dark => 'themeDark',
                                            }),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                            final label = Row(
                              children: [
                                const CampusIconTile(
                                  Icons.light_mode_outlined,
                                  size: 30,
                                ),
                                const SizedBox(width: 16),
                                Text(s.t('appearance')),
                              ],
                            );
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: stacked
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        label,
                                        const SizedBox(height: 12),
                                        selector,
                                      ],
                                    )
                                  : Row(
                                      children: [
                                        Expanded(child: label),
                                        SizedBox(width: 180, child: selector),
                                      ],
                                    ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              _SettingsSection(title: s.t('supportSection')),
              CampusPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CampusIconTile(
                        Icons.support_agent_outlined,
                        size: 30,
                      ),
                      title: Text(s.t('designSafetyContacts')),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => showSafetyHelp(
                        context,
                        contacts: widget.helpContacts,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CampusIconTile(
                        Icons.verified_user_outlined,
                        size: 30,
                      ),
                      title: Text(s.t('privacy')),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => showCampusSheet<void>(
                        context: context,
                        title: s.t('privacy'),
                        child: Text(s.t('privacyBody')),
                        footer: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(s.t('close')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              CampusPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ListTile(
                  key: const ValueKey('settings-sign-out'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.logout_outlined,
                    size: 22,
                    color: scheme.error,
                  ),
                  title: Text(
                    _signingOut ? s.t('signingOut') : s.t('signOut'),
                    style: TextStyle(
                      color: scheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: _signingOut ? null : _signOut,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      title.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
