import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/profile_store.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../providers/address_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/index.dart';
import 'edit_profile_screen.dart';
import 'help_support_screen.dart';
import 'notification_preferences_screen.dart';
import 'payment_methods_screen.dart';
import 'saved_cards_screen.dart';
import 'security_settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ProfileProvider()..loadProfile()),
      ChangeNotifierProvider(create: (_) => AddressProvider()..loadAddresses()),
    ],
    child: const _ProfileScreenContent(),
  );
}

class _ProfileScreenContent extends StatelessWidget {
  const _ProfileScreenContent();

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<ProfileProvider>();
    final addressProvider = context.watch<AddressProvider>();
    final profile = profileProvider.profile;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Account'),
        actions: [
          IconButton(
            tooltip: 'Edit personal information',
            onPressed: profile == null ? null : () => _editProfile(context),
            icon: const Icon(Icons.edit_note_rounded),
          ),
        ],
      ),
      body: profileProvider.isLoading && profile == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  profileProvider.loadProfile(),
                  addressProvider.loadAddresses(),
                ]);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (profile != null)
                    ProfileHeader(
                      profile: profile,
                      onEditTap: () => _editProfile(context),
                    )
                  else
                    _profileError(context, profileProvider.errorMessage),
                  const SizedBox(height: 22),
                  _sectionTitle('Orders & shopping'),
                  const SizedBox(height: 10),
                  _quickActions(context, addressProvider),
                  const SizedBox(height: 24),
                  _sectionTitle('Your account'),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.person_outline_rounded,
                    title: 'Personal information',
                    subtitle: profile == null
                        ? 'View and update your details'
                        : '${profile.fullName} • ${profile.phone.isEmpty ? 'Add contact number' : profile.phone}',
                    onTap: profile == null ? null : () => _editProfile(context),
                  ),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.location_on_outlined,
                    title: 'Address book',
                    subtitle: addressProvider.isLoading
                        ? 'Loading saved addresses...'
                        : addressProvider.errorMessage != null
                        ? 'Could not load addresses • Tap to retry'
                        : addressProvider.addresses.isEmpty
                        ? 'Add a delivery address'
                        : '${addressProvider.addresses.length} saved address${addressProvider.addresses.length == 1 ? '' : 'es'}',
                    onTap: () => context.push('/addresses'),
                  ),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.storefront_outlined,
                    title: 'Seller Center',
                    subtitle: 'Manage your shop, products and orders',
                    onTap: () => context.push('/seller'),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle('Payments'),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.payments_outlined,
                    title: 'Payment methods',
                    subtitle: 'See payment options currently available',
                    onTap: () => _open(context, const PaymentMethodsScreen()),
                  ),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.credit_card_outlined,
                    title: 'Saved cards',
                    subtitle: 'View card-saving availability',
                    onTap: () => _open(context, const SavedCardsScreen()),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle('Settings & support'),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.notifications_none_rounded,
                    title: 'Notification preferences',
                    subtitle: 'Choose whether to receive order SMS updates',
                    onTap: () =>
                        _open(context, const NotificationPreferencesScreen()),
                  ),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.security_outlined,
                    title: 'Security & privacy',
                    subtitle: 'Manage your sign-in security',
                    onTap: () => _open(context, const SecuritySettingsScreen()),
                  ),
                  const SizedBox(height: 10),
                  MenuItem(
                    icon: Icons.help_center_outlined,
                    title: 'Help & support',
                    subtitle: 'FAQs and contact support',
                    onTap: () => _open(context, const HelpSupportScreen()),
                  ),
                  const SizedBox(height: 18),
                  MenuItem(
                    icon: Icons.logout_rounded,
                    title: 'Log out',
                    subtitle: 'Sign out from this device',
                    isDanger: true,
                    onTap: () => _showLogoutDialog(context),
                  ),
                  const SizedBox(height: 18),
                  const Center(
                    child: Text(
                      'Filnera • Shop with confidence',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _profileError(BuildContext context, String? message) => Card(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: AppColors.error),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message ?? 'Your account details could not be loaded.',
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
          TextButton(
            onPressed: () => context.read<ProfileProvider>().loadProfile(),
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(
      color: AppColors.textPrimary,
      fontSize: 18,
      fontWeight: FontWeight.w800,
    ),
  );

  Widget _quickActions(BuildContext context, AddressProvider addressProvider) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 640 ? 4 : 2;
          final items = [
            _QuickAction(
              icon: Icons.receipt_long_outlined,
              title: 'My orders',
              subtitle: 'Track purchases',
              onTap: () => context.push('/orders'),
            ),
            _QuickAction(
              icon: Icons.favorite_border_rounded,
              title: 'Wishlist',
              subtitle: 'Saved products',
              onTap: () => context.push('/wishlist'),
            ),
            _QuickAction(
              icon: Icons.location_on_outlined,
              title: 'Addresses',
              subtitle: '${addressProvider.addresses.length} saved',
              onTap: () => context.push('/addresses'),
            ),
            _QuickAction(
              icon: Icons.storefront_outlined,
              title: 'Sell on Filnera',
              subtitle: 'Seller Center',
              onTap: () => context.push('/seller'),
            ),
          ];
          return GridView.count(
            crossAxisCount: columns,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: columns == 2 ? 2.15 : 1.65,
            children: items,
          );
        },
      );

  void _editProfile(BuildContext context) {
    final provider = context.read<ProfileProvider>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<ProfileProvider>.value(
          value: provider,
          child: const EditProfileScreen(),
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _showLogoutDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to shop.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    await auth.logout();
    await ProfileStore.logout();
    cart.resetLocal();
    if (!context.mounted) return;

    final error = auth.errorMessage;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error == null ? 'You are signed out.' : 'Signed out locally. $error',
        ),
      ),
    );
    context.go('/login');
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: AppColors.secondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
