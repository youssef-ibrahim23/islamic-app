class IslamicEvent {
  static const monthNamesEn = [
    'Muharram',
    'Safar',
    "Rabi' al-Awwal",
    "Rabi' al-Thani",
    'Jumada al-Ula',
    'Jumada al-Akhirah',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    'Dhul-Qadah',
    'Dhul-Hijjah',
  ];

  static const monthNamesAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  final int id;
  final String title;
  final String titleAr;
  final String details;
  final String detailsAr;
  final String hijriDate;
  final String gregorianDate;
  final int? hijriMonth;
  final int? hijriDay;
  final int? hijriYear;
  final int? gregorianYear;
  final String kind;

  const IslamicEvent({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.details,
    required this.detailsAr,
    required this.hijriDate,
    required this.gregorianDate,
    required this.hijriMonth,
    required this.hijriDay,
    required this.hijriYear,
    required this.gregorianYear,
    this.kind = 'event',
  });

  String titleFor(bool isEnglish) {
    if (isEnglish) return title.isNotEmpty ? title : titleAr;
    return titleAr.isNotEmpty ? titleAr : title;
  }

  String detailsFor(bool isEnglish) {
    if (isEnglish) return details.isNotEmpty ? details : detailsAr;
    return detailsAr.isNotEmpty ? detailsAr : details;
  }

  String kindLabel(bool isEnglish) {
    switch (kind) {
      case 'observance':
        return isEnglish ? 'Occasion' : 'مناسبة';
      case 'birth':
        return isEnglish ? 'Birth' : 'مولد';
      case 'death':
        return isEnglish ? 'Passing' : 'وفاة';
      default:
        return isEnglish ? 'Event' : 'حدث';
    }
  }

  /// Day, month, and historical year when the file records one.
  String hijriLabel(bool isEnglish) {
    final month = hijriMonth;
    final day = hijriDay;
    if (month == null || day == null || month < 1 || month > 12) {
      return hijriDate;
    }
    final monthName = isEnglish ? monthNamesEn[month - 1] : monthNamesAr[month - 1];
    final year = hijriYear == null
        ? ''
        : (isEnglish ? ' $hijriYear AH' : ' $hijriYear هـ');
    return '$day $monthName$year';
  }

  factory IslamicEvent.fromJson(Map<String, dynamic> json) {
    final hijriDate = _clean(json['hijri_date']?.toString() ?? '');
    final gregorianDate = _clean(json['gregorian_date']?.toString() ?? '');
    final years = _resolveYears(hijriDate, gregorianDate);
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse('$rawId') ?? 0;
    final explicitHijriYear = _asInt(json['hijri_year']);

    return IslamicEvent(
      id: id,
      title: _clean(json['title']?.toString() ?? ''),
      titleAr: _clean(json['title_ar']?.toString() ?? ''),
      details: _clean(json['details']?.toString() ?? ''),
      detailsAr: _clean(json['details_ar']?.toString() ?? ''),
      hijriDate: hijriDate,
      gregorianDate: gregorianDate,
      hijriMonth: _asInt(json['hijri_month']),
      hijriDay: _asInt(json['hijri_day']),
      hijriYear: explicitHijriYear ?? years.$1,
      gregorianYear: _asInt(json['gregorian_year']) ?? years.$2,
      kind: _clean(json['kind']?.toString() ?? 'event'),
    );
  }
}

int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.round();
  final text = value.toString().trim();
  if (text.isEmpty || text == 'null') return null;
  return int.tryParse(text);
}

String _clean(String input) {
  var text = input.replaceAll(RegExp(r'<[^>]*>'), '');
  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
  text = text.replaceAll(RegExp(r'[ \t]*\n[ \t]*'), '\n');
  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  text = text.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
  return text.trim();
}

/// Hijri and Gregorian years parsed from the file's date strings.
/// A few rows store the two years in swapped fields.
(int?, int?) _resolveYears(String hijriRaw, String gregRaw) {
  final hijriNumber = _yearNumber(hijriRaw);
  final gregNumber = _yearNumber(gregRaw);
  final gregTaggedHijri = _isHijriTag(gregRaw);
  final hijriTaggedGregorian = _isGregorianTag(hijriRaw);

  int? hijriYear;
  int? gregorianYear;

  if (hijriNumber != null &&
      gregNumber != null &&
      hijriNumber >= 400 &&
      gregNumber < 300 &&
      hijriNumber > gregNumber) {
    hijriYear = gregNumber;
    gregorianYear = hijriNumber;
    return (hijriYear, gregorianYear);
  }

  if (hijriNumber != null && hijriNumber <= 1600 && !hijriTaggedGregorian) {
    hijriYear = hijriNumber;
  } else if (hijriNumber != null && hijriNumber >= 500 && hijriNumber <= 2100) {
    gregorianYear = hijriNumber;
  }

  if (gregNumber != null && gregTaggedHijri && gregNumber <= 1600) {
    hijriYear ??= gregNumber;
  } else if (gregNumber != null &&
      !gregTaggedHijri &&
      gregNumber >= 500 &&
      gregNumber <= 2100) {
    gregorianYear ??= gregNumber;
  } else if (gregNumber != null &&
      gregNumber > 0 &&
      gregNumber < 500 &&
      hijriYear == null) {
    hijriYear = gregNumber;
  }

  return (hijriYear, gregorianYear);
}

int? _yearNumber(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (RegExp(
    r'january|february|march|april|may|june|july|august|september|october|november|december',
    caseSensitive: false,
  ).hasMatch(trimmed)) {
    return null;
  }
  final match = RegExp(r'\d{1,4}').firstMatch(trimmed);
  if (match == null) return null;
  final year = int.tryParse(match.group(0)!);
  if (year == null || year <= 0) return null;
  return year;
}

bool _isHijriTag(String raw) {
  final lower = raw.toLowerCase();
  return lower.contains('hijri') ||
      lower.contains('lunar') ||
      lower.contains('islamic');
}

bool _isGregorianTag(String raw) {
  final lower = raw.toLowerCase();
  return lower.contains(' ad') ||
      lower.contains(' ce') ||
      lower.endsWith('ad') ||
      lower.endsWith('ce') ||
      lower.endsWith(' c');
}
