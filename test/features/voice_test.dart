import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yomi/features/deen/prayer_service.dart';
import 'package:yomi/features/voice/ai_services.dart';
import 'package:yomi/features/voice/when_resolver.dart';

PrayerDay fakePrayers(DateTime d) => PrayerDay(
      DateTime(d.year, d.month, d.day),
      [
        DateTime(d.year, d.month, d.day, 5, 25),
        DateTime(d.year, d.month, d.day, 12, 11),
        DateTime(d.year, d.month, d.day, 15, 11),
        DateTime(d.year, d.month, d.day, 17, 31),
        DateTime(d.year, d.month, d.day, 18, 48),
      ],
      DateTime(d.year, d.month, d.day, 6, 45),
    );

void main() {
  // Monday 30 Nov 2026, 09:00
  final now = DateTime(2026, 11, 30, 9);

  group('time resolver', () {
    test('nothing said about time', () {
      expect(resolveWhen(const WhenSpec(), now, fakePrayers), isNull);
    });

    test('"after Asr" today is 15 minutes after Asr', () {
      expect(resolveWhen(const WhenSpec(prayer: 'asr', prayerRelation: 'after'), now, fakePrayers), DateTime(2026, 11, 30, 15, 26));
    });

    test('"after Asr" said in the evening means tomorrow', () {
      final late = DateTime(2026, 11, 30, 20);
      expect(resolveWhen(const WhenSpec(prayer: 'asr', prayerRelation: 'after'), late, fakePrayers), DateTime(2026, 12, 1, 15, 26));
    });

    test('"before Maghrib" is 30 minutes before', () {
      expect(resolveWhen(const WhenSpec(prayer: 'maghrib', prayerRelation: 'before'), now, fakePrayers), DateTime(2026, 11, 30, 17, 1));
    });

    test('"بكرة الصبح" (tomorrow morning) is 09:00 tomorrow', () {
      expect(resolveWhen(const WhenSpec(dayOffset: 1, partOfDay: 'morning'), now, fakePrayers), DateTime(2026, 12, 1, 9));
    });

    test('"next Sunday" from Monday', () {
      expect(resolveWhen(const WhenSpec(weekday: 7), now, fakePrayers), DateTime(2026, 12, 6, 9));
    });

    test('a clock time already passed today moves to tomorrow', () {
      expect(resolveWhen(const WhenSpec(time: '08:00'), now, fakePrayers), DateTime(2026, 12, 1, 8));
      expect(resolveWhen(const WhenSpec(time: '21:30'), now, fakePrayers), DateTime(2026, 11, 30, 21, 30));
    });

    test('explicit date', () {
      expect(resolveWhen(const WhenSpec(date: '2026-12-25', time: '10:00'), now, fakePrayers), DateTime(2026, 12, 25, 10));
    });
  });

  group('what leaves the phone', () {
    test('the AI request holds only the transcript and minimal context', () {
      final body = ClaudeParser.requestBody(
        transcript: 'اشتريت غدا ب٤٥ درهم وفكرني أكلم ماما بعد العصر',
        now: now,
        timezone: 'Asia/Dubai',
        people: [(name: 'Nour', relation: 'mother')],
        categoryKeys: ['food', 'transfers'],
      );
      expect(body['model'], 'claude-haiku-5-5');
      expect(body.keys.toSet(), {'model', 'max_tokens', 'system', 'output_config', 'messages'});
      expect(body.containsKey('temperature'), isFalse);
      final msgs = body['messages'] as List;
      expect(msgs, hasLength(1));
      final content = (msgs.single as Map)['content'] as String;
      expect(content, contains('اشتريت غدا'));
      expect(content, contains('"people":[{"name":"Nour","relation":"mother"}]'));
      expect(content, contains('"categories":["food","transfers"]'));
      // Valid JSON schema request.
      final fmt = (body['output_config'] as Map)['format'] as Map;
      expect(fmt['type'], 'json_schema');
      expect(() => jsonEncode(body), returnsNormally);
    });
  });

  group('AI response parsing', () {
    Map<String, dynamic> reply(Object items, {String stop = 'end_turn'}) => {
          'stop_reason': stop,
          'content': [
            {'type': 'thinking', 'thinking': ''},
            {'type': 'text', 'text': jsonEncode({'items': items})},
          ],
        };

    test('one note, three items', () {
      Map<String, dynamic> when({int? dayOffset, String? prayer, String? rel}) => {
            'day_offset': dayOffset, 'date': null, 'time': null, 'prayer': prayer,
            'prayer_relation': rel, 'part_of_day': null, 'weekday': null,
          };
      final items = ClaudeParser.parseResponse(reply([
        {'kind': 'expense', 'title': 'غدا', 'amount': 45, 'currency': 'AED', 'person': null, 'category': 'food', 'when': when(dayOffset: 0), 'confidence': .95},
        {'kind': 'reminder', 'title': 'أكلم ماما', 'amount': null, 'currency': null, 'person': 'Nour', 'category': null, 'when': when(prayer: 'asr', rel: 'after'), 'confidence': .9},
        {'kind': 'wishlist', 'title': 'شنطة جديدة', 'amount': null, 'currency': null, 'person': null, 'category': null, 'when': when(), 'confidence': .8},
      ]));
      expect(items.map((i) => i.kind), ['expense', 'reminder', 'wishlist']);
      expect(items[0].amount, 45);
      expect(items[1].person, 'Nour');
      expect(resolveWhen(items[1].when, now, fakePrayers), DateTime(2026, 11, 30, 15, 26));
    });

    test('unknown kinds are dropped', () {
      final items = ClaudeParser.parseResponse(reply([
        {'kind': 'spaceship', 'title': 'x', 'amount': null, 'currency': null, 'person': null, 'category': null, 'when': null, 'confidence': 1},
      ]));
      expect(items, isEmpty);
    });

    test('a refusal is reported, not parsed', () {
      expect(() => ClaudeParser.parseResponse({'stop_reason': 'refusal', 'content': []}), throwsA(isA<AiException>()));
    });
  });
}
