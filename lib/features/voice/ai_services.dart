import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'when_resolver.dart';

/// API keys the user pastes in Settings. Stored only in Android Keystore
/// backed secure storage; never in the code or the database.
class AiKeys {
  static const _storage = FlutterSecureStorage();
  static const _anthropic = 'yomi.key.anthropic';
  static const _openai = 'yomi.key.openai';

  static Future<String?> anthropic() => _read(_anthropic);
  static Future<String?> openai() => _read(_openai);
  static Future<void> setAnthropic(String? v) => _write(_anthropic, v);
  static Future<void> setOpenai(String? v) => _write(_openai, v);

  static Future<String?> _read(String k) async {
    try {
      final v = await _storage.read(key: k);
      return v == null || v.isEmpty ? null : v;
    } on Object {
      return null;
    }
  }

  static Future<void> _write(String k, String? v) =>
      v == null || v.trim().isEmpty ? _storage.delete(key: k) : _storage.write(key: k, value: v.trim());
}

class AiException implements Exception {
  AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Speech-to-text. Sends only the audio of this one note.
class OpenAiTranscriber {
  OpenAiTranscriber(this.apiKey, {http.Client? client}) : _client = client ?? http.Client();
  final String apiKey;
  final http.Client _client;

  static const model = 'gpt-4o-mini-transcribe';

  Future<String> transcribe(File audio) async {
    final req = http.MultipartRequest('POST', Uri.parse('https://api.openai.com/v1/audio/transcriptions'))
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..fields['model'] = model
      ..fields['response_format'] = 'json'
      ..fields['prompt'] = 'Egyptian Arabic mixed with English. Personal reminders, expenses in dirhams (درهم), prayer names.'
      ..files.add(await http.MultipartFile.fromPath('file', audio.path));
    final res = await http.Response.fromStream(await _client.send(req));
    if (res.statusCode != 200) {
      throw AiException('Speech-to-text failed (${res.statusCode})');
    }
    return (jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>)['text'] as String? ?? '';
  }
}

/// One item Claude found in the note.
class CapturedItem {
  CapturedItem({
    required this.kind,
    required this.title,
    this.amount,
    this.currency,
    this.person,
    this.category,
    this.when = const WhenSpec(),
    this.confidence = 0,
  });

  /// expense, income, task, work_task, reminder, wishlist, prayer_log, note
  String kind;
  String title;
  double? amount;
  String? currency;
  String? person;
  String? category;
  WhenSpec when;
  double confidence;

  static CapturedItem fromJson(Map<String, dynamic> j) => CapturedItem(
        kind: j['kind'] as String,
        title: (j['title'] as String?)?.trim() ?? '',
        amount: (j['amount'] as num?)?.toDouble(),
        currency: j['currency'] as String?,
        person: j['person'] as String?,
        category: j['category'] as String?,
        when: WhenSpec.fromJson(j['when'] as Map<String, dynamic>?),
        confidence: (j['confidence'] as num?)?.toDouble() ?? 0,
      );
}

const itemKinds = ['expense', 'income', 'task', 'work_task', 'reminder', 'wishlist', 'prayer_log', 'note'];

/// Turns a transcript into structured items with Claude.
/// Sends only: the transcript, the current date/time and timezone, the
/// user's people (first names and relations) and category keys.
class ClaudeParser {
  ClaudeParser(this.apiKey, {http.Client? client}) : _client = client ?? http.Client();
  final String apiKey;
  final http.Client _client;

  static const model = 'claude-haiku-5-5';

  static const _system = '''
You turn one short voice note into structured items for a personal day planner.
The note is in Egyptian Arabic, English, or both mixed in one sentence.
One note can contain several items; return each one separately and in order.

Kinds:
- expense: money spent ("اشتريت غدا ب٤٥ درهم"). amount is a number; currency AED unless another is said (جنيه = EGP).
- income: money received.
- task: something to do. work_task: something to do for work.
- reminder: something to be reminded of at a time ("فكرني أكلم ماما بعد العصر").
- wishlist: something a person wants or would like to buy ("عايزة شنطة جديدة"). person = who wants it.
- prayer_log: the user says they prayed a prayer. title = the prayer name in English (fajr, dhuhr, asr, maghrib, isha).
- note: anything else worth keeping.

Rules:
- title: short, in the language the user used for that part, without the time words.
- person: copy a name exactly from the people list when the note refers to them, including by relation
  (ماما/mom = the mother, مراتي/my wife = the spouse). Otherwise null.
- category: one of the given category keys for expenses, else null.
- when: what the user said about time, not a computed date. day_offset 0 today, 1 tomorrow (بكرة), 2 (بعد بكرة).
  prayer + prayer_relation for "after/before Asr". part_of_day for "الصبح/بالليل". weekday 1=Monday..7=Sunday for named days.
  time as HH:mm (24h) only when a clock time is said. Leave everything null when no time was said.
- confidence: 0..1, how sure you are about this item.
''';

  static Map<String, dynamic> get schema {
    Map<String, dynamic> nullable(String type, {List<String>? values}) => {
          'type': [type, 'null'],
          if (values != null) 'enum': [...values, null],
        };
    return {
      'type': 'object',
      'additionalProperties': false,
      'required': ['items'],
      'properties': {
        'items': {
          'type': 'array',
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'required': ['kind', 'title', 'amount', 'currency', 'person', 'category', 'when', 'confidence'],
            'properties': {
              'kind': {'type': 'string', 'enum': itemKinds},
              'title': {'type': 'string'},
              'amount': nullable('number'),
              'currency': nullable('string'),
              'person': nullable('string'),
              'category': nullable('string'),
              'confidence': {'type': 'number'},
              'when': {
                'type': 'object',
                'additionalProperties': false,
                'required': ['day_offset', 'date', 'time', 'prayer', 'prayer_relation', 'part_of_day', 'weekday'],
                'properties': {
                  'day_offset': nullable('integer'),
                  'date': nullable('string'),
                  'time': nullable('string'),
                  'prayer': nullable('string', values: ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']),
                  'prayer_relation': nullable('string', values: ['before', 'after']),
                  'part_of_day': nullable('string', values: ['morning', 'afternoon', 'evening', 'night']),
                  'weekday': nullable('integer'),
                },
              },
            },
          },
        },
      },
    };
  }

  /// Builds the request body. Kept separate so tests can check exactly
  /// what leaves the phone.
  static Map<String, dynamic> requestBody({
    required String transcript,
    required DateTime now,
    required String timezone,
    required List<({String name, String relation})> people,
    required List<String> categoryKeys,
  }) {
    final context = {
      'now': now.toIso8601String(),
      'weekday': now.weekday,
      'timezone': timezone,
      'people': [for (final p in people) {'name': p.name, 'relation': p.relation}],
      'categories': categoryKeys,
    };
    return {
      'model': model,
      'max_tokens': 4096,
      'system': _system,
      'output_config': {
        'effort': 'low',
        'format': {'type': 'json_schema', 'schema': schema},
      },
      'messages': [
        {
          'role': 'user',
          'content': 'Context: ${jsonEncode(context)}\n\nVoice note transcript:\n$transcript',
        },
      ],
    };
  }

  static List<CapturedItem> parseResponse(Map<String, dynamic> body) {
    if (body['stop_reason'] == 'refusal') throw AiException('The AI declined this note.');
    final text = (body['content'] as List)
        .whereType<Map<String, dynamic>>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'] as String)
        .join();
    final json = jsonDecode(text) as Map<String, dynamic>;
    return [
      for (final i in (json['items'] as List).cast<Map<String, dynamic>>())
        if (itemKinds.contains(i['kind'])) CapturedItem.fromJson(i),
    ];
  }

  Future<List<CapturedItem>> parse({
    required String transcript,
    required DateTime now,
    required String timezone,
    required List<({String name, String relation})> people,
    required List<String> categoryKeys,
  }) async {
    final res = await _client.post(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {
        'content-type': 'application/json',
        'x-api-key': apiKey,
        'anthropic-version': '2026-10-21',
      },
      body: jsonEncode(requestBody(
        transcript: transcript,
        now: now,
        timezone: timezone,
        people: people,
        categoryKeys: categoryKeys,
      )),
    );
    if (res.statusCode != 200) {
      throw AiException('AI request failed (${res.statusCode})');
    }
    return parseResponse(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }
}
