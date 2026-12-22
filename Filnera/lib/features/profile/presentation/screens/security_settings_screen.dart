import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';

class SecuritySettingsScreen extends StatelessWidget {
  const SecuritySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Security & privacy')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Card(
          color: Colors.white,
          child: ListTile(
            leading: Icon(
              Icons.verified_user_outlined,
              color: AppColors.secondary,
              size: 30,
            ),
            title: Text(
              'Sign-in protection',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'Sign-in is handled by your Filnera authentication provider. '
              'Do not share your one-time verification code.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.devices_other_outlined),
          title: const Text('Device sessions'),
          subtitle: const Text('Review what this app can manage'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/manage-devices'),
        ),
        const Divider(),
        const Text(
          'Password management and biometric sign-in are not available in '
          'this app yet. No security setting is enabled unless the app can '
          'actually apply it.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      ],
    ),
  );
}
