import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../services/health_service.dart';

/// A small line showing whether the server is reachable. Tap to check again.
class ConnectionStatusBar extends StatefulWidget {
  const ConnectionStatusBar({super.key, required this.service});

  final HealthService service;

  @override
  State<ConnectionStatusBar> createState() => _ConnectionStatusBarState();
}

class _ConnectionStatusBarState extends State<ConnectionStatusBar> {
  /// Null while a check is running.
  ConnectionStatus? _status;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final status = await widget.service.check();
    if (mounted) setState(() => _status = status);
  }

  void _retry() {
    setState(() => _status = null);
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final icon = switch (status) {
      null => Icons.sync,
      ConnectionStatus.connected => Icons.cloud_done_outlined,
      _ => Icons.cloud_off_outlined,
    };

    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: status == ConnectionStatus.connected
            ? AppColors.tealBright
            : AppColors.tealSoft,
      ),
      onPressed: status == null ? null : _retry,
      icon: Icon(icon, size: 18),
      label: Text(
        status == null ? 'Checking connection...' : status.label,
        textAlign: TextAlign.center,
      ),
    );
  }
}
