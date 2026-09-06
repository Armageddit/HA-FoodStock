import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';

void main() {
  testWidgets('App startet mit FoodStock Mobile Titel',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FoodStockApp());
    expect(find.text('FoodStock Mobile'), findsOneWidget);
  });
}
