import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/profile/profile.dart';

/// First launch (and "Edit setup"): the user enters their own name and
/// their own people. Nothing personal is built into the app.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.initial, required this.onDone, required this.onLangChanged});

  final Profile? initial;
  final ValueChanged<Profile> onDone;
  final ValueChanged<String> onLangChanged;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late String _lang = widget.initial?.lang ?? 'en';
  late final List<Person> _people = [...?widget.initial?.people];
  bool _showError = false;

  S get s => S(_lang);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _addPerson() async {
    final person = await showDialog<Person>(
      context: context,
      builder: (_) => _PersonDialog(s: s),
    );
    if (person != null) setState(() => _people.add(person));
  }

  void _finish() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    widget.onDone(Profile(name: name, lang: _lang, people: List.unmodifiable(_people)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 8),
            Text(s.welcome, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(s.welcomeSub, style: TextStyle(color: scheme.onSurface.withValues(alpha: .7))),
            const SizedBox(height: 24),
            Text(s.language, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ar', label: Text('العربية')),
              ],
              selected: {_lang},
              onSelectionChanged: (v) {
                setState(() => _lang = v.first);
                widget.onLangChanged(_lang);
              },
            ),
            const SizedBox(height: 24),
            TextField(
              key: const Key('owner-name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: s.yourName,
                errorText: _showError && _name.text.trim().isEmpty ? s.nameNeeded : null,
              ),
              onChanged: (_) {
                if (_showError) setState(() {});
              },
            ),
            const SizedBox(height: 28),
            Text(s.yourPeople, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            const SizedBox(height: 4),
            Text(s.yourPeopleSub, style: TextStyle(color: scheme.onSurface.withValues(alpha: .7))),
            const SizedBox(height: 12),
            for (final (i, p) in _people.indexed)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    child: Text(p.name.characters.first.toUpperCase()),
                  ),
                  title: Text(p.name),
                  subtitle: Text([p.relation.label(_lang), if (p.city != null) p.city!].join(' · ')),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: s.cancel,
                    onPressed: () => setState(() => _people.removeAt(i)),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _addPerson,
              icon: const Icon(Icons.person_add_alt),
              label: Text(s.addPerson),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
            const SizedBox(height: 32),
            FilledButton(
              key: const Key('finish-setup'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.secondary,
                foregroundColor: scheme.onSecondary,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _finish,
              child: Text(s.start, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonDialog extends StatefulWidget {
  const _PersonDialog({required this.s});
  final S s;

  @override
  State<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends State<_PersonDialog> {
  final _name = TextEditingController();
  final _city = TextEditingController();
  Relation _relation = Relation.spouse;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AlertDialog(
      title: Text(s.addPerson),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: s.name),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<Relation>(
            initialValue: _relation,
            decoration: InputDecoration(labelText: s.relation),
            items: [
              for (final r in Relation.values)
                DropdownMenuItem(value: r, child: Text(r.label(s.lang))),
            ],
            onChanged: (r) => setState(() => _relation = r ?? _relation),
          ),
          const SizedBox(height: 12),
          TextField(controller: _city, decoration: InputDecoration(labelText: s.city)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            final city = _city.text.trim();
            Navigator.pop(
              context,
              Person(name: name, relation: _relation, city: city.isEmpty ? null : city),
            );
          },
          child: Text(s.add),
        ),
      ],
    );
  }
}
