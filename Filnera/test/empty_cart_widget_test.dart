import 'package:filnera/features/cart/presentation/widgets/empty_cart_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Start shopping opens the store home page', (tester) async {
    final router = GoRouter(
      initialLocation: '/cart',
      routes: [
        GoRoute(
          path: '/cart',
          builder: (context, state) => const Scaffold(body: EmptyCartWidget()),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Store home')),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Start shopping'));
    await tester.pumpAndSettle();

    expect(find.text('Store home'), findsOneWidget);
    router.dispose();
  });
}
