import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:filnera/features/orders/presentation/pages/orders_page.dart';

void main() {
  testWidgets('orders page lays out without a sliver geometry error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 375);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: OrdersPage()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
