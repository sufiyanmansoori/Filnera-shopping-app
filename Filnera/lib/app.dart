import 'package:material_ui/material_ui.dart' as flutter;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config/index.dart';
import 'core/services/theme_service.dart';
import 'core/theme/filnera_theme.dart';
import 'features/cart/data/repositories/cart_repository_impl.dart';
import 'features/cart/presentation/providers/cart_provider.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/products/data/repositories/product_repository_impl.dart';
import 'features/products/presentation/providers/product_provider.dart';
import 'features/wishlist/data/repositories/wishlist_repository_impl.dart';
import 'features/wishlist/presentation/providers/wishlist_provider.dart';

class FilneraApp extends StatefulWidget {
  const FilneraApp({super.key});

  @override
  State<FilneraApp> createState() => _FilneraAppState();
}

class _FilneraAppState extends State<FilneraApp> {
  flutter.ThemeMode _themeMode = flutter.ThemeMode.system;
  late final AuthProvider _authProvider;
  late final CartProvider _cartProvider;
  late final WishlistProvider _wishlistProvider;

  @override
  void initState() {
    super.initState();
    _themeMode = ThemePreferenceService.initialMode;
    _authProvider = AuthProvider();
    _cartProvider = CartProvider(repository: CartRepositoryImpl());
    _wishlistProvider = WishlistProvider(repository: WishlistRepositoryImpl());
    _authProvider.loadSession().then((_) {
      final user = _authProvider.currentUser;
      if (mounted && user != null && _authProvider.isAuthenticated) {
        _cartProvider.fetchCart(user.userId);
        _wishlistProvider.fetchWishlist(user.userId);
      }
    });
    ThemePreferenceService.themeMode.addListener(_themeChanged);
  }

  @override
  void dispose() {
    ThemePreferenceService.themeMode.removeListener(_themeChanged);
    _authProvider.dispose();
    _cartProvider.dispose();
    _wishlistProvider.dispose();
    super.dispose();
  }

  void _themeChanged() {
    if (!mounted) return;
    setState(() => _themeMode = ThemePreferenceService.themeMode.value);
  }

  @override
  Widget build(BuildContext context) {
    final light = FilneraTheme.lightTheme();
    final dark = FilneraTheme.darkTheme();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authProvider),
        ChangeNotifierProvider.value(value: _cartProvider),
        ChangeNotifierProvider.value(value: _wishlistProvider),
        ChangeNotifierProvider(
          create: (_) => ProductProvider(repository: ProductRepositoryImpl()),
        ),
      ],
      child: flutter.AnimatedTheme(
        data: _themeMode == ThemeMode.dark ? dark : light,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
        child: flutter.MaterialApp.router(
          title: 'Filnera Store',
          debugShowCheckedModeBanner: false,
          theme: light,
          darkTheme: dark,
          themeMode: _themeMode,
          routerConfig: AppRouter.router,
        ),
      ),
    );
  }
}
