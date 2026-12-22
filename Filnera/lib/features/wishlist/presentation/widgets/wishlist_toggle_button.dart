import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../products/data/models/product_model.dart';
import '../providers/wishlist_provider.dart';

class WishlistToggleButton extends StatelessWidget {
  const WishlistToggleButton({
    super.key,
    required this.productId,
    this.iconOnly = false,
    this.label = 'Add to wishlist',
    this.product,
    this.onAdded,
    this.onRemoved,
  });

  final String productId;
  final bool iconOnly;
  final String label;
  final ProductModel? product;
  final VoidCallback? onAdded;
  final VoidCallback? onRemoved;

  Future<void> _toggle(
    BuildContext context,
    String? userId,
    WishlistProvider provider,
  ) async {
    if (userId == null || userId.isEmpty) {
      context.push(
        '/login?returnTo=${Uri.encodeComponent('/product/$productId')}',
      );
      return;
    }

    if (provider.activeUserId != userId ||
        provider.lastSuccessfulFetch == null) {
      await provider.fetchWishlist(userId);
      if (!context.mounted) return;
      if (provider.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.error!)),
        );
        return;
      }
    }

    final wasSaved = provider.isInWishlist(productId);
    final changed = await provider.toggleWishlist(
      userId: userId,
      productId: productId,
      product: product,
    );
    if (!context.mounted) return;
    if (changed) {
      (wasSaved ? onRemoved : onAdded)?.call();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed
              ? wasSaved
                    ? _successMessage('Removed from wishlist.', provider.error)
                    : _successMessage('Added to wishlist.', provider.error)
              : provider.error ?? 'Could not update wishlist.',
        ),
      ),
    );
  }

  String _successMessage(String message, String? refreshError) =>
      refreshError == null ? message : '$message Refresh failed: $refreshError';

  @override
  Widget build(BuildContext context) => Consumer2<AuthProvider, WishlistProvider>(
    builder: (context, auth, wishlist, _) {
      final isSaved =
          wishlist.activeUserId == auth.currentUser?.userId &&
          wishlist.isInWishlist(productId);
      final busy = wishlist.isMutating(productId);
      final onPressed = busy
          ? null
          : () => _toggle(
              context,
              auth.currentUser?.userId,
              wishlist,
            );
      final icon = busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isSaved ? Colors.red : null,
            );

      if (iconOnly) {
        return IconButton(
          tooltip: isSaved ? 'Remove from wishlist' : label,
          onPressed: onPressed,
          icon: icon,
        );
      }
      return TextButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(isSaved ? 'Saved' : label),
      );
    },
  );
}
