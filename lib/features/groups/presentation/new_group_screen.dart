import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../conversations/data/conversation_repository.dart';
import '../../conversations/state/conversations_provider.dart';
import '../../people/data/user_repository.dart';

class NewGroupScreen extends StatefulWidget {
  const NewGroupScreen({super.key});

  @override
  State<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends State<NewGroupScreen> {
  final _name = TextEditingController();
  final _search = TextEditingController();
  final List<User> _selected = [];
  bool _searching = false;
  bool _creating = false;
  String? _searchError;

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final q = _search.text.trim();
    if (q.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final results = await context.read<UserRepository>().search(q);
      if (!mounted) return;
      if (results.isEmpty) {
        setState(() => _searchError = 'No user found for "$q".');
      } else {
        final user = results.first;
        if (_selected.any((u) => u.id == user.id)) {
          setState(() => _searchError = '${user.username} is already added.');
        } else {
          setState(() {
            _selected.add(user);
            _search.clear();
          });
        }
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _searchError = e.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _create() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final conv = await context.read<ConversationRepository>().createGroup(
        name: _name.text.trim(),
        participantIds: _selected.map((u) => u.id).toList(),
      );
      if (!mounted) return;
      context.read<ConversationsProvider>().load();
      context.pushReplacement('/chat/${conv.id}', extra: conv);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate =
        _name.text.trim().isNotEmpty && _selected.isNotEmpty && !_creating;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'New Group',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Group name',
              hintText: 'e.g. Project Apollo',
              prefixIcon: Icon(Icons.groups_outlined),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Add members',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _find(),
            decoration: InputDecoration(
              hintText: 'Exact username or email',
              prefixIcon: const Icon(Icons.person_add_alt),
              suffixIcon: _searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _find,
                    ),
            ),
          ),
          if (_searchError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _searchError!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in _selected)
                  Chip(
                    avatar: AppAvatar(name: u.username, radius: 12),
                    label: Text(u.username),
                    onDeleted: () => setState(() => _selected.remove(u)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 28),
          FilledButton(
            onPressed: canCreate ? _create : null,
            child: _creating
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text('Create group (${_selected.length})'),
          ),
        ],
      ),
    );
  }
}
