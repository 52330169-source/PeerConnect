import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';

/// Second step of registration: the 6-digit code from the email.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.auth,
    required this.pending,
  });

  final AuthService auth;
  final PendingRegistration pending;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _timer;
  late int _wait = widget.pending.resendIn;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_wait <= 1) timer.cancel();
      setState(() => _wait = _wait > 0 ? _wait - 1 : 0);
    });
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _verify() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await widget.auth.verify(widget.pending, _code.text);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        Routes.login,
        ModalRoute.withName(Routes.welcome),
      );
      _show('Your account has been created.');
    } on ApiException catch (e) {
      if (mounted) _show(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final wait = await widget.auth.resendCode(widget.pending);
      if (!mounted) return;
      _code.clear();
      setState(() => _wait = wait);
      _startCountdown();
      _show('A new code has been sent.');
    } on ApiException catch (e) {
      if (mounted) _show(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Check your email',
      subtitle: 'We sent a 6-digit code to ${widget.pending.email}.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Verification code',
              controller: _code,
              icon: Icons.pin_outlined,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.oneTimeCode],
              validator: Validators.emailCode,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'The code lasts 10 minutes. Your account is created only after '
              'it is accepted.',
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: Text(_busy ? 'Please wait...' : 'Verify email'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: _busy || _wait > 0 ? null : _resend,
              child: Text(
                _wait > 0 ? 'Send a new code in $_wait s' : 'Send a new code',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
