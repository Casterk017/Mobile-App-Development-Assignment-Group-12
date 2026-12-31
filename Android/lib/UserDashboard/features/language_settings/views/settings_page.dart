import '../../profile/data/student_avatar_gateway.dart';
import '../../profile/models/student_avatar_photo.dart';

import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../../../app/theme_controller.dart';
import 'language_settings_page.dart';
import '../../profile/models/student_profile_ui_model.dart';
import '../../profile/views/edit_profile_page.dart';
import '../../profile/widgets/student_profile_avatar.dart';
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
    this.onAvatarChanged,
    this.avatarPicker,
  });
  final String username;
  final StudentProfileUiModel? profile;
  final Future<void> Function(StudentProfileUiModel)? onProfileChanged;
  final Future<String?> Function(StudentAvatarPhoto?)? onAvatarChanged;
  final StudentAvatarPicker? avatarPicker;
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
          avatarPicker: widget.avatarPicker,
          onAvatarChanged: widget.onAvatarChanged == null
              ? null
              : _changeAvatar,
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

  Future<void> _appearance() async {
    final controller = widget.themeController;
    if (controller == null) return;
    final s = CampusStrings.of(context);
    await showCampusSheet<void>(
      context: context,
      title: s.t('appearance'),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          children: [
            for (final mode in ThemeMode.values)
              ListTile(
                key: ValueKey('theme-${mode.name}'),
                leading: Icon(switch (mode) {
                  ThemeMode.system => Icons.brightness_auto_outlined,
                  ThemeMode.light => Icons.light_mode_outlined,
                  ThemeMode.dark => Icons.dark_mode_outlined,
                }),
                title: Text(
                  s.t(switch (mode) {
                    ThemeMode.system => 'themeSystem',
                    ThemeMode.light => 'themeLight',
                    ThemeMode.dark => 'themeDark',
                  }),
                ),
                trailing: controller.mode == mode
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                selected: controller.mode == mode,
                onTap: controller.saving
                    ? null
                    : () async {
                        try {
                          await controller.select(mode);
                        } catch (_) {
                          if (context.mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.t('preferenceError'))),
                            );
                        }
                      },
              ),
          ],
        ),
      ),
      footer: FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(s.t('reportDone')),
      ),
    );
  }

  Future<String?> _changeAvatar(StudentAvatarPhoto? photo) async {
    final url = await widget.onAvatarChanged!(photo);
    if (!mounted) throw StateError('Profile page closed.');
    setState(
      () => _profile = _profile.copyWith(
        avatarUrl: url,
        clearAvatar: url == null,
      ),
    );
    return url;
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget setting({
      Key? key,
      required IconData icon,
      required String title,
      Widget? value,
      VoidCallback? onTap,
    }) => ListTile(
      key: key,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 21),
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null) ...[value, const SizedBox(width: 6)],
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
      onTap: onTap,
    );
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              CampusHero(
                key: const ValueKey('settings-profile-panel'),
                child: Row(
                  children: [
                    StudentProfileAvatar(
                      key: const ValueKey('settings-avatar'),
                      name: _displayName,
                      url: _profile.avatarUrl,
                      radius: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName,
                            key: const ValueKey('settings-user-name'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _profile.email.isEmpty
                                ? s.t('referenceStudentAccount')
                                : _profile.email,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: .9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CampusPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    setting(
                      key: const ValueKey('edit-profile'),
                      icon: Icons.person_outline,
                      title: s.t('editProfile'),
                      onTap: _signingOut ? null : _editProfile,
                    ),
                    const Divider(height: 1),
                    ListenableBuilder(
                      listenable: widget.localeController,
                      builder: (context, _) => setting(
                        key: const ValueKey('language-settings'),
                        icon: Icons.language_outlined,
                        title: s.t('compactLanguage'),
                        value: Text(
                          switch (widget.localeController.locale.languageCode) {
                            'ms' => 'Bahasa Melayu',
                            'zh' => '\u7b80\u4f53\u4e2d\u6587',
                            _ => 'English',
                          },
                          style: theme.textTheme.bodySmall,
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
                    if (widget.themeController case final appearance?) ...[
                      const Divider(height: 1),
                      ListenableBuilder(
                        listenable: appearance,
                        builder: (context, _) => setting(
                          key: const ValueKey('appearance-settings'),
                          icon: Icons.palette_outlined,
                          title: s.t('appearance'),
                          value: Text(
                            s.t(switch (appearance.mode) {
                              ThemeMode.system => 'themeSystem',
                              ThemeMode.light => 'themeLight',
                              ThemeMode.dark => 'themeDark',
                            }),
                            style: theme.textTheme.bodySmall,
                          ),
                          onTap: _appearance,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CampusPanel(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    setting(
                      icon: Icons.support_agent_outlined,
                      title: s.t('designSafetyContacts'),
                      onTap: () => showSafetyHelp(
                        context,
                        contacts: widget.helpContacts,
                      ),
                    ),
                    const Divider(height: 1),
                    setting(
                      icon: Icons.verified_user_outlined,
                      title: s.t('privacy'),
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
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: .35),
                  ),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    key: const ValueKey('settings-sign-out'),
                    leading: Icon(
                      Icons.logout_outlined,
                      color: scheme.error,
                      size: 22,
                    ),
                    title: Text(
                      _signingOut ? s.t('signingOut') : s.t('signOut'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                    onTap: _signingOut ? null : _signOut,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
