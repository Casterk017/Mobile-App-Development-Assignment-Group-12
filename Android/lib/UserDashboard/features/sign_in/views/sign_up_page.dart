import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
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
      padding: const EdgeInsets.only(bottom: 12),
      child: AuthField(
        label: s.t(label),
        child: TextFormField(
          key: ValueKey(key),
          controller: controller,
          enabled: !_busy,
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
              'signup-alias' => Icons.sell_outlined,
              'signup-email' => Icons.mail_outline,
              _ => Icons.lock_outline,
            },
            hint: key == 'signup-email' ? 'studentid@student.uts.edu.my' : null,
            helper: helper == null ? null : s.t(helper),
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
                      size: 20,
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
      child: Scaffold(
        appBar: AppBar(
          title: const AuthBrand(color: Colors.white),
          foregroundColor: Colors.white,
          flexibleSpace: const CampusHero(radius: 0, child: SizedBox.expand()),
          backgroundColor: theme.colorScheme.primaryContainer,
          toolbarHeight: 64,
          titleSpacing: 8,
          automaticallyImplyLeading: !_busy,
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                child: _confirmation
                    ? AuthCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 16),
                            Icon(
                              Icons.mark_email_read_outlined,
                              size: 56,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              s.t('confirmationTitle'),
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 12),
                            Text(s.t('confirmationBody')),
                            const SizedBox(height: 24),
                            FilledButton(
                              key: const ValueKey('back-to-login'),
                              onPressed: () => Navigator.of(context).pop(),
                              child: Text(s.t('backToLogin')),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuthCard(
                            child: AutofillGroup(
                              child: Form(
                                key: _form,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      s.t('authCreateTitle'),
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                    field(
                                      'signup-name',
                                      'displayName',
                                      _name,
                                      maxLength: 60,
                                      autofillHints: const [AutofillHints.name],
                                    ),
                                    field(
                                      'signup-alias',
                                      'publicAlias',
                                      _alias,
                                      maxLength: 60,
                                      helper: 'authAliasHint',
                                    ),
                                    field(
                                      'signup-email',
                                      'authEmailLabel',
                                      _email,
                                      maxLength: 254,
                                      keyboard: TextInputType.emailAddress,
                                      autofillHints: const [
                                        AutofillHints.email,
                                      ],
                                      validator: (value) =>
                                          value == null ||
                                              !RegExp(
                                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                              ).hasMatch(value.trim())
                                          ? s.t('emailInvalid')
                                          : null,
                                    ),
                                    field(
                                      'signup-password',
                                      'password',
                                      _password,
                                      password: true,
                                      helper: 'authPasswordHint',
                                      autofillHints: const [
                                        AutofillHints.newPassword,
                                      ],
                                      validator: (value) =>
                                          value == null || value.length < 8
                                          ? s.t('passwordTooShort')
                                          : null,
                                    ),
                                    field(
                                      'signup-confirm',
                                      'confirmPassword',
                                      _confirm,
                                      password: true,
                                      autofillHints: const [
                                        AutofillHints.newPassword,
                                      ],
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
                                          style: TextStyle(
                                            color: theme.colorScheme.error,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    FilledButton(
                                      key: const ValueKey('signup-submit'),
                                      onPressed: _busy ? null : _submit,
                                      child: Text(
                                        s.t(_busy ? 'signingUp' : 'signUp'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(s.t('authAlreadyRegistered')),
                              TextButton(
                                key: const ValueKey('signup-sign-in'),
                                onPressed: _busy
                                    ? null
                                    : () {
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        Navigator.of(context).maybePop();
                                      },
                                child: Text(s.t('signIn')),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
