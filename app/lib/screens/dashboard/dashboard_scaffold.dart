import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/session_controller.dart';
import '../../widgets/error_box.dart';

/// The layout shared by the three panels: header, server numbers, the panel's
/// content, refresh and log out.
class DashboardScaffold extends StatefulWidget {
  const DashboardScaffold({
    super.key,
    required this.session,
    required this.panel,
    this.switcher,
    this.content,
  });

  final SessionController session;
  final Panel panel;

  /// Lets a tutor move between their two panels.
  final Widget? switcher;

  /// Extra working content; call the argument to reload the numbers above.
  final Widget Function(VoidCallback reload)? content;

  @override
  State<DashboardScaffold> createState() => _DashboardScaffoldState();
}

class _DashboardScaffoldState extends State<DashboardScaffold> {
  late Future<List<SummaryItem>> _summary = _load();
  bool _leaving = false;
  int _refreshes = 0;

  Future<List<SummaryItem>> _load() => widget.session.summary(widget.panel);

  Future<void> _logout() async {
    setState(() => _leaving = true);
    await widget.session.logout();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final user = widget.session.user;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.white,
        title: Text('${widget.panel.title} panel'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => setState(() {
              _summary = _load();
              _refreshes++;
            }),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: _leaving ? null : _logout,
            icon: _leaving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Hello, ${user?.fullName ?? ''}',
                      style: text.headlineSmall,
                    ),
                    Text(user?.email ?? ''),
                    const SizedBox(height: AppSpacing.md),
                    if (widget.switcher != null) ...[
                      widget.switcher!,
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _summaryCard(),
                    if (widget.content != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      KeyedSubtree(
                        key: ValueKey(_refreshes),
                        child: widget.content!(
                          () => setState(() {
                            _summary = _load();
                          }),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: FutureBuilder<List<SummaryItem>>(
          future: _summary,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final error = snapshot.error;
            if (error != null) {
              return ErrorBox(
                message: error is ApiException
                    ? error.message
                    : 'Could not load this panel.',
                onRetry: () => setState(() {
                  _summary = _load();
                }),
              );
            }
            return Column(
              children: [
                for (final item in snapshot.data ?? const <SummaryItem>[])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.label),
                    trailing: Text(
                      '${item.value}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
