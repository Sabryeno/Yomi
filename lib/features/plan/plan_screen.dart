import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/shell.dart';
import '../../core/db/database.dart';
import '../../core/theme/yomi_theme.dart';
import 'goals_logic.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return DefaultTabController(
      length: 2,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(s.tabPlan, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            TabBar(tabs: [Tab(text: s.t('Tasks', 'المهام')), Tab(text: s.t('Goals', 'الأهداف'))]),
            const Expanded(child: TabBarView(children: [TasksView(), GoalsView()])),
          ],
        ),
      ),
    );
  }
}

// ---------------- tasks ----------------

class TasksRepo {
  TasksRepo(this.db);
  final AppDb db;

  Stream<List<Task>> watchOpen() => (db.select(db.tasks)
        ..where((t) => t.status.isNotIn(['done']))
        ..orderBy([
          (t) => OrderingTerm(expression: t.top, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.createdAt),
        ]))
      .watch();

  Stream<List<Task>> watchDoneToday() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return (db.select(db.tasks)..where((t) => t.status.equals('done') & t.doneAt.isBiggerOrEqualValue(start))).watch();
  }

  Future<int> add(String title, {String space = 'personal', DateTime? due, int? personId, String source = 'manual'}) =>
      db.into(db.tasks).insert(TasksCompanion.insert(
            title: title,
            space: Value(space),
            due: Value(due),
            personId: Value(personId),
            source: Value(source),
          ));

  Future<void> toggleDone(Task t) => (db.update(db.tasks)..where((x) => x.id.equals(t.id))).write(TasksCompanion(
        status: Value(t.status == 'done' ? 'todo' : 'done'),
        doneAt: Value(t.status == 'done' ? null : DateTime.now()),
      ));

  /// At most three "top" priorities at a time.
  Future<bool> toggleTop(Task t) async {
    if (!t.top) {
      final count = await (db.select(db.tasks)..where((x) => x.top.equals(true) & x.status.isNotIn(['done']))).get();
      if (count.length >= 3) return false;
    }
    await (db.update(db.tasks)..where((x) => x.id.equals(t.id))).write(TasksCompanion(top: Value(!t.top)));
    return true;
  }

  Future<void> remove(Task t) => (db.delete(db.tasks)..where((x) => x.id.equals(t.id))).go();
}

class TasksView extends StatelessWidget {
  const TasksView({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final repo = TasksRepo(scope.db);
    return StreamBuilder(
      stream: repo.watchOpen(),
      builder: (context, snap) {
        final tasks = snap.data ?? const <Task>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            _QuickAdd(onAdd: (title, work) => repo.add(title, space: work ? 'work' : 'personal')),
            const SizedBox(height: 8),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(s.t('No open tasks. Add one above or use the mic.', 'مفيش مهام. ضيف واحدة فوق أو استخدم المايك.'), textAlign: TextAlign.center),
              ),
            for (final t in tasks) TaskTile(task: t, repo: repo),
          ],
        );
      },
    );
  }
}

class _QuickAdd extends StatefulWidget {
  const _QuickAdd({required this.onAdd});
  final void Function(String title, bool work) onAdd;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  final _ctl = TextEditingController();
  bool _work = false;

  void _submit() {
    final t = _ctl.text.trim();
    if (t.isEmpty) return;
    widget.onAdd(t, _work);
    _ctl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('task-input'),
            controller: _ctl,
            decoration: InputDecoration(hintText: s.t('Add a task', 'ضيف مهمة')),
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(width: 6),
        FilterChip(label: Text(s.t('Work', 'شغل')), selected: _work, onSelected: (v) => setState(() => _work = v)),
        IconButton(key: const Key('task-add'), icon: const Icon(Icons.add), onPressed: _submit),
      ],
    );
  }
}

class TaskTile extends StatelessWidget {
  const TaskTile({super.key, required this.task, required this.repo});
  final Task task;
  final TasksRepo repo;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final scheme = Theme.of(context).colorScheme;
    final done = task.status == 'done';
    return Dismissible(
      key: ValueKey('task-${task.id}'),
      direction: DismissDirection.endToStart,
      background: Container(alignment: AlignmentDirectional.centerEnd, padding: const EdgeInsets.all(16), child: const Icon(Icons.delete_outline)),
      onDismissed: (_) => repo.remove(task),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Checkbox(value: done, onChanged: (_) => repo.toggleDone(task)),
        title: Text(task.title, style: TextStyle(decoration: done ? TextDecoration.lineThrough : null)),
        subtitle: task.space == 'work' ? Text(s.t('Work', 'شغل'), style: const TextStyle(color: YomiColors.plan)) : null,
        trailing: IconButton(
          tooltip: s.t('Top 3', 'أهم 3'),
          icon: Icon(task.top ? Icons.star : Icons.star_border, color: task.top ? scheme.secondary : null),
          onPressed: () async {
            final ok = await repo.toggleTop(task);
            if (!ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(s.t('You already have 3 top priorities.', 'عندك 3 أولويات بالفعل.'))),
              );
            }
          },
        ),
      ),
    );
  }
}

// ---------------- goals ----------------

class GoalsView extends StatelessWidget {
  const GoalsView({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final s = scope.s;
    final db = scope.db;
    return StreamBuilder(
      stream: db.select(db.goals).watch(),
      builder: (context, snap) {
        final goals = snap.data ?? const <Goal>[];
        final progress = rollUpProgress([
          for (final g in goals) GoalNode(id: g.id, parentId: g.parentId, targetValue: g.targetValue, current: g.current),
        ]);
        final roots = goals.where((g) => g.parentId == null).toList()
          ..sort((a, b) => goalLevels.indexOf(a.level).compareTo(goalLevels.indexOf(b.level)));
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: () => editGoal(context),
                icon: const Icon(Icons.flag_outlined),
                label: Text(s.t('New goal', 'هدف جديد')),
              ),
            ),
            const SizedBox(height: 12),
            if (goals.isEmpty)
              Text(s.t(
                'Start with a long-term goal (for example 5 years), then break it into yearly, monthly and weekly goals.',
                'ابدأ بهدف طويل المدى (مثلاً 5 سنين)، وبعدين قسّمه لأهداف سنوية وشهرية وأسبوعية.',
              )),
            for (final g in roots) _GoalTree(goal: g, all: goals, progress: progress, depth: 0),
          ],
        );
      },
    );
  }
}

class _GoalTree extends StatelessWidget {
  const _GoalTree({required this.goal, required this.all, required this.progress, required this.depth});
  final Goal goal;
  final List<Goal> all;
  final Map<int, double> progress;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final lang = scope.lang;
    final kids = all.where((g) => g.parentId == goal.id).toList();
    final p = progress[goal.id] ?? 0;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: depth * 16.0, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            color: YomiColors.goals,
            onTap: () => editGoal(context, existing: goal),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(goal.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text('${(p * 100).round()}%'),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${levelLabel(goal.level, lang)} · ${categoryLabel(goal.category, lang)}'
                    '${goal.targetValue != null && kids.isEmpty ? ' · ${goal.current} / ${goal.targetValue} ${goal.unit ?? ''}' : ''}',
                    style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: p, minHeight: 7, borderRadius: BorderRadius.circular(9), color: YomiColors.goals),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () => editGoal(context, parent: goal),
                    icon: const Icon(Icons.subdirectory_arrow_right, size: 18),
                    label: Text(scope.s.t('Break down', 'قسّم')),
                  ),
                ),
              ],
            ),
          ),
          for (final k in kids) _GoalTree(goal: k, all: all, progress: progress, depth: depth + 1),
        ],
      ),
    );
  }
}

Future<void> editGoal(BuildContext context, {Goal? existing, Goal? parent}) async {
  final scope = AppScope.of(context);
  final s = scope.s;
  final lang = scope.lang;
  final db = scope.db;
  final title = TextEditingController(text: existing?.title ?? '');
  final target = TextEditingController(text: existing?.targetValue?.toString() ?? '');
  final unit = TextEditingController(text: existing?.unit ?? '');
  final current = TextEditingController(text: existing?.current.toString() ?? '0');
  var level = existing?.level ??
      (parent == null ? 'yearly' : goalLevels[(goalLevels.indexOf(parent.level) + 1).clamp(0, goalLevels.length - 1)]);
  var category = existing?.category ?? parent?.category ?? 'personal';
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (parent != null) Text('${s.t('Part of', 'جزء من')}: ${parent.title}', style: const TextStyle(fontSize: 13)),
              TextField(controller: title, autofocus: existing == null, decoration: InputDecoration(labelText: s.t('Goal', 'الهدف'))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: level,
                decoration: InputDecoration(labelText: s.t('Level', 'المدى')),
                items: [for (final l in goalLevels) DropdownMenuItem(value: l, child: Text(levelLabel(l, lang)))],
                onChanged: (v) => setSheet(() => level = v ?? level),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: [
                  for (final c in goalCategories)
                    ChoiceChip(label: Text(categoryLabel(c, lang)), selected: category == c, onSelected: (_) => setSheet(() => category = c)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: current,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: s.t('Progress now', 'التقدم الحالي')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: target,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: s.t('Target (blank = %)', 'الهدف (فاضي = %)')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 70, child: TextField(controller: unit, decoration: InputDecoration(labelText: s.t('Unit', 'الوحدة')))),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (existing != null)
                    TextButton(
                      onPressed: () async {
                        await (db.update(db.goals)..where((g) => g.parentId.equals(existing.id)))
                            .write(GoalsCompanion(parentId: Value(existing.parentId)));
                        await (db.delete(db.goals)..where((g) => g.id.equals(existing.id))).go();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(s.t('Delete', 'حذف')),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () async {
                      if (title.text.trim().isEmpty) return;
                      final row = GoalsCompanion(
                        title: Value(title.text.trim()),
                        level: Value(level),
                        category: Value(category),
                        targetValue: Value(int.tryParse(target.text.trim())),
                        unit: Value(unit.text.trim().isEmpty ? null : unit.text.trim()),
                        current: Value(int.tryParse(current.text.trim()) ?? 0),
                      );
                      if (existing == null) {
                        await db.into(db.goals).insert(row.copyWith(parentId: Value(parent?.id)));
                      } else {
                        await (db.update(db.goals)..where((g) => g.id.equals(existing.id))).write(row);
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(s.t('Save', 'حفظ')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
