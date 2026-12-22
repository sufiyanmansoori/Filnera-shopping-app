import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final faqs = [
      (
        question: 'How do I update my profile?',
        answer: 'Open My Account, choose Personal information, and save your name or phone number.',
      ),
      (
        question: 'Can I save multiple delivery addresses?',
        answer: 'Yes. Use Address book to add, edit, remove, or select a default delivery address.',
      ),
      (
        question: 'Which payment method can I use?',
        answer: 'Cash on Delivery is available. Stripe Checkout appears when online payments are configured; available payment options depend on your region and Stripe account.',
      ),
      (
        question: 'How can I track an order?',
        answer: 'Open My orders to see orders placed on your account and their available status.',
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Help & support')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'Frequently asked questions',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            ...faqs.map(
              (item) => Card(
                color: Colors.white,
                child: ExpansionTile(
                  title: Text(item.question),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.answer,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: const Color(0xFFFFF4E5),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'A customer-support email or phone number has not been '
                  'configured in this app. We do not show placeholder contact '
                  'details.',
                  style: TextStyle(color: AppColors.textPrimary, height: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('View my orders'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/orders'),
            ),
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: const Text('Manage delivery addresses'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/addresses'),
            ),
          ],
        ),
      ),
    );
  }
}
