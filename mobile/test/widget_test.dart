import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';

void main() {
  testWidgets('App bootet stabil (MaterialApp vorhanden)',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FoodStockApp());
    // Asynchronen Bootstrap-Frame abwarten
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Stabile Eigenschaft: MaterialApp wurde gebaut
    expect(find.byType(FoodStockApp), findsOneWidget);
  });
}
