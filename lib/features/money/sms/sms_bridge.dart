import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../money_repo.dart';
import 'sms_parser.dart';

/// Moves bank messages captured by the native receiver into the review
/// inbox. Only whitelisted senders ever reach this code.
class SmsBridge {
  SmsBridge(this.repo, {SmsParser? parser}) : parser = parser ?? SmsParser();

  static const _channel = MethodChannel('yomi/sms');
  final MoneyRepo repo;
  final SmsParser parser;

  static bool get supported => Platform.isAndroid;

  static Future<bool> hasPermission() async => supported && await Permission.sms.isGranted;

  static Future<bool> requestPermission() async =>
      supported && (await Permission.sms.request()).isGranted;

  /// Messages that arrived while the app was closed.
  Future<ImportResult> drainQueue() async {
    if (!supported) return const ImportResult(0, 0);
    final raw = await _channel.invokeMethod<String>('drain');
    return _import(raw);
  }

  /// Past bank messages from the phone's inbox.
  Future<ImportResult> importHistory({int days = 60}) async {
    if (!await hasPermission()) return const ImportResult(0, 0);
    final since = DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final raw = await _channel.invokeMethod<String>('history', {'sinceMillis': since});
    return _import(raw);
  }

  Future<ImportResult> _import(String? raw) async {
    if (raw == null || raw.isEmpty) return const ImportResult(0, 0);
    var added = 0, unread = 0;
    for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
      final body = m['body'] as String;
      final result = parser.parse(sender: m['sender'] as String, body: body);
      if (result is Parsed) {
        if (await repo.importParsed(result.transaction, source: 'sms', rawBody: body)) added++;
      } else if (result is Unparsed) {
        unread++;
      }
    }
    return ImportResult(added, unread);
  }
}

class ImportResult {
  const ImportResult(this.added, this.notUnderstood);
  final int added;
  final int notUnderstood;
}
