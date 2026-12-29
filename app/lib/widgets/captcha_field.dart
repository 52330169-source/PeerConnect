import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/validators.dart';
import '../services/auth_service.dart';
import 'app_text_field.dart';

/// Shows the server's CAPTCHA picture and collects the answer. A challenge
/// works only once, so call [CaptchaFieldState.reload] after each attempt.
class CaptchaField extends StatefulWidget {
  const CaptchaField({super.key, required this.auth});

  final AuthService auth;

  @override
  State<CaptchaField> createState() => CaptchaFieldState();
}

class CaptchaFieldState extends State<CaptchaField> {
  final _answer = TextEditingController();
  CaptchaChallenge? _challenge;
  String? _error;
  bool _loading = false;

  String? get challengeId => _challenge?.id;
  String get answer => _answer.text;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
      _challenge = null;
      _answer.clear();
    });
    try {
      final challenge = await widget.auth.fetchCaptcha();
      if (!mounted) return;
      setState(() => _challenge = challenge);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final challenge = _challenge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 70),
                padding: const EdgeInsets.all(AppSpacing.sm),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.tealSoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radius),
                ),
                child: challenge != null
                    ? Image.memory(
                        challenge.image,
                        height: 70,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        semanticLabel: 'Security code picture',
                      )
                    : _loading
                    ? const CircularProgressIndicator()
                    : Text(
                        _error ?? 'No security code loaded.',
                        textAlign: TextAlign.center,
                      ),
              ),
            ),
            IconButton(
              tooltip: 'New security code',
              onPressed: _loading ? null : reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          label: 'Code in the picture',
          controller: _answer,
          icon: Icons.shield_outlined,
          textInputAction: TextInputAction.done,
          validator: Validators.captcha,
        ),
      ],
    );
  }
}
