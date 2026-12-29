import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/network/api_client.dart';
import '../../models/admin.dart';
import '../../services/admin_service.dart';
import '../../widgets/error_box.dart';
import '../../widgets/page_body.dart';

/// Every peer tutor with their subjects and declared sessions.
class TutorDirectoryScreen extends StatefulWidget {
  const TutorDirectoryScreen({super.key, required this.admin});

  final AdminService admin;

  @override
  State<TutorDirectoryScreen> createState() => _TutorDirectoryScreenState();
}

class _TutorDirectoryScreenState extends State<TutorDirectoryScreen> {
  List<DirectoryTutor>? _tutors;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final tutors = await widget.admin.tutors();
      if (mounted) setState(() => _tutors = tutors);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tutors = _tutors;
    return PageBody(
      title: 'Tutor directory',
      children: [
        if (_error != null)
          ErrorBox(message: _error!, onRetry: _load)
        else if (tutors == null)
          const Center(child: CircularProgressIndicator())
        else if (tutors.isEmpty)
          const Text('No peer tutors yet.', textAlign: TextAlign.center)
        else
          for (final tutor in tutors)
            Card(
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text(tutor.name),
                subtitle: Text(
                  '${tutor.subjects.join(', ')}\n'
                  '${tutor.sessions.length} upcoming '
                  '${tutor.sessions.length == 1 ? 'session' : 'sessions'}',
                ),
                children: [
                  ListTile(
                    title: Text(tutor.email),
                    subtitle: tutor.bio.isEmpty ? null : Text(tutor.bio),
                  ),
                  if (tutor.sessions.isEmpty)
                    const ListTile(title: Text('No upcoming availability.')),
                  for (final s in tutor.sessions)
                    ListTile(
                      title: Text(s.subject),
                      subtitle: Text(
                        '${sessionTime(context, s.start, s.end)}\n'
                        '${s.room} - ${s.booked} of ${s.capacity} booked',
                      ),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}
