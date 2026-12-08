import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/models/islamic_event.dart';

class TodayIslamicEvents {
  final List<IslamicEvent> events;
  final int currentHijriYear;
  final int hijriMonth;
  final int hijriDay;

  const TodayIslamicEvents({
    required this.events,
    required this.currentHijriYear,
    required this.hijriMonth,
    required this.hijriDay,
  });

  bool get isEmpty => events.isEmpty;
}

class IslamicEventService {
  static Future<List<IslamicEvent>>? _allEvents;

  static Future<TodayIslamicEvents> loadForToday() async {
    final all = await _loadAll();
    return _selectForToday(all);
  }

  static Future<List<IslamicEvent>> _loadAll() {
    _allEvents ??= _readEvents();
    return _allEvents!;
  }

  static Future<List<IslamicEvent>> _readEvents() async {
    final raw = await rootBundle.loadString('assets/data/islamicEvents.JSON');
    try {
      return await compute(parseIslamicEvents, raw);
    } catch (_) {
      return parseIslamicEvents(raw);
    }
  }

  static TodayIslamicEvents _selectForToday(List<IslamicEvent> all) {
    final now = DateTime.now();
    final adjusted = now.add(Duration(days: Globals.totalHijriAdjustment + 1));
    final hijri = HijriCalendar.fromDate(adjusted);
    final month = hijri.hMonth;
    final day = hijri.hDay;

    final today = all.where((event) {
      return event.hijriMonth == month && event.hijriDay == day;
    }).toList()
      ..sort((a, b) {
        final byKind = _kindRank(a.kind).compareTo(_kindRank(b.kind));
        if (byKind != 0) return byKind;
        return a.id.compareTo(b.id);
      });

    return TodayIslamicEvents(
      events: today,
      currentHijriYear: hijri.hYear,
      hijriMonth: month,
      hijriDay: day,
    );
  }

  static int _kindRank(String kind) {
    switch (kind) {
      case 'observance':
        return 0;
      case 'event':
        return 1;
      case 'death':
        return 2;
      case 'birth':
        return 3;
      default:
        return 4;
    }
  }
}

List<IslamicEvent> parseIslamicEvents(String raw) {
  final decoded = jsonDecode(raw);
  List<dynamic> items = const [];

  if (decoded is List) {
    items = decoded;
  } else if (decoded is Map) {
    for (final value in decoded.values) {
      if (value is List) {
        items = value;
        break;
      }
    }
  }

  final events = <IslamicEvent>[];
  for (final item in items) {
    if (item is Map) {
      events.add(IslamicEvent.fromJson(Map<String, dynamic>.from(item)));
    }
  }
  return events;
}
