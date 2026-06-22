import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_url.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/state_views.dart';
import '../data/user_repository.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final UserRepository _repo;
  bool _loading = true;
  String? _error;
  List<User> _users = const [];
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _repo = context.read<UserRepository>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await _repo.blocked();
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _unblock(User user) async {
    setState(() => _busy.add(user.id));
    try {
      await _repo.unblock(user.id);
      if (!mounted) return;
      setState(() {
        _users = _users.where((u) => u.id != user.id).toList();
        _busy.remove(user.id);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unblocked ${user.username}')));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy.remove(user.id));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return StateView.connectionLost(onRetry: _load);
    if (_users.isEmpty) {
      return Center(
        child: Text(
          "You haven't blocked anyone.",
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return ListView.separated(
      itemCount: _users.length,
      separatorBuilder: (_, __) =>
          Divider(height: 1, indent: 72, color: AppColors.divider),
      itemBuilder: (_, i) {
        final u = _users[i];
        final busy = _busy.contains(u.id);
        return ListTile(
          leading: AppAvatar(
            name: u.username,
            radius: 22,
            imageId: fileIdFromUrl(u.profilePicUrl),
          ),
          title: Text(
            u.username,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '@${u.username}',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          trailing: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : OutlinedButton(
                  onPressed: () => _unblock(u),
                  child: const Text('Unblock'),
                ),
        );
      },
    );
  }
}
