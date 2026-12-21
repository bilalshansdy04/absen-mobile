import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class ShiftReminders {
  static const _channel = MethodChannel('absen/shifts');

  static List<Map<String, dynamic>> plan({
    required List<Map<String, dynamic>> agenda,
    required String today,
    required String status,
    required Map<String, dynamic>? settings,
    required DateTime now,
  }) {
    final items = <Map<String, dynamic>>[];
    if (settings == null) return items;
    for (final shift in agenda) {
      final day = shift['day'] as String;
      if (day.compareTo(today) < 0 || shift['absence'] != null) continue;
      DateTime instant(String clock) {
        final date = DateTime.parse('${day}T$clock:00+07:00');
        return clock.compareTo('04:00') < 0
            ? date.add(const Duration(days: 1))
            : date;
      }

      final start = instant(shift['start']);
      final end = instant(shift['finish']);
      for (final incoming in [true, false]) {
        if (day == today &&
            (status == 'COMPLETED' || (incoming && status == 'CHECKED_IN'))) {
          continue;
        }
        final target = incoming ? start : end;
        final minutes = settings[incoming ? 'beforeIn' : 'beforeOut'] as int;
        var at = target.subtract(Duration(minutes: minutes));
        if (!incoming && !at.isAfter(start)) at = end;
        if (!at.isAfter(now)) continue;
        var until = target.add(const Duration(minutes: 30));
        if (incoming && until.isAfter(end)) until = end;
        items.add({
          'at': at.millisecondsSinceEpoch,
          'until': until.millisecondsSinceEpoch,
          'clock': shift[incoming ? 'start' : 'finish'],
          'incoming': incoming,
        });
      }
    }
    items.sort((a, b) => (a['at'] as int).compareTo(b['at']));
    return items;
  }

  static Future<bool?> sync(List<Map<String, dynamic>> items) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<bool>('sync', jsonEncode(items));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<void> allow() => _channel.invokeMethod<void>('allow');
}
