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
    // Spread spare height across the header and card rather than leaving it
    // below the form. Compact screens and the open keyboard keep tight spacing.
    final extraSpace =
        ((MediaQuery.sizeOf(context).height -
                MediaQuery.paddingOf(context).vertical -
                MediaQuery.viewInsetsOf(context).bottom -
                640)
            .clamp(0.0, 160.0)
            .toDouble()) /
        2;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthHero(
                      title: s.t('adminAuthTagline'),
                      caption: s.t('authSignInCaption'),
                      extraPadding: extraSpace,
                      compact: MediaQuery.viewInsetsOf(context).bottom > 0,
                    ),
                    Transform.translate(
                      offset: const Offset(0, -16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AuthCard(
                              padding: EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 20 + extraSpace / 4,
                              ),
                              child: AutofillGroup(
                                child: Form(
                                  key: _form,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        s.t('loginWelcome'),
                                        style: theme.textTheme.headlineSmall,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        s.t('authSignInCaption'),
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 18),
                                      AuthField(
                                        label: s.t(
                                          widget.emailOnly
                                              ? 'authEmailLabel'
                                              : 'loginIdentifier',
                                        ),
                                        child: TextFormField(
                                          key: const ValueKey(
                                            'login-identifier',
                                          ),
                                          controller: _identifier,
                                          enabled: !_busy,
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
                                          validator: (value) =>
                                              value == null ||
                                                  value.trim().isEmpty
                                              ? s.t('identifierRequired')
                                              : widget.emailOnly &&
                                                    !RegExp(
                                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                                    ).hasMatch(value.trim())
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
                                          obscureText: _obscure,
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          autofillHints: const [
                                            AutofillHints.password,
                                          ],
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: (_) => _submit(),
                                          decoration: authInput(
                                            context,
                                            icon: Icons.lock_outline,
                                            suffix: IconButton(
                                              tooltip: s.t(
                                                _obscure
                                                    ? 'showPassword'
                                                    : 'hidePassword',
                                              ),
                                              onPressed: _busy
                                                  ? null
                                                  : () => setState(
                                                      () =>
                                                          _obscure = !_obscure,
                                                    ),
                                              icon: Icon(
                                                _obscure
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                          .visibility_off_outlined,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          validator: (value) =>
                                              value == null || value.isEmpty
                                              ? s.t('passwordRequired')
                                              : null,
                                        ),
                                      ),
                                      if (widget.onForgotPassword != null)
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            key: const ValueKey(
                                              'forgot-password',
                                            ),
                                            onPressed: _busy
                                                ? null
                                                : widget.onForgotPassword,
                                            child: Text(s.t('forgotPassword')),
                                          ),
                                        ),
                                      if (_errorKey != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 12,
                                          ),
                                          child: Semantics(
                                            liveRegion: true,
                                            child: Text(
                                              s.t(_errorKey!),
                                              key: const ValueKey(
                                                'login-error',
                                              ),
                                              style: TextStyle(
                                                color: theme.colorScheme.error,
                                              ),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 18),
                                      FilledButton(
                                        key: const ValueKey('login-submit'),
                                        onPressed: _busy ? null : _submit,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                s.t(
                                                  _busy
                                                      ? 'signingIn'
                                                      : 'signIn',
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            if (_busy)
                                              const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            else
                                              const Icon(
                                                Icons.arrow_forward,
                                                size: 20,
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (widget.onCreateAccount != null) ...[
                                        const SizedBox(height: 12),
                                        Wrap(
                                          alignment: WrapAlignment.center,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              s.t('authNewHere'),
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            TextButton(
                                              key: const ValueKey(
                                                'create-account',
                                              ),
                                              onPressed: _busy
                                                  ? null
                                                  : widget.onCreateAccount,
                                              child: Text(s.t('signUp')),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (widget.connectionUnavailable)
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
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
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        widget.onPreview!();
                                      },
                                child: Text(s.t('previewDashboard')),
                              ),
                            if (MediaQuery.viewInsetsOf(context).bottom == 0)
                              const AuthCampusFooter(),
                          ],
                        ),
                      ),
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
