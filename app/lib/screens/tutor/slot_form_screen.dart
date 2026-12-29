import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/tutoring.dart';
import '../../services/tutor_service.dart';
import '../../widgets/error_box.dart';

/// Creates a session, or edits [slot]. Returns true when saved. The server
/// checks every rule again; this form only offers sensible choices.
class SlotFormScreen extends StatefulWidget {
  const SlotFormScreen({super.key, required this.tutor, this.slot});

  final TutorService tutor;
  final TutorSlot? slot;

  @override
  State<SlotFormScreen> createState() => _SlotFormScreenState();
}

class _SlotFormScreenState extends State<SlotFormScreen> {
  SlotOptions? _options;
  int? _subjectId;
  int? _roomId;
  DateTime? _date;
  int? _start; // minutes after midnight
  int? _end;
  int _seats = 1;
  String? _error;
  bool _busy = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final slot = widget.slot;
    if (slot != null) {
      _subjectId = slot.subjectId;
      _roomId = slot.roomId;
      _date = DateUtils.dateOnly(slot.start);
      _start = slot.start.hour * 60 + slot.start.minute;
      _end = slot.end.hour * 60 + slot.end.minute;
      _seats = slot.capacity;
    }
    _loadOptions();
  }

  DateTime? _at(int? minutes) {
    final date = _date;
    if (date == null || minutes == null) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      minutes ~/ 60,
      minutes % 60,
    );
  }

  Room? get _room {
    for (final room in _options?.rooms ?? const <Room>[]) {
      if (room.id == _roomId) return room;
    }
    return null;
  }

  /// Reloaded whenever the time changes, to show which rooms are free.
  Future<void> _loadOptions() async {
    final request = ++_request;
    try {
      final options = await widget.tutor.options(
        start: _at(_start),
        end: _at(_end),
        slotId: widget.slot?.id,
      );
      // Ignore a slow answer about a time that has since changed.
      if (!mounted || request != _request) return;
      setState(() {
        _options = options;
        if (!options.subjects.any((s) => s.id == _subjectId)) {
          _subjectId = options.subjects.length == 1
              ? options.subjects.first.id
              : null;
        }
        final room = _room;
        if (room == null || !room.free) _roomId = null;
      });
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() => _error = e.message);
    }
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date != null && !_date!.isBefore(today) ? _date : today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 179)),
    );
    if (picked == null) return;
    setState(() => _date = picked);
    _loadOptions();
  }

  Future<void> _save() async {
    final start = _at(_start);
    final end = _at(_end);
    String? problem;
    if (_subjectId == null) {
      problem = 'Choose a subject.';
    } else if (start == null || end == null) {
      problem = 'Choose a date, start time and end time.';
    } else if (!start.isAfter(DateTime.now())) {
      problem = 'The start time is in the past.';
    } else if (_roomId == null) {
      problem = 'Choose a room.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.tutor.saveSlot(
        id: widget.slot?.id,
        subjectId: _subjectId!,
        roomId: _roomId!,
        start: start!,
        end: end!,
        capacity: _seats,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
      _loadOptions(); // somebody may have just taken the room
    }
  }

  /// Orders the clock from 7:00, so night hours come last.
  static int _fromMorning(int minutes) => (minutes - 7 * 60) % (24 * 60);

  /// Quarter-hour choices, always including the value already chosen.
  List<DropdownMenuItem<int>> _times(int first, int last, int? chosen) {
    final values = <int>{
      for (var m = first; m <= last; m += 15) m,
      ?chosen,
    }.toList()..sort((a, b) => _fromMorning(a).compareTo(_fromMorning(b)));
    final format = MaterialLocalizations.of(context);
    return [
      for (final m in values)
        DropdownMenuItem(
          value: m,
          child: Text(
            format.formatTimeOfDay(TimeOfDay(hour: m ~/ 60, minute: m % 60)),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.white,
        title: Text(widget.slot == null ? 'New session' : 'Edit session'),
      ),
      body: SafeArea(
        child: _options == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: ErrorBox(
                          message: _error!,
                          onRetry: () {
                            setState(() => _error = null);
                            _loadOptions();
                          },
                        ),
                      ),
              )
            : _form(_options!),
      ),
    );
  }

  Widget _form(SlotOptions options) {
    final start = _start;
    final room = _room;
    final maxSeats = room?.capacity ?? 1;
    const gap = SizedBox(height: AppSpacing.md);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            DropdownButtonFormField<int>(
              key: ValueKey('subject-$_subjectId'),
              initialValue: _subjectId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Subject'),
              items: [
                for (final s in options.subjects)
                  DropdownMenuItem(value: s.id, child: Text(s.name)),
              ],
              onChanged: (value) => setState(() => _subjectId = value),
            ),
            gap,
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(
                _date == null
                    ? 'Choose a date'
                    : MaterialLocalizations.of(context).formatFullDate(_date!),
              ),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('start-$_start'),
                    initialValue: _start,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Start'),
                    items: _times(0, 23 * 60 + 15, _start),
                    onChanged: (value) {
                      setState(() {
                        _start = value;
                        // Keep the end valid: one hour unless still fine.
                        final end = _end;
                        if (end == null ||
                            end - value! < 30 ||
                            end - value > 180) {
                          _end = (value! + 60).clamp(0, 23 * 60 + 45);
                        }
                      });
                      _loadOptions();
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('end-$_start-$_end'),
                    initialValue: _end,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'End'),
                    items: start == null
                        ? const []
                        : _times(
                            start + 30,
                            (start + 180).clamp(0, 23 * 60 + 45),
                            _end,
                          ),
                    onChanged: start == null
                        ? null
                        : (value) {
                            setState(() => _end = value);
                            _loadOptions();
                          },
                  ),
                ),
              ],
            ),
            gap,
            DropdownButtonFormField<int>(
              key: ValueKey('room-$_roomId-$_request'),
              initialValue: _roomId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Room'),
              items: [
                for (final r in options.rooms)
                  DropdownMenuItem(
                    value: r.id,
                    enabled: r.free,
                    child: Text(
                      '${r.name} (up to ${r.capacity})'
                      '${r.free ? '' : ' - booked'}',
                      style: r.free
                          ? null
                          : TextStyle(color: Theme.of(context).disabledColor),
                    ),
                  ),
              ],
              onChanged: (value) => setState(() {
                _roomId = value;
                _seats = _seats.clamp(1, _room?.capacity ?? 1);
              }),
            ),
            if (room != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(room.location),
            ],
            gap,
            Row(
              children: [
                const Expanded(child: Text('Seats for students')),
                IconButton(
                  tooltip: 'Fewer seats',
                  onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$_seats', style: Theme.of(context).textTheme.titleLarge),
                IconButton(
                  tooltip: 'More seats',
                  onPressed: _seats < maxSeats
                      ? () => setState(() => _seats++)
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            gap,
            if (_error != null) ...[ErrorBox(message: _error!), gap],
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving...' : 'Save session'),
            ),
          ],
        ),
      ),
    );
  }
}
