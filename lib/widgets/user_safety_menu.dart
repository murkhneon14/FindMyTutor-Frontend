import 'package:flutter/material.dart';

import '../services/moderation_service.dart';

const _reportReasons = [
  'Spam or scam',
  'Harassment or bullying',
  'Sexual or inappropriate content',
  'Fake profile',
  'Safety concern involving a child',
  'Something else',
];

/// "Report" and "Block" menu for another user.
class UserSafetyMenu extends StatelessWidget {
  const UserSafetyMenu({
    super.key,
    required this.userId,
    required this.userName,
    required this.contextType,
    this.contextId,
    this.iconColor,
    this.onBlocked,
  });

  final String userId;
  final String userName;

  /// 'chat', 'space' or 'profile'.
  final String contextType;
  final String? contextId;
  final Color? iconColor;
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    icon: Icon(Icons.more_vert, color: iconColor),
    tooltip: 'Report or block',
    onSelected: (value) => value == 'report' ? _report(context) : _block(context),
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'report', child: Text('Report')),
      PopupMenuItem(value: 'block', child: Text('Block')),
    ],
  );

  Future<void> _report(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Report $userName'),
        children: [
          for (final reason in _reportReasons)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, reason),
              child: Text(reason),
            ),
        ],
      ),
    );
    if (reason == null) return;
    final sent = await ModerationService.instance.report(
      userId: userId,
      reason: reason,
      context: contextType,
      contextId: contextId,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Thanks. We\'ll review your report within 24 hours.'
              : 'Your report couldn\'t be sent. Please try again.',
        ),
      ),
    );
  }

  Future<void> _block(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Block $userName?'),
        content: const Text(
          'You won\'t see each other or be able to message. You can unblock them from your account page.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Block', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final blocked = await ModerationService.instance.block(userId);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          blocked
              ? '$userName is blocked.'
              : '$userName couldn\'t be blocked. Please try again.',
        ),
      ),
    );
    if (blocked) onBlocked?.call();
  }
}
