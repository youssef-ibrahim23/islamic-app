import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/widgets/app_them.dart';
import 'dart:io';

class QuranRadioPage extends StatefulWidget {
  const QuranRadioPage({super.key});

  @override
  State<QuranRadioPage> createState() => _QuranRadioPageState();
}

class _QuranRadioPageState extends State<QuranRadioPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  bool _isLoading = false;
  String _currentStation = 'Quran Radio';
  int _currentStationIndex = 0;

  // List of Quran radio stations
  final List<Map<String, String>> _radioStations = [
    {
      'name': 'Egypt Quran Radio',
      'nameAr': 'إذاعة القرآن الكريم من القاهرة',
      'url':
          'http://n13.radiojar.com/8s5u5tpdtwzuv?rj-ttl=5&rj-tok=AAABojZin4gANG2qI4RF4wazMQ',
    },
    {
      'name': 'Saudi Quran Radio',
      'nameAr': 'إذاعة القرآن الكريم من السعودية',
      'url':
          'https://live.kwikmotion.com/sbrksaquranradiolive/srpksaquranradio/playlist.m3u8',
    },
  ];

  @override
  void initState() {
    super.initState();
    _initAudioPlayer();
  }

  Future<void> _initAudioPlayer() async {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
          _isLoading = false; // Loading is handled manually
        });
      }
    });
  }

  Future<void> _playRadio() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final url = _radioStations[_currentStationIndex]['url'];
      await _audioPlayer.play(UrlSource(url!));

      // Set loading to false after play is called
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isPlaying = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error playing radio: $e')),
        );
      }
    }
  }

  Future<void> _pauseRadio() async {
    await _audioPlayer.pause();
  }

  Future<void> _stopRadio() async {
    await _audioPlayer.stop();
  }

  void _changeStation(int index) {
    setState(() {
      _currentStationIndex = index;
      _currentStation = _radioStations[index]['name']!;
    });
    if (_isPlaying) {
      _stopRadio();
      _playRadio();
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnglish = Globals.languageState ?? false;
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEnglish ? 'Quran Radio' : 'إذاعة القرآن الكريم',
          style: GoogleFonts.getFont(
            isEnglish ? 'Roboto' : 'Tajawal',
            fontSize: screenWidth * 0.055,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
        ),
        centerTitle: true,
      ),
      backgroundColor: backgroundColor,
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/background.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Radio Player UI
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                    child: Column(
                      children: [
                        SizedBox(height: screenHeight * 0.05),

                        // Radio Icon/Visual
                        _buildRadioVisual(screenHeight, screenWidth),

                        SizedBox(height: screenHeight * 0.04),

                        // Current Station Name
                        Text(
                          isEnglish
                              ? _radioStations[_currentStationIndex]['name']!
                              : _radioStations[_currentStationIndex]['nameAr']!,
                          style: GoogleFonts.getFont(
                            isEnglish ? 'Roboto' : 'Tajawal',
                            fontSize: screenWidth * 0.06,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: screenHeight * 0.05),

                        // Playback Controls
                        _buildPlaybackControls(screenWidth),

                        SizedBox(height: screenHeight * 0.06),

                        // Station List
                        _buildStationList(screenWidth, isEnglish),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRadioVisual(double screenHeight, double screenWidth) {
    return Container(
      width: screenWidth * 0.6,
      height: screenWidth * 0.6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primaryColor.withOpacity(0.8),
            primaryColor.withOpacity(0.4),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.3),
            blurRadius: 30,
            spreadRadius: 10,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Animated waves when playing
          if (_isPlaying) ...[
            _buildWave(screenWidth * 0.3, 1.0),
            _buildWave(screenWidth * 0.4, 0.7),
            _buildWave(screenWidth * 0.5, 0.4),
          ],
          // Radio Icon
          Icon(
            Icons.radio,
            size: screenWidth * 0.2,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  Widget _buildWave(double size, double opacity) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 1500),
      curve: Curves.easeInOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withOpacity(opacity),
          width: 2,
        ),
      ),
    );
  }

  Widget _buildPlaybackControls(double screenWidth) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Previous Station
        IconButton(
          icon: Icon(
            Icons.skip_previous,
            color: textColor,
            size: screenWidth * 0.08,
          ),
          onPressed: () {
            final newIndex =
                (_currentStationIndex - 1 + _radioStations.length) %
                    _radioStations.length;
            _changeStation(newIndex);
          },
        ),

        SizedBox(width: screenWidth * 0.08),

        // Play/Pause Button
        Container(
          width: screenWidth * 0.2,
          height: screenWidth * 0.2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [primaryColor, primaryColor.withOpacity(0.7)],
            ),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withOpacity(0.4),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: IconButton(
            icon: _isLoading
                ? SizedBox(
                    width: screenWidth * 0.06,
                    height: screenWidth * 0.06,
                    child: const CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Icon(
                    _isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: screenWidth * 0.08,
                  ),
            onPressed: () {
              if (_isLoading) return;
              if (_isPlaying) {
                _pauseRadio();
              } else {
                _playRadio();
              }
            },
          ),
        ),

        SizedBox(width: screenWidth * 0.08),

        // Next Station
        IconButton(
          icon: Icon(
            Icons.skip_next,
            color: textColor,
            size: screenWidth * 0.08,
          ),
          onPressed: () {
            final newIndex = (_currentStationIndex + 1) % _radioStations.length;
            _changeStation(newIndex);
          },
        ),
      ],
    );
  }

  Widget _buildStationList(double screenWidth, bool isEnglish) {
    final screenHeight = MediaQuery.of(context).size.height;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isEnglish ? 'Radio Stations' : 'محطات الإذاعة',
          style: GoogleFonts.getFont(
            isEnglish ? 'Roboto' : 'Tajawal',
            fontSize: screenWidth * 0.045,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        SizedBox(height: screenHeight * 0.02),
        ...List.generate(_radioStations.length, (index) {
          final station = _radioStations[index];
          final isSelected = index == _currentStationIndex;
          return _buildStationCard(
            station,
            isSelected,
            screenWidth,
            isEnglish,
            index,
          );
        }),
      ],
    );
  }

  Widget _buildStationCard(
    Map<String, String> station,
    bool isSelected,
    double screenWidth,
    bool isEnglish,
    int index,
  ) {
    return GestureDetector(
      onTap: () => _changeStation(index),
      child: Container(
        margin: EdgeInsets.only(bottom: screenWidth * 0.03),
        padding: EdgeInsets.all(screenWidth * 0.04),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor.withOpacity(0.3)
              : cardColor.withOpacity(0.8),
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
          border: Border.all(
            color: isSelected ? primaryColor : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: screenWidth * 0.12,
              height: screenWidth * 0.12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? primaryColor : textColor.withOpacity(0.3),
              ),
              child: Icon(
                Icons.radio,
                color: Colors.white,
                size: screenWidth * 0.05,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish ? station['name']! : station['nameAr']!,
                    style: GoogleFonts.getFont(
                      isEnglish ? 'Roboto' : 'Tajawal',
                      fontSize: screenWidth * 0.04,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.volume_up,
                color: primaryColor,
                size: screenWidth * 0.05,
              ),
          ],
        ),
      ),
    );
  }
}
