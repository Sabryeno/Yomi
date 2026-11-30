// Full-app tests use the real-time binding: database streams don't run
// under the fake test clock.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yomi/app/app_scope.dart';
import 'package:yomi/core/db/database.dart';
import 'package:yomi/core/profile/profile.dart';
import 'package:yomi/features/deen/deen_screen.dart';
import 'package:yomi/features/family/family_screen.dart';
import 'package:yomi/features/money/money_screen.dart';
import 'package:yomi/features/plan/plan_screen.dart';
import 'package:yomi/features/today/today_screen.dart';
import 'package:yomi/main.dart';

Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
  await Future<void>.delayed(Duration(milliseconds: ms));
  await tester.pump();
}

void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  setUpAll(() => initializeDateFormatting());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('first launch: setup, then the five tabs and the mic', (tester) async {
    final db = AppDb.memory();
    await tester.pumpWidget(YomiApp(db: db));
    await settle(tester);
    expect(find.text('Welcome to Yomi'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('owner-name')), 'Sam');
    await tester.ensureVisible(find.byKey(const Key('finish-setup')));
    await tester.tap(find.byKey(const Key('finish-setup')));
    await settle(tester);

    expect(find.textContaining('Sam'), findsWidgets);
    for (final tab in ['Today', 'Plan', 'Deen', 'Family', 'Money']) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.byKey(const Key('mic')), findsOneWidget);
    expect((await ProfileRepo(db).load())?.name, 'Sam');
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  final pages = <String, Widget Function()>{
    'Today': () => TodayScreen(onOpenTab: (_) {}),
    'Plan': () => const PlanScreen(),
    'Deen': () => const DeenScreen(),
    'Family': () => const FamilyScreen(),
    'Money': () => const MoneyScreen(),
  };
  for (final lang in ['en', 'ar']) {
    for (final e in pages.entries) {
      testWidgets('${e.key} renders without errors ($lang)', (tester) async {
        final db = AppDb.memory();
        await tester.pumpWidget(MaterialApp(
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: AppScope(
            db: db,
            profile: Profile(name: 'Sam', lang: lang, people: const [Person(id: 1, name: 'Nour', relation: Relation.mother)]),
            saveProfile: (_) async {},
            child: Scaffold(body: e.value()),
          ),
        ));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await db.close();
      });
    }
  }

  testWidgets('add a task in Plan and star it as a top priority', (tester) async {
    final db = AppDb.memory();
    await tester.pumpWidget(MaterialApp(
      home: AppScope(
        db: db,
        profile: const Profile(name: 'Sam', lang: 'en'),
        saveProfile: (_) async {},
        child: const Scaffold(body: PlanScreen()),
      ),
    ));
    await settle(tester, 500);
    await tester.enterText(find.byKey(const Key('task-input')), 'Call the dentist');
    await tester.tap(find.byKey(const Key('task-add')));
    await settle(tester, 800);
    expect(find.text('Call the dentist'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.star_border));
    await settle(tester, 800);
    expect(find.byIcon(Icons.star), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
