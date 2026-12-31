import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../widgets/auth_components.dart';
import '../../../app/student_auth.dart';

/// UI only. Successful authentication and session management belong to the host.
class SignInPage extends StatefulWidget {
  const SignInPage({
    super.key,
    this.onSignIn,
    this.onPreview,
    this.emailOnly = false,
    this.onCreateAccount,
    this.onForgotPassword,
    this.connectionUnavailable = false,
  });
  final bool emailOnly;
  final bool connectionUnavailable;
  final VoidCallback? onCreateAccount;
  final VoidCallback? onForgotPassword;
  final Future<void> Function(String identifier, String password)? onSignIn;
  final VoidCallback? onPreview;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _errorKey;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.onSignIn == null) {
      setState(() => _errorKey = 'authNotConnected');
      return;
    }
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await widget.onSignIn!(_identifier.text.trim(), _password.text);
      if (mounted) _password.clear();
    } catch (error) {
      if (mounted) setState(() => _errorKey = authErrorKey(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy,
      child: AuthLayout(
        title: s.t('loginWelcome'),
        caption: s.t('authStudentSignInCaption'),
        child: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthField(
                  label: s.t(
                    widget.emailOnly ? 'authStudentEmail' : 'loginIdentifier',
                  ),
                  child: TextFormField(
                    key: const ValueKey('login-identifier'),
                    controller: _identifier,
                    enabled: !_busy,
                    style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16),
                    keyboardType: widget.emailOnly
                        ? TextInputType.emailAddress
                        : TextInputType.text,
                    autofillHints: [
                      widget.emailOnly
                          ? AutofillHints.email
                          : AutofillHints.username,
                    ],
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    maxLength: 254,
                    decoration: authInput(
                      context,
                      icon: Icons.mail_outline,
                      hint: widget.emailOnly
                          ? 'studentid@student.uts.edu.my'
                          : null,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? s.t('identifierRequired')
                        : widget.emailOnly &&
                              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(value.trim())
                        ? s.t('emailInvalid')
                        : null,
                  ),
                ),
                const SizedBox(height: 18),
                AuthField(
                  label: s.t('password'),
                  child: TextFormField(
                    key: const ValueKey('login-password'),
                    controller: _password,
                    enabled: !_busy,
                    style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16),
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: authInput(
                      context,
                      icon: Icons.lock_outline,
                      suffix: IconButton(
                        tooltip: s.t(
                          _obscure ? 'showPassword' : 'hidePassword',
                        ),
                        onPressed: _busy
                            ? null
                            : () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 23,
                        ),
                      ),
                    ),
                    validator: (value) => value == null || value.isEmpty
                        ? s.t('passwordRequired')
                        : null,
                  ),
                ),
                if (widget.onForgotPassword != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const ValueKey('forgot-password'),
                      style: TextButton.styleFrom(
                        textStyle: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: _busy ? null : widget.onForgotPassword,
                      child: Text(s.t('forgotPassword')),
                    ),
                  ),
                if (_errorKey != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        s.t(_errorKey!),
                        key: const ValueKey('login-error'),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                const SizedBox(height: 32),
                FilledButton(
                  key: const ValueKey('login-submit'),
                  style: authButtonStyle(context),
                  onPressed: _busy ? null : _submit,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(s.t(_busy ? 'signingIn' : 'signIn')),
                      ),
                      const SizedBox(width: 10),
                      if (_busy)
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onPrimary,
                          ),
                        )
                      else
                        const Icon(Icons.arrow_forward, size: 22),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.onCreateAccount != null)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    s.t('authNewHere'),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 14),
                  ),
                  TextButton(
                    key: const ValueKey('create-account'),
                    onPressed: _busy ? null : widget.onCreateAccount,
                    child: Text(
                      s.t('signUp'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            if (widget.connectionUnavailable)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  s.t('authSetupRequired'),
                  textAlign: TextAlign.center,
                ),
              ),
            if (widget.onPreview != null)
              TextButton(
                key: const ValueKey('preview-dashboard'),
                onPressed: _busy
                    ? null
                    : () {
                        _password.clear();
                        FocusManager.instance.primaryFocus?.unfocus();
                        widget.onPreview!();
                      },
                child: Text(s.t('previewDashboard')),
              ),
          ],
        ),
      ),
    );
  }
}
