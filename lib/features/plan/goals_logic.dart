/// Goal levels from long-term down to daily.
const goalLevels = ['y5', 'y4', 'y3', 'y2', 'y1', 'yearly', 'monthly', 'weekly', 'daily'];

const goalCategories = ['faith', 'family', 'health', 'career', 'finance', 'learning', 'personal'];

String levelLabel(String level, String lang) {
  const en = {
    'y5': '5 years', 'y4': '4 years', 'y3': '3 years', 'y2': '2 years', 'y1': '1 year',
    'yearly': 'This year', 'monthly': 'This month', 'weekly': 'This week', 'daily': 'Today',
  };
  const ar = {
    'y5': '5 سنين', 'y4': '4 سنين', 'y3': '3 سنين', 'y2': 'سنتين', 'y1': 'سنة',
    'yearly': 'السنة دي', 'monthly': 'الشهر ده', 'weekly': 'الأسبوع ده', 'daily': 'النهارده',
  };
  return (lang == 'ar' ? ar : en)[level] ?? level;
}

String categoryLabel(String c, String lang) {
  const en = {
    'faith': 'Faith', 'family': 'Family', 'health': 'Health', 'career': 'Career',
    'finance': 'Finance', 'learning': 'Learning', 'personal': 'Personal',
  };
  const ar = {
    'faith': 'إيمان', 'family': 'عائلة', 'health': 'صحة', 'career': 'شغل',
    'finance': 'مال', 'learning': 'تعلّم', 'personal': 'شخصي',
  };
  return (lang == 'ar' ? ar : en)[c] ?? c;
}

/// Minimal view of a goal for progress maths.
class GoalNode {
  const GoalNode({required this.id, this.parentId, this.targetValue, required this.current});
  final int id;
  final int? parentId;
  final int? targetValue;
  final int current;
}

/// Progress 0..1. A goal with children takes the average of its children
/// (recursively); a leaf uses current / target, or current as a percentage.
Map<int, double> rollUpProgress(List<GoalNode> goals) {
  final children = <int, List<GoalNode>>{};
  for (final g in goals) {
    if (g.parentId != null) (children[g.parentId!] ??= []).add(g);
  }
  final memo = <int, double>{};
  double calc(GoalNode g, Set<int> seen) {
    if (memo.containsKey(g.id)) return memo[g.id]!;
    if (!seen.add(g.id)) return 0; // guard against cycles
    final kids = children[g.id] ?? const [];
    double value;
    if (kids.isNotEmpty) {
      value = kids.map((k) => calc(k, seen)).reduce((a, b) => a + b) / kids.length;
    } else if (g.targetValue != null && g.targetValue! > 0) {
      value = g.current / g.targetValue!;
    } else {
      value = g.current / 100;
    }
    return memo[g.id] = value.clamp(0.0, 1.0);
  }

  for (final g in goals) {
    calc(g, <int>{});
  }
  return memo;
}
