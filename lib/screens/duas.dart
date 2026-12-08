import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/models/dua.dart';
import 'package:islamic_app/services/dua_service.dart';
import 'package:islamic_app/widgets/app_them.dart';
import 'package:islamic_app/widgets/azkar/message.dart';

class _DuaCategory {
  final String arabic;
  final String english;
  final FaIconData icon;
  final Color color;

  const _DuaCategory(this.arabic, this.english, this.icon, this.color);

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color, Color.lerp(color, Colors.black, 0.28)!],
      );
}


const _categories = <_DuaCategory>[
  _DuaCategory(
    'أدعية قرآنية',
    'Quranic',
    FontAwesomeIcons.bookQuran,
    Color(0xFF2E7D32),
  ),
  _DuaCategory(
    'أدعية الأنبياء',
    'Prophets',
    FontAwesomeIcons.personPraying,
    Color(0xFF795548),
  ),
  _DuaCategory(
    'أدعية المتوفى',
    'Deceased',
    FontAwesomeIcons.dove,
    Color(0xFF546E7A),
  ),
  _DuaCategory(
    'أدعية الأبناء',
    'Children',
    FontAwesomeIcons.children,
    Color(0xFFEF6C00),
  ),
  _DuaCategory(
    'أدعية الوالدين',
    'Parents',
    FontAwesomeIcons.peopleRoof,
    Color(0xFF00838F),
  ),
  _DuaCategory(
    'أدعية الرزق',
    'Provision',
    FontAwesomeIcons.sackDollar,
    Color(0xFFB8860B),
  ),
  _DuaCategory(
    'أدعية الهم والحزن',
    'Worry',
    FontAwesomeIcons.cloudSun,
    Color(0xFF5C6BC0),
  ),
  _DuaCategory(
    'أدعية الكرب',
    'Distress',
    FontAwesomeIcons.handHoldingHeart,
    Color(0xFFC62828),
  ),
  _DuaCategory(
    'أدعية الاستخارة',
    'Istikhara',
    FontAwesomeIcons.compass,
    Color(0xFF7B1FA2),
  ),
  _DuaCategory(
    'أدعية المريض',
    'The Sick',
    FontAwesomeIcons.heartPulse,
    Color(0xFFD81B60),
  ),
  _DuaCategory(
    'أدعية السفر',
    'Travel',
    FontAwesomeIcons.planeDeparture,
    Color(0xFF0288D1),
  ),
  _DuaCategory(
    'أدعية الاستغفار',
    'Forgiveness',
    FontAwesomeIcons.handsPraying,
    Color(0xFF388E3C),
  ),
  _DuaCategory(
    'أدعية الزوجين',
    'Spouses',
    FontAwesomeIcons.peopleArrowsLeftRight,
    Color(0xFFAD1457),
  ),
  _DuaCategory(
    'أدعية المطر',
    'Rain',
    FontAwesomeIcons.cloudShowersHeavy,
    Color(0xFF1565C0),
  ),
  _DuaCategory(
    'أدعية طلب العلم',
    'Knowledge',
    FontAwesomeIcons.lightbulb,
    Color(0xFF5E35B1),
  ),
  _DuaCategory(
    'أدعية المنزل والمسجد',
    'Home & Mosque',
    FontAwesomeIcons.mosque,
    Color(0xFF4E342E),
  ),
  _DuaCategory(
    'أدعية الطعام',
    'Food',
    FontAwesomeIcons.bowlFood,
    Color(0xFFE65100),
  ),
  _DuaCategory(
    'أدعية الحفظ',
    'Protection',
    FontAwesomeIcons.shieldHeart,
    Color(0xFF37474F),
  ),
];


class DuasPage extends StatefulWidget {
  const DuasPage({super.key});

  @override
  State<DuasPage> createState() => _DuasPageState();
}

class _DuasPageState extends State<DuasPage> {
  late final bool isEnglish;
  Future<Map<String, List<Dua>>>? _duas;

  @override
  void initState() {
    super.initState();
    isEnglish = Globals.languageState ?? false;
    _duas = DuaService.loadDuas();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle.light.copyWith(statusBarColor: primaryColor),
    );
  }

  @override
  void dispose() {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        foregroundColor: primaryColor,
        surfaceTintColor: primaryColor,
        backgroundColor: primaryColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 70,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          children: [
            Text(
              isEnglish ? 'Duas' : 'الأدعية',
              style: GoogleFonts.getFont(
                isEnglish ? 'Roboto' : 'Tajawal',
                fontSize: screenWidth * 0.055,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5,),
            Text(
              isEnglish
                  ? 'Supplications & Remembrances'
                  : 'دعاء وذكر',
              style: GoogleFonts.getFont(
                isEnglish ? 'Roboto' : 'Tajawal',
                fontSize: 11,
                color: Colors.white.withOpacity(0.75),
              ),
            ),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/background.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: FutureBuilder<Map<String, List<Dua>>>(
          future: _duas,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: primaryColor),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Message(
                text: isEnglish ? 'Error loading duas' : 'خطأ في تحميل الأدعية',
              );
            }

            final data = snapshot.data!;
            return _CategoryGrid(data: data, isEnglish: isEnglish);
          },
        ),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  final Map<String, List<Dua>> data;
  final bool isEnglish;

  const _CategoryGrid({required this.data, required this.isEnglish});

  @override
  Widget build(BuildContext context) {
    final visible = _categories
        .where((c) => (data[c.arabic]?.length ?? 0) > 0)
        .toList();

    return CustomScrollView(
      slivers: [

        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.0,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final category = visible[index];
                return _CategoryTile(
                  category: category,
                  duas: data[category.arabic] ?? const [],
                  isEnglish: isEnglish,
                )
                    .animate(delay: Duration(milliseconds: 45 * index))
                    .fadeIn(duration: 400.ms)
                    .slideY(
                      begin: 0.15,
                      end: 0,
                      duration: 400.ms,
                      curve: Curves.easeOut,
                    );
              },
              childCount: visible.length,
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final _DuaCategory category;
  final List<Dua> duas;
  final bool isEnglish;

  const _CategoryTile({
    required this.category,
    required this.duas,
    required this.isEnglish,
  });

  @override
  Widget build(BuildContext context) {
    final font = isEnglish ? 'Roboto' : 'Tajawal';
    final screenWidth = MediaQuery.of(context).size.width;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        splashColor: primaryColor.withOpacity(0.2),
        highlightColor: primaryColor.withOpacity(0.1),
        onTap: () {
          Navigator.push(
            context,
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  _DuaCategoryPage(category: category, duas: duas),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                return FadeTransition(opacity: animation, child: child);
              },
              transitionDuration: const Duration(milliseconds: 300),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8F5EF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: primaryColor.withOpacity(0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
                spreadRadius: 1,
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(screenWidth * 0.03),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FaIcon(
                  category.icon,
                  size: screenWidth * 0.09,
                  color: primaryColor,
                ),
                SizedBox(height: screenWidth * 0.03),
                Flexible(
                  child: Text(
                    isEnglish ? category.english : category.arabic,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.getFont(
                      font,
                      fontSize: _calculateFontSize(
                        isEnglish ? category.english : category.arabic,
                        screenWidth,
                      ),
                      fontWeight: FontWeight.bold,
                      color: textColor,
                      height: 1.25,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isEnglish
                      ? '${duas.length} duas'
                      : '${duas.length} أدعية',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.getFont(
                    font,
                    fontSize: 10,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _calculateFontSize(String text, double screenWidth) {
    final baseSize = screenWidth * 0.038;
    final lengthFactor = text.length > 14 ? 0.85 : 1.0;
    return baseSize * lengthFactor;
  }
}

class _DuaCategoryPage extends StatelessWidget {
  final _DuaCategory category;
  final List<Dua> duas;

  const _DuaCategoryPage({
    required this.category,
    required this.duas,
  });

  @override
  Widget build(BuildContext context) {
    final isEnglish = Globals.languageState ?? false;
    final font = isEnglish ? 'Roboto' : 'Tajawal';

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          color: Colors.white,
          onPressed: () => Navigator.pop(context),
        ),
        foregroundColor: primaryColor,
        surfaceTintColor: primaryColor,
        backgroundColor: primaryColor,
        elevation: 0,
        centerTitle: true,
        title: Text(
          isEnglish ? category.english : category.arabic,
          style: GoogleFonts.getFont(
            font,
            fontSize: 18,
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/background.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: duas.isEmpty
                  ? Message(
                      text:
                          isEnglish ? 'No duas available' : 'لا توجد أدعية',
                    )
                  : _DuaList(duas: duas),
            ),
          ],
        ),
      ),
    );
  }
}

class _DuaList extends StatelessWidget {
  final List<Dua> duas;

  const _DuaList({required this.duas});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: duas.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, index) => _DuaCard(dua: duas[index])
    );
  }
}

class _DuaCard extends StatelessWidget {
  final Dua dua;

  const _DuaCard({required this.dua});

  @override
  Widget build(BuildContext context) {
    final isEnglish = Globals.languageState ?? false;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
              Text(
                dua.content,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.getFont(
                  'Tajawal',
                  fontSize: 21,
                  height: 2.0,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
              if (dua.description.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  dua.description,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.getFont(
                    'Tajawal',
                    fontSize: 14,
                    height: 1.7,
                    color: textColor.withOpacity(0.75),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Divider(color: accentColor.withOpacity(0.5)),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: accentColor,
                    ),
                  ),
                  Expanded(
                    child: Divider(color: accentColor.withOpacity(0.5)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (dua.reference.isNotEmpty)
                    Flexible(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              dua.reference,
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.getFont(
                                'Tajawal',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: primaryColor,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          )
      );
  }
}
