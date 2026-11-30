import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yomi/core/profile/profile.dart';
import 'package:yomi/main.dart';

void main() {
  testWidgets('first launch asks for the user name, no names are built in', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const YomiApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Yomi'), findsOneWidget);

    // Can't finish without a name.
    await tester.ensureVisible(find.byKey(const Key('finish-setup')));
    await tester.tap(find.byKey(const Key('finish-setup')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your name'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('owner-name')), 'Sam');
    await tester.ensureVisible(find.byKey(const Key('finish-setup')));
    await tester.tap(find.byKey(const Key('finish-setup')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sam'), findsWidgets);
    expect(find.text('No people added yet'), findsOneWidget);

    final saved = await ProfileStore.load();
    expect(saved?.name, 'Sam');
    expect(saved?.people, isEmpty);
  });

  testWidgets('transfer question lists the user\'s own people', (tester) async {
    const profile = Profile(
      name: 'Sam',
      lang: 'en',
      people: [Person(name: 'Nour', relation: Relation.mother, city: 'Cairo')],
    );
    SharedPreferences.setMockInitialValues({'yomi.profile.v1': jsonEncode(profile.toJson())});
    await tester.pumpWidget(const YomiApp());
    await tester.pumpAndSettle();

    expect(find.text('Nour · Mother'), findsOneWidget);

    await tester.tap(find.text('Open SMS parser lab'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample: Purchase'));
    await tester.pumpAndSettle();

    expect(find.text('Read with rule adcb.card_used'), findsOneWidget);
    expect(find.text('Botim Money'), findsOneWidget);
    expect(find.text('Who was it sent to? Nour / someone else'), findsOneWidget);
  });

  testWidgets('Arabic setup switches to right-to-left', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const YomiApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('أهلاً بيك في يومي'), findsOneWidget);
    final dir = tester.widget<Directionality>(
      find.ancestor(of: find.text('أهلاً بيك في يومي'), matching: find.byType(Directionality)).first,
    );
    expect(dir.textDirection.name, 'rtl');
  });
}
