import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/tutoring.dart';
import '../../services/tutor_service.dart';
import '../../widgets/error_box.dart';
import 'slot_form_screen.dart';
import 'tutor_profile_screen.dart';

/// The tutor panel's content: actions and the list of sessions.
class TutorSessions extends StatefulWidget {
  const TutorSessions({
    super.key,
    required this.tutor,
    required this.onChanged,
  });

  final TutorService tutor;

  /// Called after a change, so the numbers above can be reloaded.
  final VoidCallback onChanged;

  @override
  State<TutorSessions> createState() => _TutorSessionsState();
}

class _TutorSessionsState extends State<TutorSessions> {
  List<TutorSlot>? _slots;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final slots = await widget.tutor.slots();
      if (mounted) setState(() => _slots = slots);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(Widget screen, String done) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (saved != true || !mounted) return;
    _show(done);
    widget.onChanged();
    _load();
  }

  Future<void> _remove(TutorSlot slot) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this session?'),
        content: Text('${slot.subject}\n${_when(slot)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await widget.tutor.removeSlot(slot.id);
      if (!mounted) return;
      _show('Session removed.');
      widget.onChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      _show(e.message);
    }
    _load();
  }

  String _when(TutorSlot slot) {
    final format = MaterialLocalizations.of(context);
    String time(DateTime t) =>
        format.formatTimeOfDay(TimeOfDay.fromDateTime(t));
    return '${format.formatMediumDate(slot.start)}, '
        '${time(slot.start)} - ${time(slot.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final slots = _slots;
    final upcoming = [...?slots?.where((s) => !s.past)];
    final past = [...?slots?.where((s) => s.past)];
    final title = Theme.of(context).textTheme.titleMedium;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () =>
              _open(SlotFormScreen(tutor: widget.tutor), 'Session published.'),
          icon: const Icon(Icons.add),
          label: const Text('New session'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () =>
              _open(TutorProfileScreen(tutor: widget.tutor), 'Subjects saved.'),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Subjects I teach'),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_error != null)
          ErrorBox(message: _error!, onRetry: _load)
        else if (slots == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          Text('Upcoming sessions', style: title),
          if (upcoming.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text('You have not published any upcoming sessions.'),
            ),
          for (final slot in upcoming) _card(slot),
          if (past.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Past sessions', style: title),
            for (final slot in past) _card(slot),
          ],
        ],
      ],
    );
  }

  Widget _card(TutorSlot slot) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(slot.subject, style: Theme.of(context).textTheme.titleMedium),
            Text(_when(slot)),
            Text('${slot.room} - ${slot.booked} of ${slot.capacity} booked'),
            if (slot.students.isNotEmpty)
              Text('Students: ${slot.students.join(', ')}'),
            if (!slot.past && !slot.editable)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.sm),
                child: Text('Locked: booked or already started.'),
              ),
            if (slot.editable)
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => _open(
                      SlotFormScreen(tutor: widget.tutor, slot: slot),
                      'Session updated.',
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: () => _remove(slot),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
