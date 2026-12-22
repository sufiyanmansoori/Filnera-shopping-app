import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';

class NotificationPreferencesScreen extends StatelessWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notification preferences')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: const [
        Card(
          color: Colors.white,
          child: ListTile(
            leading: Icon(
              Icons.sms_outlined,
              color: AppColors.secondary,
              size: 30,
            ),
            title: Text(
              'Order updates by SMS',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'SMS updates are optional and can be enabled separately when '
              'placing each order. They are off by default.',
            ),
          ),
        ),
        SizedBox(height: 16),
        Text(
          'Push notifications and promotional messages are not configured in '
          'this app yet. No notification preference is being changed here.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      ],
    ),
  );
}
