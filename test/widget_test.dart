import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yomi/core/db/database.dart';
import 'package:yomi/core/profile/profile.dart';
import 'package:yomi/features/money/sms/parser_lab_screen.dart';
import 'package:yomi/main.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('transfer question lists the user\'s own people', (tester) async {
    const profile = Profile(
      name: 'Sam',
      lang: 'en',
      people: [Person(name: 'Nour', relation: Relation.mother, city: 'Cairo')],
    );
    await tester.pumpWidget(const MaterialApp(home: ParserLabScreen(profile: profile)));
    await tester.tap(find.text('Sample: Purchase'));
    await tester.pumpAndSettle();

    expect(find.text('Read with rule adcb.card_used'), findsOneWidget);
    expect(find.text('Botim Money'), findsOneWidget);
    expect(find.text('Who was it sent to? Nour / someone else'), findsOneWidget);
  });

  testWidgets('Arabic setup switches to right-to-left', (tester) async {
    final db = AppDb.memory();
    addTearDown(db.close);
    await tester.pumpWidget(YomiApp(db: db));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('أهلاً بيك في يومي'), findsOneWidget);
    final dir = tester.widget<Directionality>(
      find.ancestor(of: find.text('أهلاً بيك في يومي'), matching: find.byType(Directionality)).first,
    );
    expect(dir.textDirection.name, 'rtl');
    await tester.pumpWidget(const SizedBox());
  });
}
