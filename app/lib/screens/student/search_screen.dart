import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/booking.dart';
import '../../services/student_service.dart';
import '../../widgets/error_box.dart';
import '../../widgets/page_body.dart';
import 'session_details_screen.dart';

/// Finds sessions by subject, date and preferred time window.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.student});

  final StudentService student;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  int? _subjectId;
  DateTime? _date;
  int _from = 0; // hours of the chosen day
  int _to = 24;
  SearchResult? _result;
  String? _error;
  bool _loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    final date = _date;
    try {
      final result = await widget.student.search(
        subjectId: _subjectId,
        from: date == null
            ? null
            : DateTime(date.year, date.month, date.day, _from),
        // Hour 24 rolls over to midnight at the end of the day.
        to: date == null
            ? null
            : DateTime(date.year, date.month, date.day, _to),
      );
      // Ignore a slow answer to filters that have since changed.
      if (!mounted || request != _request) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 179)),
    );
    if (picked == null) return;
    _date = picked;
    _search();
  }

  Future<void> _open(SessionOffer session) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            SessionDetailsScreen(student: widget.student, slotId: session.id),
      ),
    );
    // A booking there changes what is still on offer.
    if (mounted) _search();
  }

  Widget _hour(
    String label,
    int value,
    int first,
    int last,
    void Function(int) set,
  ) {
    final format = MaterialLocalizations.of(context);
    return DropdownButtonFormField<int>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (var h = first; h <= last; h++)
          DropdownMenuItem(
            value: h,
            child: Text(
              h == 24
                  ? 'Midnight'
                  : format.formatTimeOfDay(TimeOfDay(hour: h, minute: 0)),
            ),
          ),
      ],
      onChanged: _date == null
          ? null
          : (choice) {
              set(choice!);
              _search();
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    const gap = SizedBox(height: AppSpacing.md);

    return PageBody(
      title: 'Find a session',
      children: [
        DropdownButtonFormField<int>(
          key: ValueKey('subject-$_subjectId-${result?.subjects.length}'),
          initialValue: _subjectId ?? 0,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Subject'),
          items: [
            const DropdownMenuItem(value: 0, child: Text('All subjects')),
            for (final s in result?.subjects ?? const [])
              DropdownMenuItem(value: s.id, child: Text(s.name)),
          ],
          onChanged: (value) {
            _subjectId = value == 0 ? null : value;
            _search();
          },
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today),
                label: Text(
                  _date == null
                      ? 'Any date'
                      : MaterialLocalizations.of(context)
                            .formatMediumDate(_date!),
                ),
              ),
            ),
            if (_date != null)
              IconButton(
                tooltip: 'Any date',
                onPressed: () {
                  _date = null;
                  _from = 0;
                  _to = 24;
                  _search();
                },
                icon: const Icon(Icons.clear),
              ),
          ],
        ),
        gap,
        Row(
          children: [
            Expanded(
              child: _hour('From', _from, 0, 23, (h) {
                _from = h;
                if (_to <= h) _to = 24;
              }),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _hour('Until', _to, _from + 1, 24, (h) => _to = h)),
          ],
        ),
        if (_date == null)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: Text('Choose a date to set a time window.'),
          ),
        gap,
        if (_error != null)
          ErrorBox(message: _error!, onRetry: _search)
        else if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (result!.sessions.isEmpty)
          const Text(
            'No sessions match. Try another subject, date or time.',
            textAlign: TextAlign.center,
          )
        else
          for (final session in result.sessions)
            Card(
              child: ListTile(
                title: Text(session.subject),
                subtitle: Text(
                  '${sessionTime(context, session.start, session.end)}\n'
                  '${session.tutor} - ${session.room}\n'
                  '${session.seatsLeft} of ${session.capacity} seats left',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(session),
              ),
            ),
      ],
    );
  }
}
