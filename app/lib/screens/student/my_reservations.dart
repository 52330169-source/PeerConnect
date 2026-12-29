import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/booking.dart';
import '../../services/student_service.dart';
import '../../widgets/error_box.dart';
import 'search_screen.dart';

/// The student panel's content: search, upcoming reservations and history.
class MyReservationsSection extends StatefulWidget {
  const MyReservationsSection({
    super.key,
    required this.student,
    required this.onChanged,
  });

  final StudentService student;

  /// Called after a change, so the numbers above can be reloaded.
  final VoidCallback onChanged;

  @override
  State<MyReservationsSection> createState() => _MyReservationsSectionState();
}

class _MyReservationsSectionState extends State<MyReservationsSection> {
  MyReservations? _mine;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final mine = await widget.student.reservations();
      if (mounted) setState(() => _mine = mine);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _search() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => SearchScreen(student: widget.student)),
    );
    if (!mounted) return;
    widget.onChanged();
    _load();
  }

  Future<void> _cancel(Reservation reservation) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this reservation?'),
        content: Text(
          '${reservation.subject}\n'
          '${sessionTime(context, reservation.start, reservation.end)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel reservation'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    var message = 'Reservation cancelled.';
    try {
      await widget.student.cancel(reservation.slotId);
    } on ApiException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    widget.onChanged();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    final title = Theme.of(context).textTheme.titleMedium;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _search,
          icon: const Icon(Icons.search),
          label: const Text('Find a session'),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_error != null)
          ErrorBox(message: _error!, onRetry: _load)
        else if (mine == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          Text('My reservations', style: title),
          if (mine.upcoming.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text('You have no upcoming reservations.'),
            ),
          for (final reservation in mine.upcoming) _card(reservation),
          if (mine.history.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('History', style: title),
            for (final reservation in mine.history) _card(reservation),
          ],
        ],
      ],
    );
  }

  Widget _card(Reservation r) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.subject, style: Theme.of(context).textTheme.titleMedium),
          Text(sessionTime(context, r.start, r.end)),
          Text('${r.tutor} - ${r.room}'),
          if (r.state != 'upcoming')
            Text(r.state == 'cancelled' ? 'Cancelled' : 'Completed'),
          if (r.canCancel)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _cancel(r),
                icon: const Icon(Icons.event_busy_outlined),
                label: const Text('Cancel'),
              ),
            ),
        ],
      ),
    ),
  );
}
