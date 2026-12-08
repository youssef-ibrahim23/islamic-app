import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/services/quran_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuranServices verse search', () {
    test('normalizes Arabic text with and without dagger alif expansion', () {
      const uthmani = 'مَـٰلِكِ يَوْمِ ٱلدِّينِ';
      expect(
        QuranServices.normalizeArabicForSearch(uthmani),
        'ملك يوم الدين',
      );
      expect(
        QuranServices.normalizeArabicForSearch(
          uthmani,
          expandDaggerAlif: true,
        ),
        'مالك يوم الدين',
      );
    });

    test('finds verses by Arabic text across Uthmani spellings', () async {
      final kursi = await QuranServices.searchVerses(
        'الله لا اله الا هو الحي القيوم',
      );
      expect(
        kursi.matches.any((m) => m.surahId == 2 && m.verseNumber == 255),
        isTrue,
      );

      final malik = await QuranServices.searchVerses('مالك يوم الدين');
      expect(
        malik.matches.any((m) => m.surahId == 1 && m.verseNumber == 4),
        isTrue,
      );

      final kitab = await QuranServices.searchVerses('ذلك الكتاب لا ريب فيه');
      expect(
        kitab.matches.any((m) => m.surahId == 2 && m.verseNumber == 2),
        isTrue,
      );

      final ikhlas = await QuranServices.searchVerses('قل هو الله احد');
      expect(
        ikhlas.matches.any((m) => m.surahId == 112 && m.verseNumber == 1),
        isTrue,
      );
    });

    test('finds verses by surah:ayah reference in Latin and Arabic digits',
        () async {
      final latin = await QuranServices.searchVerses('2:255');
      expect(latin.matches.length, 1);
      expect(latin.matches.first.surahId, 2);
      expect(latin.matches.first.verseNumber, 255);

      final arabicDigits = await QuranServices.searchVerses('٢:٢٥٥');
      expect(arabicDigits.matches.length, 1);
      expect(arabicDigits.matches.first.surahId, 2);
      expect(arabicDigits.matches.first.verseNumber, 255);
    });
  });
}
