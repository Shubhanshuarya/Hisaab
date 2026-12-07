import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class RawSms {
  final String id;
  final String address;
  final String body;
  final DateTime date;
  RawSms(this.id, this.address, this.body, this.date);
}

/// Reads the phone's SMS inbox through a small Android channel
/// (see MainActivity.kt). Android only.
class SmsSource {
  static const _ch = MethodChannel('hisaab/sms');

  static Future<bool> ensurePermission() async {
    final s = await Permission.sms.status;
    if (s.isGranted) return true;
    return (await Permission.sms.request()).isGranted;
  }

  static Future<bool> hasPermission() => Permission.sms.isGranted;

  /// Messages received after [since] (epoch millis), oldest first.
  static Future<List<RawSms>> inbox({int since = 0}) async {
    final list = await _ch.invokeListMethod<Map>('inbox', {'since': since}) ?? [];
    return list
        .map((m) => RawSms(
              '${m['id']}',
              (m['address'] ?? '') as String,
              (m['body'] ?? '') as String,
              DateTime.fromMillisecondsSinceEpoch((m['date'] as num).toInt()),
            ))
        .toList();
  }
}
