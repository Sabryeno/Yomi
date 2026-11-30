import 'package:material_ui/material_ui.dart';

import '../core/db/database.dart';
import '../core/i18n/strings.dart';
import '../core/profile/profile.dart';

/// Shared services for the whole app.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.db,
    required this.profile,
    required this.saveProfile,
    required super.child,
  });

  final AppDb db;
  final Profile profile;
  final Future<void> Function(Profile) saveProfile;

  S get s => S(profile.lang);
  String get lang => profile.lang;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) => old.profile != profile || old.db != db;
}
