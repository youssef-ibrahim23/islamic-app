import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/widgets/app_them.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AllahNamesPage extends StatefulWidget {
  const AllahNamesPage({super.key});

  @override
  State<AllahNamesPage> createState() => _AllahNamesPageState();
}

class _AllahNamesPageState extends State<AllahNamesPage> {
  Future<List<dynamic>>? _allahNamesData;
  late final bool isEnglish;

  static const String _infoShownKey = 'allah_names_info_shown';

  @override
  void initState() {
    super.initState();
    isEnglish = Globals.languageState ?? false;
    _allahNamesData = _loadAllahNamesData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showInfoDialogIfFirstTime();
    });
  }

  Future<void> _showInfoDialogIfFirstTime() async {
    final prefs = await SharedPreferences.getInstance();
    final hasShown = prefs.getBool(_infoShownKey) ?? false;
    if (hasShown || !mounted) return;
    await prefs.setBool(_infoShownKey, true);
    if (!mounted) return;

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
                      Icons.touch_app_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isEnglish
                        ? 'The Beautiful Names of Allah'
                        : 'أسماء الله الحسنى',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.getFont(
                      'Tajawal',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isEnglish
                        ? 'Tap any name to learn its meaning and significance'
                        : 'اضغط على أي اسم لعرض معناه وفضله',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.getFont(
                      isEnglish ? 'Roboto' : 'Tajawal',
                      fontSize: 15,
                      height: 1.6,
                      color: Colors.white.withOpacity(0.95),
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
                        isEnglish ? 'Got it!' : 'فهمت!',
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

  Future<List<dynamic>> _loadAllahNamesData() async {
    final jsonString =
        await rootBundle.loadString('assets/data/AllahNames.JSON');
    final jsonData = json.decode(jsonString) as Map<String, dynamic>;
    final names = jsonData['أسماء الله الحسنى'];
    if (names is! List) {
      throw const FormatException('Allah names JSON is missing the names list');
    }
    return names;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: primaryColor,
        leading:           IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            Text(
              isEnglish ? 'Allah Names' : 'أسماء الله الحسنى',
              style: GoogleFonts.getFont(
                isEnglish ? 'Roboto' : 'Tajawal',
                fontSize: screenWidth * 0.06,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            SizedBox(height: screenHeight * 0.01,),
            Text(
              isEnglish ? 'The Beautiful Names of Allah' : 'أسماء الله الجميلة',
              style: GoogleFonts.getFont(
                isEnglish ? 'Roboto' : 'Tajawal',
                fontSize: screenWidth * 0.03,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFFF8F5EF),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/background.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Quran Book Content
              Expanded(
                child: FutureBuilder<List<dynamic>>(
                  future: _allahNamesData,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: primaryColor),
                      );
                    }

                    if (snapshot.hasError || !snapshot.hasData) {
                      return Center(
                        child: Text(
                          isEnglish ? 'Error loading names' : 'خطأ في تحميل الأسماء',
                          style: GoogleFonts.getFont(
                            isEnglish ? 'Roboto' : 'Tajawal',
                            fontSize: screenWidth * 0.04,
                            color: textColor,
                          ),
                        ),
                      );
                    }

                    return _buildQuranBook(snapshot.data!, screenWidth, screenHeight);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuranBook(List<dynamic> names, double screenWidth, double screenHeight) {
    return Container(
      margin: EdgeInsets.all(screenWidth * 0.04),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF9E7), // Inner page color
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
        border: Border.all(
          color: const Color(0xFF8B7355), // Gold/brown border
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(screenWidth * 0.04),
        child: Column(
          children: [
            // Decorative header
            _buildDecorativeHeader(screenWidth),

            SizedBox(height: screenHeight * 0.02),

            // Bismillah
            _buildBismillah(screenWidth),

            SizedBox(height: screenHeight * 0.03),

            // Names grid
            _buildNamesGrid(names, screenWidth),

            SizedBox(height: screenHeight * 0.03),

            // Decorative footer
            _buildDecorativeFooter(screenWidth),
          ],
        ),
      ),
    );
  }

  Widget _buildDecorativeHeader(double screenWidth) {
    return Container(
      height: screenWidth * 0.05,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            primaryColor.withOpacity(0.3),
            const Color(0xFFD4AF37),
            primaryColor.withOpacity(0.3),
          ],
        ),
        borderRadius: BorderRadius.circular(screenWidth * 0.02),
      ),
    );
  }

  Widget _buildBismillah(double screenWidth) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: screenWidth * 0.02),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: primaryColor.withOpacity(0.3),
            width: 2,
          ),
        ),
      ),
      child: Text(
        'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
        style: GoogleFonts.getFont(
          'Tajawal',
          fontSize: screenWidth * 0.06,
          fontWeight: FontWeight.bold,
          color: primaryColor,
          height: 1.5,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildNamesGrid(List<dynamic> names, double screenWidth) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: screenWidth * 0.02,
        mainAxisSpacing: screenWidth * 0.02,
        childAspectRatio: 1.2,
      ),
      itemCount: names.length,
      itemBuilder: (context, index) {
        final name = names[index] as Map<String, dynamic>;
        return _buildNameCard(name, screenWidth);
      },
      ),
    );
  }

  Widget _buildNameCard(Map<String, dynamic> name, double screenWidth) {
    return GestureDetector(
      onTap: () => _showNameDialog(name, screenWidth),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(screenWidth * 0.02),
          border: Border.all(
            color: primaryColor.withOpacity(0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(screenWidth * 0.02),
            child: Text(
              name['name'] as String,
              style: GoogleFonts.getFont(
                'Tajawal',
                fontSize: screenWidth * 0.05,
                fontWeight: FontWeight.bold,
                color: primaryColor,
                height: 1.3,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  void _showNameDialog(Map<String, dynamic> name, double screenWidth) {
    final font = isEnglish ? 'Roboto' : 'Tajawal';
    final nameAr = name['name'] as String? ?? '';
    final nameEn = name['nameEn'] as String? ?? '';
    final meaning = name['meaning'] as String? ?? '';
    final meaningAr = name['meaningAr'] as String? ?? '';
    final reference = name['reference'] as String? ?? '';

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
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
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),
                Padding(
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
                          Icons.star_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      )
                          .animate()
                          .scale(delay: 200.ms, duration: 300.ms)
                          .then()
                          .shimmer(
                            delay: 600.ms,
                            duration: 1000.ms,
                            color: Colors.white.withOpacity(0.3),
                          ),
                      const SizedBox(height: 20),
                      Text(
                        nameAr,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.getFont(
                          'Tajawal',
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 4,
                              offset: const Offset(1, 1),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 300.ms, duration: 400.ms),
                      if (nameEn.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          nameEn,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.getFont(
                            font,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ).animate().fadeIn(delay: 350.ms, duration: 400.ms),
                      ],
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.15),
                          ),
                        ),
                        child: Column(
                          children: [
                            if (meaning.isNotEmpty)
                              Text(
                                isEnglish ? meaning : meaningAr,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.getFont(
                                  isEnglish ? 'Roboto' : 'Tajawal',
                                  fontSize: 14,
                                  height: 1.6,
                                  color: Colors.white.withOpacity(0.95),
                                ),
                              ),
                            if (reference.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                reference,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.getFont(
                                  font,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: highlightColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ).animate().fadeIn(delay: 450.ms, duration: 400.ms),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.2),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 12,
                          ),
                        ),
                        child: Text(
                          isEnglish ? 'Close' : 'إغلاق',
                          style: GoogleFonts.getFont(
                            font,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ).animate().fadeIn(delay: 550.ms, duration: 300.ms),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDecorativeFooter(double screenWidth) {
    return Column(
      children: [
        Container(
          height: screenWidth * 0.05,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                primaryColor.withOpacity(0.3),
                const Color(0xFFD4AF37),
                primaryColor.withOpacity(0.3),
              ],
            ),
            borderRadius: BorderRadius.circular(screenWidth * 0.02),
          ),
        ),
        SizedBox(height: screenWidth * 0.03),
        Text(
          isEnglish ? 'There is nothing like Him' : '﴾ لَيْسَ كَمِثْلِهِ شَيْءٌ ﴿',
          style: GoogleFonts.getFont(
            'Tajawal',
            fontSize: screenWidth * 0.04,
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
