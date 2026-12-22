import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/wishlist_provider.dart';
import '../widgets/empty_wishlist_widget.dart';
import '../widgets/wishlist_item_card_widget.dart';

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadWishlist());
  }

  void _loadWishlist() {
    if (!mounted) return;
    final userId = context.read<AuthProvider>().currentUser?.userId;
    final wishlist = context.read<WishlistProvider>();
    if (userId == null || userId.isEmpty) {
      wishlist.reset();
      return;
    }
    wishlist.fetchWishlist(userId, force: true);
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().currentUser?.userId;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wishlist'),
        actions: [
          IconButton(
            tooltip: 'Refresh wishlist',
            onPressed: userId == null
                ? null
                : () => context.read<WishlistProvider>().refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: userId == null
          ? _signInPrompt(context)
          : Consumer<WishlistProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading && provider.wishlist.items.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (provider.error != null && provider.wishlist.items.isEmpty) {
                  return _errorPrompt(context, provider.error!);
                }
                final items = provider.wishlist.items;
                if (items.isEmpty) return const EmptyWishlistWidget();
                return RefreshIndicator(
                  onRefresh: provider.refresh,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return WishlistItemCardWidget(
                        item: item,
                        isRemoving: provider.isRemoving(item.productId),
                        onRemove: () async {
                          final removed = await provider.removeFromWishlist(
                            userId,
                            item.productId,
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                removed
                                    ? 'Removed from wishlist.'
                                    : provider.error ??
                                          'Could not update wishlist.',
                              ),
                            ),
                          );
                        },
                        onTap: () => context.push('/product/${item.productId}'),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }

  Widget _signInPrompt(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.favorite_border, size: 56),
          const SizedBox(height: 12),
          const Text('Sign in to see your wishlist'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => context.push(
              '/login?returnTo=${Uri.encodeComponent('/wishlist')}',
            ),
            child: const Text('Sign in'),
          ),
        ],
      ),
    ),
  );

  Widget _errorPrompt(BuildContext context, String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loadWishlist,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
