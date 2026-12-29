import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../services/session_controller.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/captcha_field.dart';

/// Logging in changes the session; the app then opens the right panel itself.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth, required this.session});

  final AuthService auth;
  final SessionController session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _captcha = GlobalKey<CaptchaFieldState>();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final captcha = _captcha.currentState!;
    final captchaId = captcha.challengeId;
    if (captchaId == null) {
      _show('Load a security code first.');
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.session.login(
        email: _email.text,
        password: _password.text,
        captchaId: captchaId,
        captchaAnswer: captcha.answer,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _show(e.message);
      // Each challenge works once, so a new one is needed.
      captcha.reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Log in to manage your study sessions.',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'Email',
                controller: _email,
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: Validators.email,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Password',
                controller: _password,
                icon: Icons.lock_outline,
                isPassword: true,
                autofillHints: const [AutofillHints.password],
                validator: Validators.requiredPassword,
              ),
              const SizedBox(height: AppSpacing.md),
              CaptchaField(key: _captcha, auth: widget.auth),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Logging in...' : 'Log in'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () =>
                    Navigator.pushReplacementNamed(context, Routes.register),
                child: const Text('New here? Create an account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
