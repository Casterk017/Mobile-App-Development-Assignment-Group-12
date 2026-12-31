import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/student_auth.dart';
import '../widgets/auth_components.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key, required this.onRegister});
  final Future<bool> Function({
    required String email,
    required String password,
    required String displayName,
    required String publicAlias,
  })
  onRegister;
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _alias = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _confirmation = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_name, _alias, _email, _password, _confirm]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final confirmEmail = await widget.onRegister(
        email: _email.text.trim(),
        password: _password.text,
        displayName: _name.text.trim(),
        publicAlias: _alias.text.trim(),
      );
      if (!mounted) return;
      _password.clear();
      _confirm.clear();
      if (confirmEmail) setState(() => _confirmation = true);
    } catch (error) {
      if (mounted) setState(() => _error = authErrorKey(error, signup: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    Widget field(
      String key,
      String label,
      TextEditingController controller, {
      TextInputType? keyboard,
      int? maxLength,
      bool password = false,
      String? helper,
      Iterable<String>? autofillHints,
      String? Function(String?)? validator,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AuthField(
        compact: true,
        label: s.t(label),
        child: TextFormField(
          key: ValueKey(key),
          controller: controller,
          enabled: !_busy,
          style: theme.textTheme.bodyMedium?.copyWith(fontSize: 15),
          keyboardType: keyboard,
          maxLength: maxLength,
          obscureText: password && _obscure,
          autocorrect: false,
          enableSuggestions: !password,
          autofillHints: autofillHints,
          textInputAction: key == 'signup-confirm'
              ? TextInputAction.done
              : TextInputAction.next,
          onFieldSubmitted: key == 'signup-confirm' ? (_) => _submit() : null,
          decoration: authInput(
            context,
            icon: switch (key) {
              'signup-name' => Icons.person_outline,
              'signup-alias' => Icons.person_outline,
              'signup-email' => Icons.mail_outline,
              _ => Icons.lock_outline,
            },
            hint: switch (key) {
              'signup-name' => s.t('authFullNameHint'),
              'signup-alias' => s.t('authAliasPlaceholder'),
              'signup-email' => 'studentid@student.uts.edu.my',
              _ => null,
            },
            helper: helper == null ? null : s.t(helper),
            iconHint: key == 'signup-alias' ? s.t('authAliasHint') : null,
            suffix: password
                ? IconButton(
                    key: ValueKey('$key-visibility'),
                    tooltip: s.t(_obscure ? 'showPassword' : 'hidePassword'),
                    onPressed: _busy
                        ? null
                        : () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 23,
                    ),
                  )
                : null,
          ),
          validator:
              validator ??
              (value) =>
                  value == null ||
                      value.trim().isEmpty ||
                      RegExp(r'[\x00-\x1F\x7F]').hasMatch(value)
                  ? s.t('fieldRequired')
                  : null,
        ),
      ),
    );
    return PopScope(
      canPop: !_busy,
      child: AuthLayout(
        dense: true,
        title: s.t('authCreateTitle'),
        caption: s.t('authJoinCaption'),
        onBack: () => Navigator.of(context).maybePop(),
        backEnabled: !_busy,
        child: _confirmation
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Icon(
                    Icons.mark_email_read_outlined,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    s.t('confirmationTitle'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(s.t('confirmationBody')),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const ValueKey('back-to-login'),
                    style: authButtonStyle(context),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(s.t('backToLogin')),
                  ),
                ],
              )
            : AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      field(
                        'signup-name',
                        'authFullName',
                        _name,
                        maxLength: 60,
                        autofillHints: const [AutofillHints.name],
                      ),
                      field(
                        'signup-alias',
                        'authCommunityAlias',
                        _alias,
                        maxLength: 60,
                      ),
                      field(
                        'signup-email',
                        'authStudentEmail',
                        _email,
                        maxLength: 254,
                        keyboard: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        validator: (value) =>
                            value == null ||
                                !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                    .hasMatch(value.trim())
                            ? s.t('emailInvalid')
                            : null,
                      ),
                      field(
                        'signup-password',
                        'password',
                        _password,
                        password: true,
                        helper: 'authPasswordHint',
                        autofillHints: const [AutofillHints.newPassword],
                        validator: (value) => value == null || value.length < 8
                            ? s.t('passwordTooShort')
                            : null,
                      ),
                      field(
                        'signup-confirm',
                        'confirmPassword',
                        _confirm,
                        password: true,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: (value) =>
                            value == null ||
                                value.isEmpty ||
                                value != _password.text
                            ? s.t('passwordMismatch')
                            : null,
                      ),
                      if (_error != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            s.t(_error!),
                            key: const ValueKey('signup-error'),
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      const SizedBox(height: 6),
                      FilledButton(
                        key: const ValueKey('signup-submit'),
                        style: authButtonStyle(context),
                        onPressed: _busy ? null : _submit,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_busy) ...[
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: theme.colorScheme.onPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Text(s.t(_busy ? 'signingUp' : 'signUp')),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        footer: _confirmation
            ? null
            : Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    s.t('authAlreadyRegistered'),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 14),
                  ),
                  TextButton(
                    key: const ValueKey('signup-sign-in'),
                    onPressed: _busy
                        ? null
                        : () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            Navigator.of(context).maybePop();
                          },
                    child: Text(
                      s.t('signIn'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
