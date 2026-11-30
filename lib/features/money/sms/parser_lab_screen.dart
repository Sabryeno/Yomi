import 'package:material_ui/material_ui.dart';

import '../../../core/profile/profile.dart';
import '../../../core/theme/yomi_theme.dart';
import 'parsed_transaction.dart';
import 'sms_parser.dart';

/// Paste any bank SMS and see exactly how Yomi reads it.
/// Nothing typed here is stored or sent anywhere.
class ParserLabScreen extends StatefulWidget {
  const ParserLabScreen({super.key, this.profile});

  /// The user's own people, used for the "who was it sent to?" question.
  final Profile? profile;

  @override
  State<ParserLabScreen> createState() => _ParserLabScreenState();
}

class _ParserLabScreenState extends State<ParserLabScreen> {
  final _sender = TextEditingController(text: 'ADCBAlert');
  final _body = TextEditingController();
  final _parser = SmsParser();
  SmsParseResult? _result;

  static const _samples = [
    'Debit Card XX1234 linked to account XX555123 was used for AED875.10 on Nov 22 2026 4:15PM at BOTIM MONEY, AE. Available Balance AED 1963.60',
    'AED 41.50 has been refunded to your Debit Card xxxx1234 on Nov 16, 2026 13:43:49 by PLAYTOMIC.IO E00894.The amount will be credited to your account within 2-3 working days.',
    'AED1500 has been deposited via CDM in your account XXX555123 on Nov 18 2026 11:31 at AAEIriseTwr. Available Balance is AED1653.42.',
  ];

  void _run() => setState(() {
        _result = _parser.parse(sender: _sender.text, body: _body.text);
      });

  @override
  void dispose() {
    _sender.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('SMS parser lab')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Paste a bank message to see how Yomi reads it. Nothing here is saved or sent.',
            style: TextStyle(color: scheme.onSurface.withValues(alpha: .7)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _sender,
            decoration: const InputDecoration(labelText: 'Sender'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (i, label) in ['Purchase', 'Refund', 'Deposit'].indexed)
                ActionChip(
                  label: Text('Sample: $label'),
                  onPressed: () {
                    _body.text = _samples[i];
                    _run();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.secondary,
              foregroundColor: scheme.onSecondary,
            ),
            onPressed: _run,
            child: const Text('Read message'),
          ),
          const SizedBox(height: 16),
          if (_result != null) _ResultCard(result: _result!, people: widget.profile?.people ?? const []),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.people});
  final SmsParseResult result;
  final List<Person> people;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[];
    String title;
    Color line;
    switch (result) {
      case NotWhitelisted():
        title = 'Ignored: sender is not a whitelisted bank';
        line = YomiColors.alert;
      case Unparsed(:final bankId):
        title = 'Not understood ($bankId). Would go to the AI fallback.';
        line = YomiColors.gold;
      case Parsed(:final transaction):
        final t = transaction;
        title = 'Read with rule ${t.ruleId}';
        line = YomiColors.success;
        rows.addAll([
          ('Type', t.type.name),
          ('Amount', t.signedAmount.toString()),
          if (t.merchantDisplay != null) ('Merchant', t.merchantDisplay!),
          if (t.location != null) ('Location', t.location!),
          if (t.cardLast4 != null) ('Card', '•• ${t.cardLast4}'),
          if (t.accountLast4 != null) ('Account', '•• ${t.accountLast4}'),
          ('Time', t.occurredAt?.toString() ?? 'not found'),
          if (t.availableBalance != null) ('Balance', t.availableBalance.toString()),
          if (t.pending) ('Status', 'Pending, credited in 2-3 days'),
          if (t.needsRecipient)
            ('Ask', 'Who was it sent to? ${[...people.map((p) => p.name), 'someone else'].join(' / ')}'),
          if (t.type == TxnType.transferOut) ('Category', 'Transfer (you pick the person)'),
        ]);
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: line, width: 3))),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final (k, v) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 90, child: Text(k, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Expanded(child: Text(v)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
