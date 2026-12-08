import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/widgets/app_them.dart';
import 'package:google_fonts/google_fonts.dart';

class HijriEventsCard extends StatefulWidget {
  const HijriEventsCard({super.key});

  @override
  State<HijriEventsCard> createState() => _HijriEventsCardState();
}

class _HijriEvent {
  final String days;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;

  const _HijriEvent({
    required this.days,
    required this.titleAr,
    required this.titleEn,
    required this.descAr,
    required this.descEn,
  });

  factory _HijriEvent.fromJson(Map<String, dynamic> json) {
    return _HijriEvent(
      days: json['days']?.toString() ?? '',
      titleAr: json['titleAr']?.toString() ?? '',
      titleEn: json['titleEn']?.toString() ?? '',
      descAr: json['descAr']?.toString() ?? '',
      descEn: json['descEn']?.toString() ?? '',
    );
  }

  (int?, int?) get dayRange {
    final parts = days.split('-').map(int.tryParse).toList();
    if (parts.isEmpty) return (null, null);
    final start = parts.first;
    final end = parts.length > 1 ? parts.last : parts.first;
    return (start, end);
  }
}

class _HijriMonthEvents {
  final String nameAr;
  final String nameEn;
  final List<_HijriEvent> events;

  const _HijriMonthEvents({
    required this.nameAr,
    required this.nameEn,
    required this.events,
  });
}

class _HijriEventsCardState extends State<HijriEventsCard> {
  static const _primaryColor = Color(0xFF8B0000);
  static const _cardBg = Color(0xFFF8F5EF);
  static const _rotateInterval = Duration(seconds: 6);

  final PageController _pageController = PageController();
  Timer? _rotateTimer;
  _HijriMonthEvents? _month;
  int _currentPage = 0;
  int _hijriDay = 0;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/data/hijriEvents.json');
      final decoded = jsonDecode(raw);
      final months = (decoded['months'] as List?) ?? const [];

      final adjusted = DateTime.now()
          .add(Duration(days: Globals.totalHijriAdjustment + 1));
      final hijri = HijriCalendar.fromDate(adjusted);
      final monthNumber = hijri.hMonth;
      _hijriDay = hijri.hDay;

      Map<String, dynamic>? match;
      for (final m in months) {
        if (m is Map && (m['month'] as num?)?.toInt() == monthNumber) {
          match = Map<String, dynamic>.from(m);
          break;
        }
      }
      if (match == null) return;

      final events = ((match['events'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => _HijriEvent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (events.isEmpty) return;

      if (!mounted) return;
      setState(() {
        _month = _HijriMonthEvents(
          nameAr: match?['nameAr']?.toString() ?? '',
          nameEn: match?['nameEn']?.toString() ?? '',
          events: events,
        );
        _loaded = true;
      });
      _startRotation();
    } catch (_) {}
  }

  void _startRotation() {
    _rotateTimer?.cancel();
    if ((_month?.events.length ?? 0) < 2) return;
    _rotateTimer = Timer.periodic(_rotateInterval, (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_currentPage + 1) % _month!.events.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  void _previousPage() {
    if (_month == null || _currentPage <= 0) return;
    _rotateTimer?.cancel();
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _nextPage() {
    if (_month == null || _currentPage >= _month!.events.length - 1) return;
    _rotateTimer?.cancel();
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _rotateTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  String _eventStatus(_HijriEvent event, bool isArabic) {
    final (start, end) = event.dayRange;
    if (start == null) return '';
    final today = _hijriDay;
    if (today >= start && today <= (end ?? start)) {
      return isArabic ? 'اليوم' : 'Today';
    }
    return '';
  }

  void _showEventDetails(_HijriEvent event, bool isArabic) {
    final isEnglish = Globals.languageState ?? false;
    final title = isArabic
        ? (event.titleAr.isNotEmpty ? event.titleAr : event.titleEn)
        : (event.titleEn.isNotEmpty ? event.titleEn : event.titleAr);
    final desc = isArabic
        ? (event.descAr.isNotEmpty ? event.descAr : event.descEn)
        : (event.descEn.isNotEmpty ? event.descEn : event.descAr);

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.event_note_outlined,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.getFont(
                      'Tajawal',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${isArabic ? 'هجري' : 'Hijri'} ${event.days}',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.getFont(
                      isEnglish ? 'Roboto' : 'Tajawal',
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      desc,
                      textAlign: isArabic ? TextAlign.right : TextAlign.left,
                      style: GoogleFonts.getFont(
                        isEnglish ? 'Roboto' : 'Tajawal',
                        fontSize: 15,
                        height: 1.7,
                        color: Colors.white.withOpacity(0.95),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withOpacity(0.2),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        isArabic ? 'إغلاق' : 'Close',
                        style: GoogleFonts.getFont(
                          isEnglish ? 'Roboto' : 'Tajawal',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _month == null) return const SizedBox.shrink();

    final isArabic = !(Globals.languageState ?? false);
    final isEnglish = Globals.languageState ?? false;
    final month = _month!;
    final monthName = isArabic ? month.nameAr : month.nameEn;
    final currentEvent = month.events[_currentPage];
    final status = _eventStatus(currentEvent, isArabic);
    final isToday = status.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: _cardBg,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 2,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header centered
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                child: Center(
                  child: Text(
                    isArabic ? 'مناسبات  الشهر  الهجري' : 'Monthly Islamic Occasions',
                    style: GoogleFonts.getFont(
                      isEnglish ? 'Roboto' : 'Tajawal',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 5),

              // Content box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(
                    color: _primaryColor.withOpacity(0.2),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  textDirection:
                      isArabic ? TextDirection.rtl : TextDirection.ltr,
                  children: [
                    // Day badge right side - full height
                    Container(
                      width: 60,
                      height: 115,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isToday
                              ? const Color(0xFFD4AF37)
                              : _primaryColor.withOpacity(0.2),
                          width: isToday ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            currentEvent.days.split('-').first,
                            style: GoogleFonts.getFont(
                              isEnglish ? 'Roboto' : 'Tajawal',
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: _primaryColor,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currentEvent.days.contains('-')
                                ? currentEvent.days.split('-').last
                                : monthName,
                            style: GoogleFonts.getFont(
                              isEnglish ? 'Roboto' : 'Tajawal',
                              fontSize: 17,
                              color: const Color(0xFF888888),
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Content left side
                    Expanded(
                      child: InkWell(
                        onTap: () => _showEventDetails(currentEvent, isArabic),
                        borderRadius: BorderRadius.circular(8),
                        child: Column(
                          crossAxisAlignment: isArabic
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Row(
                              textDirection: isArabic
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              children: [
                                Expanded(
                                  child: Text(
                                    isArabic
                                        ? (currentEvent.titleAr.isNotEmpty
                                            ? currentEvent.titleAr
                                            : currentEvent.titleEn)
                                        : (currentEvent.titleEn.isNotEmpty
                                            ? currentEvent.titleEn
                                            : currentEvent.titleAr),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: isArabic
                                        ? TextAlign.right
                                        : TextAlign.left,
                                    style: GoogleFonts.getFont(
                                      isEnglish ? 'Roboto' : 'Tajawal',
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: _primaryColor,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                                if (isToday)
                                  Container(
                                    margin: const EdgeInsetsDirectional.only(
                                        start: 8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD4AF37),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      status,
                                      style: GoogleFonts.getFont(
                                        isEnglish ? 'Roboto' : 'Tajawal',
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isArabic
                                  ? (currentEvent.descAr.isNotEmpty
                                      ? currentEvent.descAr
                                      : currentEvent.descEn)
                                  : (currentEvent.descEn.isNotEmpty
                                      ? currentEvent.descEn
                                      : currentEvent.descAr),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              textAlign:
                                  isArabic ? TextAlign.right : TextAlign.left,
                              style: GoogleFonts.getFont(
                                isEnglish ? 'Roboto' : 'Tajawal',
                                fontSize: 13,
                                color: const Color(0xFF666666),
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isArabic ? 'اضغط لعرض التفاصيل' : 'Tap for details',
                              textAlign:
                                  isArabic ? TextAlign.right : TextAlign.left,
                              style: GoogleFonts.getFont(
                                isEnglish ? 'Roboto' : 'Tajawal',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Navigation
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: _previousPage,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _currentPage > 0
                            ? _primaryColor.withOpacity(0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        isArabic
                            ? Icons.arrow_forward_ios
                            : Icons.arrow_back_ios,
                        color: _currentPage > 0
                            ? _primaryColor
                            : _primaryColor.withOpacity(0.3),
                        size: 18,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(month.events.length, (index) {
                      final active = index == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? _primaryColor
                              : _primaryColor.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                  InkWell(
                    onTap: _nextPage,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _currentPage < month.events.length - 1
                            ? _primaryColor.withOpacity(0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        isArabic
                            ? Icons.arrow_back_ios
                            : Icons.arrow_forward_ios,
                        color: _currentPage < month.events.length - 1
                            ? _primaryColor
                            : _primaryColor.withOpacity(0.3),
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
