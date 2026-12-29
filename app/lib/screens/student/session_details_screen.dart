import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/booking.dart';
import '../../services/student_service.dart';
import '../../widgets/error_box.dart';
import '../../widgets/page_body.dart';

/// Tutor, room and remaining seats, read fresh from the server, and booking.
class SessionDetailsScreen extends StatefulWidget {
  const SessionDetailsScreen({
    super.key,
    required this.student,
    required this.slotId,
  });

  final StudentService student;
  final int slotId;

  @override
  State<SessionDetailsScreen> createState() => _SessionDetailsScreenState();
}

class _SessionDetailsScreenState extends State<SessionDetailsScreen> {
  SessionDetails? _details;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final details = await widget.student.details(widget.slotId);
      if (mounted) setState(() => _details = details);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _reserve() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.student.reserve(widget.slotId);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Your seat is reserved.')));
      }
    } on ApiException catch (e) {
      // Somebody may have taken the last seat a moment ago.
      if (mounted) setState(() => _error = e.message);
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  String _explain(BookingState state) => switch (state) {
    BookingState.available => '',
    BookingState.booked => 'You have booked this session.',
    BookingState.own => 'This is your own session.',
    BookingState.started => 'This session has already started.',
    BookingState.full => 'This session is full.',
    BookingState.conflict => 'You already have a session during this time.',
  };

  @override
  Widget build(BuildContext context) {
    final details = _details;
    final text = Theme.of(context).textTheme;
    const gap = SizedBox(height: AppSpacing.md);

    if (details == null) {
      return PageBody(
        title: 'Session',
        children: [
          if (_error == null)
            const Center(child: CircularProgressIndicator())
          else
            ErrorBox(message: _error!),
        ],
      );
    }
    final session = details.session;

    return PageBody(
      title: 'Session',
      children: [
        Text(session.subject, style: text.headlineSmall),
        Text(sessionTime(context, session.start, session.end)),
        gap,
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(session.tutor),
            subtitle: Text(
              [
                if (details.tutorBio.isNotEmpty) details.tutorBio,
                'Teaches: ${details.tutorSubjects.join(', ')}',
              ].join('\n'),
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.meeting_room_outlined),
            title: Text(session.room),
            subtitle: Text(
              '${session.location}\nRoom holds ${session.roomCapacity}',
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.event_seat_outlined),
            title: Text(
              '${session.seatsLeft} of ${session.capacity} seats left',
            ),
          ),
        ),
        gap,
        if (_error != null) ...[ErrorBox(message: _error!), gap],
        if (details.state == BookingState.available)
          FilledButton(
            onPressed: _busy ? null : _reserve,
            child: Text(_busy ? 'Reserving...' : 'Reserve my seat'),
          )
        else
          Text(_explain(details.state), textAlign: TextAlign.center),
      ],
    );
  }
}
