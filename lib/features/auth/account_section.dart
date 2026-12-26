import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/focusflow_widgets.dart';
import 'auth_controller.dart';

/// Settings card for the optional FocusFlow account: sign in, cloud sync,
/// sign out and account deletion. Everything works without an account.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final ctrl = ref.read(authProvider.notifier);
    final user = auth.user;

    if (user == null) {
      return GlassCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: const Text('Sign in (optional)'),
          subtitle: const Text(
            'Needed for the AI coach and to back up session totals. '
            'Timers and live signals work without it.',
            style: TextStyle(fontSize: 12),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/sign-in'),
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person, color: AppColors.success),
            title: Text(user.displayName),
            subtitle: Text(user.email, style: const TextStyle(fontSize: 12)),
          ),
          const Divider(height: 1, color: AppColors.borderSubtle),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.cloud_upload_outlined),
            title: const Text('Back up session totals'),
            subtitle: const Text(
              'Sends duration, breaks and averages after each session. '
              'Never video or single readings.',
              style: TextStyle(fontSize: 12),
            ),
            value: user.cloudSyncEnabled,
            onChanged: ctrl.setCloudSync,
          ),
          if (auth.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(auth.error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12)),
            ),
          const Divider(height: 1, color: AppColors.borderSubtle),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: ctrl.signOut,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_forever_outlined,
                color: AppColors.danger),
            title: const Text('Delete my account'),
            subtitle: const Text(
              'Removes your account and its server data within 7 days.',
              style: TextStyle(fontSize: 12),
            ),
            onTap: () => _confirmDelete(context, ctrl),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AuthController ctrl) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete your FocusFlow account?'),
        content: const Text(
            'Your account, backed-up sessions and AI answers are deleted from '
            'the server. Sessions on this phone stay until you clear them.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (yes == true) await ctrl.deleteAccount();
  }
}
