import 'package:material_ui/material_ui.dart';

class SavedPaymentsPage extends StatelessWidget {
  const SavedPaymentsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved payment methods')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Card(
          child: ListTile(
            leading: Icon(Icons.payments_outlined, color: Colors.blue),
            title: Text('Cash on Delivery'),
            subtitle: Text('Currently available at checkout'),
          ),
        ),
        SizedBox(height: 12),
        Text(
          'No cards, UPI IDs or bank accounts are saved. Stripe Checkout is '
          'available when configured; it does not store payment details in Filnera.',
        ),
      ],
    ),
  );
}

class PrivacyCenterPage extends StatelessWidget {
  const PrivacyCenterPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy center')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Icon(Icons.shield_outlined, size: 56, color: Colors.blue),
        const SizedBox(height: 12),
        const Text(
          'Your privacy choices',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Privacy preferences are not configurable in this app yet. We do '
          'not show switches that cannot be saved or applied.',
        ),
      ],
    ),
  );
}

class ManageDevicesPage extends StatelessWidget {
  const ManageDevicesPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage devices')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          child: ListTile(
            leading: Icon(Icons.devices_other_outlined, color: Colors.blue),
            title: Text('Device session management unavailable'),
            subtitle: Text(
              'This app cannot retrieve or remotely sign out other devices. '
              'Use Log out in My Account to sign out from this device.',
            ),
          ),
        ),
      ],
    ),
  );
}
