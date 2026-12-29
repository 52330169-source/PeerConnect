import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/captcha_field.dart';
import 'verify_email_screen.dart';

/// First step of registration. Submitting only asks the server to email a
/// code; the account is created on the next screen.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _captcha = GlobalKey<CaptchaFieldState>();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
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
      final pending = await widget.auth.register(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        captchaId: captchaId,
        captchaAnswer: captcha.answer,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              VerifyEmailScreen(auth: widget.auth, pending: pending),
        ),
      );
      // Back from the code screen: the old challenge is used up.
      if (mounted) captcha.reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      _show(e.message);
      captcha.reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'We will email you a code to verify your address.',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'Full name',
                controller: _name,
                icon: Icons.person_outline,
                keyboardType: TextInputType.name,
                autofillHints: const [AutofillHints.name],
                validator: Validators.fullName,
              ),
              const SizedBox(height: AppSpacing.md),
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
                autofillHints: const [AutofillHints.newPassword],
                validator: Validators.newPassword,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Confirm password',
                controller: _confirm,
                icon: Icons.lock_outline,
                isPassword: true,
                validator: (value) =>
                    Validators.confirmPassword(value, _password.text),
              ),
              const SizedBox(height: AppSpacing.md),
              CaptchaField(key: _captcha, auth: widget.auth),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Sending code...' : 'Create account'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () =>
                    Navigator.pushReplacementNamed(context, Routes.login),
                child: const Text('Already registered? Log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
