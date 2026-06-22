import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/db/local_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../auth/state/auth_provider.dart';
import '../domain/call_log.dart';
import '../state/call_provider.dart';

class CallLogScreen extends StatefulWidget {
  const CallLogScreen({super.key});

  @override
  State<CallLogScreen> createState() => _CallLogScreenState();
}

class _CallLogScreenState extends State<CallLogScreen> {
  late final LocalStore _store;
  late final CallProvider _call;
  bool _loading = true;
  List<CallLog> _logs = const [];

  @override
  void initState() {
    super.initState();
    _store = context.read<LocalStore>();
    _call = context.read<CallProvider>();
    _call.addListener(_onCallChanged);
    _load();
  }

  void _onCallChanged() {
    if (_call.state == CallState.idle && mounted) _load();
  }

  Future<void> _load() async {
    final owner = context.read<AuthProvider>().user?.id;
    if (owner == null) {
      setState(() {
        _logs = const [];
        _loading = false;
      });
      return;
    }
    final logs = await _store.loadCallLogs(owner);
    if (!mounted) return;
    setState(() {
      _logs = logs;
      _loading = false;
    });
  }

  Future<void> _clear() async {
    final owner = context.read<AuthProvider>().user?.id;
    if (owner == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear call history?'),
        content: const Text('This removes all call logs from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.clearCallLogs(owner);
    _load();
  }

  void _callBack(CallLog log, {required bool video}) {
    _call.startCall(
      conversationId: log.conversationId,
      peerId: log.peerId,
      peerName: log.peerName,
      video: video,
    );
  }

  @override
  void dispose() {
    _call.removeListener(_onCallChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Calls',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_logs.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear history',
              onPressed: _clear,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _logs.isEmpty
          ? _empty()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                itemCount: _logs.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, indent: 72, color: AppColors.divider),
                itemBuilder: (_, i) => _tile(_logs[i]),
              ),
            ),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.call_outlined, size: 56, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          Text(
            'No calls yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your voice and video calls will appear here.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _tile(CallLog log) {
    final outgoing = log.direction == CallDirection.outgoing;
    final missed = log.isMissed;
    final arrow = outgoing ? Icons.call_made : Icons.call_received;
    final arrowColor = missed ? AppColors.danger : const Color(0xFF2BB673);

    return ListTile(
      leading: AppAvatar(name: log.peerName, radius: 22),
      title: Text(
        log.peerName.isEmpty ? 'Unknown' : log.peerName,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: missed ? AppColors.danger : AppColors.textPrimary,
        ),
      ),
      subtitle: Row(
        children: [
          Icon(arrow, size: 14, color: arrowColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              _subtitle(log),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
      trailing: IconButton(
        icon: Icon(
          log.video ? Icons.videocam : Icons.call,
          color: AppColors.primary,
        ),
        onPressed: () => _callBack(log, video: log.video),
      ),
    );
  }

  String _subtitle(CallLog log) {
    final when = formatListTimestamp(log.startedAt);
    final label = switch (log.status) {
      CallLogStatus.missed => 'Missed',
      CallLogStatus.declined => 'Declined',
      CallLogStatus.canceled => 'Cancelled',
      CallLogStatus.answered =>
        log.durationSec > 0 ? _duration(log.durationSec) : 'Answered',
    };
    final kind = log.video ? 'Video' : 'Voice';
    return '$kind · $label · $when';
  }

  String _duration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return m > 0 ? '${m}m ${s}s' : '${s}s';
  }
}
