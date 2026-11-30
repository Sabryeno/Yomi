import 'package:flutter_test/flutter_test.dart';

import 'package:yomi/main.dart';

void main() {
  testWidgets('parser lab reads a sample purchase', (tester) async {
    await tester.pumpWidget(const YomiApp());
    expect(find.text('Yomi'), findsOneWidget);

    await tester.tap(find.text('Open SMS parser lab'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sample: Purchase'));
    await tester.pumpAndSettle();

    expect(find.text('Read with rule adcb.card_used'), findsOneWidget);
    expect(find.text('Botim Money'), findsOneWidget);
  });
}
