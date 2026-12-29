import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/admin.dart';
import '../../services/admin_service.dart';
import '../../widgets/error_box.dart';
import '../../widgets/page_body.dart';

/// Active and past reservations, filtered by date, subject and room.
class ReservationHistoryScreen extends StatefulWidget {
  const ReservationHistoryScreen({super.key, required this.admin});

  final AdminService admin;

  @override
  State<ReservationHistoryScreen> createState() =>
      _ReservationHistoryScreenState();
}

class _ReservationHistoryScreenState extends State<ReservationHistoryScreen> {
  String _view = 'all';
  int? _subjectId;
  int? _roomId;
  DateTimeRange? _dates;
  final _rows = <AdminReservation>[];
  List<NamedId> _subjects = const [];
  List<NamedId> _rooms = const [];
  bool _hasMore = false;
  bool _loading = true;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Loads the first page, or the next one when [more] is true.
  Future<void> _load({bool more = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) _rows.clear();
    });
    final dates = _dates;
    try {
      final page = await widget.admin.reservations(
        view: _view,
        subjectId: _subjectId,
        roomId: _roomId,
        from: dates?.start,
        // The last chosen day counts in full.
        to: dates == null
            ? null
            : DateTime(dates.end.year, dates.end.month, dates.end.day + 1),
        offset: more ? _rows.length : 0,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _rows.addAll(page.reservations);
        _hasMore = page.hasMore;
        _subjects = page.subjects;
        _rooms = page.rooms;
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

  Future<void> _pickDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dates,
      firstDate: DateTime(today.year - 2),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    _dates = picked;
    _load();
  }

  Widget _filter(
    String label,
    String all,
    List<NamedId> options,
    int? value,
    void Function(int?) set,
  ) => DropdownButtonFormField<int>(
    key: ValueKey('$label-$value-${options.length}'),
    initialValue: value ?? 0,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      DropdownMenuItem(value: 0, child: Text(all)),
      for (final option in options)
        DropdownMenuItem(value: option.id, child: Text(option.name)),
    ],
    onChanged: (choice) {
      set(choice == 0 ? null : choice);
      _load();
    },
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.md);
    final format = MaterialLocalizations.of(context);
    final dates = _dates;

    return PageBody(
      title: 'Reservation history',
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'all', label: Text('All')),
            ButtonSegment(value: 'active', label: Text('Active')),
            ButtonSegment(value: 'history', label: Text('Past')),
          ],
          selected: {_view},
          showSelectedIcon: false,
          onSelectionChanged: (choice) {
            _view = choice.first;
            _load();
          },
        ),
        gap,
        _filter(
          'Subject',
          'All subjects',
          _subjects,
          _subjectId,
          (v) => _subjectId = v,
        ),
        gap,
        _filter('Room', 'All rooms', _rooms, _roomId, (v) => _roomId = v),
        gap,
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDates,
                icon: const Icon(Icons.date_range),
                label: Text(
                  dates == null
                      ? 'Any date'
                      : '${format.formatShortDate(dates.start)} - '
                            '${format.formatShortDate(dates.end)}',
                ),
              ),
            ),
            if (dates != null)
              IconButton(
                tooltip: 'Any date',
                onPressed: () {
                  _dates = null;
                  _load();
                },
                icon: const Icon(Icons.clear),
              ),
          ],
        ),
        gap,
        for (final r in _rows)
          Card(
            child: ListTile(
              title: Text(r.subject),
              subtitle: Text(
                '${sessionTime(context, r.start, r.end)}\n'
                'Student: ${r.student}\n'
                'Tutor: ${r.tutor} - ${r.room}\n'
                '${r.state[0].toUpperCase()}${r.state.substring(1)}',
              ),
            ),
          ),
        if (_error != null)
          ErrorBox(message: _error!, onRetry: _load)
        else if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_rows.isEmpty)
          const Text(
            'No reservations match these filters.',
            textAlign: TextAlign.center,
          )
        else if (_hasMore)
          OutlinedButton(
            onPressed: () => _load(more: true),
            child: const Text('Load more'),
          ),
      ],
    );
  }
}
