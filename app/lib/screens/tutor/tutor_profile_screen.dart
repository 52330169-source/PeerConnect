import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/tutoring.dart';
import '../../services/tutor_service.dart';
import '../../widgets/error_box.dart';

/// Becoming a tutor, and later changing subjects. Returns true when saved.
class TutorProfileScreen extends StatefulWidget {
  const TutorProfileScreen({super.key, required this.tutor});

  final TutorService tutor;

  @override
  State<TutorProfileScreen> createState() => _TutorProfileScreenState();
}

class _TutorProfileScreenState extends State<TutorProfileScreen> {
  final _bio = TextEditingController();
  final _selected = <int>{};
  TutorProfile? _profile;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final profile = await widget.tutor.profile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _bio.text = profile.bio;
        _selected.addAll([
          for (final subject in profile.subjects)
            if (subject.selected) subject.id,
        ]);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    if (_selected.isEmpty) {
      setState(() => _error = 'Choose at least one subject.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.tutor.saveProfile(_selected, _bio.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final isTutor = profile?.isTutor ?? false;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.white,
        title: Text(isTutor ? 'Subjects I teach' : 'Become a peer tutor'),
      ),
      body: SafeArea(
        child: profile == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: ErrorBox(message: _error!, onRetry: _load),
                      ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      const Text('Choose the subjects you can help with.'),
                      const SizedBox(height: AppSpacing.sm),
                      Card(
                        child: Column(
                          children: [
                            for (final subject in profile.subjects)
                              CheckboxListTile(
                                title: Text(subject.name),
                                subtitle: Text(subject.code),
                                value: _selected.contains(subject.id),
                                onChanged: (checked) => setState(() {
                                  checked == true
                                      ? _selected.add(subject.id)
                                      : _selected.remove(subject.id);
                                }),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _bio,
                        maxLength: 500,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Short introduction (optional)',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_error != null) ...[
                        ErrorBox(message: _error!),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      FilledButton(
                        onPressed: _busy ? null : _save,
                        child: Text(
                          _busy
                              ? 'Saving...'
                              : isTutor
                              ? 'Save subjects'
                              : 'Register as tutor',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
