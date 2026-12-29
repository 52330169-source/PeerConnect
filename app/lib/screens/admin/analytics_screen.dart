import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/admin.dart';
import '../../services/admin_service.dart';
import '../../widgets/bar_chart.dart';
import '../../widgets/error_box.dart';
import '../../widgets/page_body.dart';

enum _Measure {
  students('Students', 'students helped'),
  sessions('Sessions', 'sessions held'),
  unique('Unique', 'different students');

  const _Measure(this.label, this.unit);

  final String label;
  final String unit;

  int of(Helper helper) => switch (this) {
    students => helper.studentsHelped,
    sessions => helper.sessionsHeld,
    unique => helper.uniqueStudents,
  };
}

/// Which students have helped the most, from finished sessions.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.admin});

  final AdminService admin;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  Analytics? _data;
  String? _error;
  _Measure _measure = _Measure.students;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await widget.admin.analytics();
      if (mounted) setState(() => _data = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Widget _chart(String title, List<(String, int)> values, String unit) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          BarChart(values: values, unit: unit),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final helpers = [...?data?.helpers]
      ..sort((a, b) => _measure.of(b).compareTo(_measure.of(a)));

    return PageBody(
      title: 'Top helpers',
      children: [
        if (_error != null)
          ErrorBox(message: _error!, onRetry: _load)
        else if (data == null)
          const Center(child: CircularProgressIndicator())
        else if (helpers.isEmpty)
          const Text(
            'No finished sessions with students yet.',
            textAlign: TextAlign.center,
          )
        else ...[
          SegmentedButton<_Measure>(
            segments: [
              for (final m in _Measure.values)
                ButtonSegment(value: m, label: Text(m.label)),
            ],
            selected: {_measure},
            showSelectedIcon: false,
            onSelectionChanged: (choice) =>
                setState(() => _measure = choice.first),
          ),
          const SizedBox(height: AppSpacing.md),
          _chart('Top tutors by ${_measure.unit}', [
            for (final h in helpers) (h.name, _measure.of(h)),
          ], _measure.unit),
          _chart(
            'Students helped by subject',
            data.subjects,
            'students helped',
          ),
          const Text('Counts finished sessions with at least one booking.'),
        ],
      ],
    );
  }
}
