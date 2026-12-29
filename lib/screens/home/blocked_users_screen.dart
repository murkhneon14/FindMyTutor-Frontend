import 'package:flutter/material.dart';

import '../../services/moderation_service.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<Map<String, String>>? _blocked;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final blocked = await ModerationService.instance.loadBlocked();
    if (!mounted) return;
    setState(() {
      _blocked = blocked;
      _loading = false;
    });
  }

  Future<void> _unblock(Map<String, String> user) async {
    final ok = await ModerationService.instance.unblock(user['id']!);
    if (!mounted) return;
    if (ok) setState(() => _blocked!.remove(user));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${user['name']} is unblocked.'
              : '${user['name']} couldn\'t be unblocked. Please try again.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blocked;
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : blocked == null
          ? Center(
              child: TextButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: const Text('Couldn\'t load the list. Tap to try again.'),
              ),
            )
          : blocked.isEmpty
          ? const Center(child: Text('You haven\'t blocked anyone.'))
          : ListView(
              children: [
                for (final user in blocked)
                  ListTile(
                    title: Text(user['name']!),
                    trailing: TextButton(
                      onPressed: () => _unblock(user),
                      child: const Text('Unblock'),
                    ),
                  ),
              ],
            ),
    );
  }
}
