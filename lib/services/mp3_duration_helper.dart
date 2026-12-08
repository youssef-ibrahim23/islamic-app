import 'dart:io';
import 'dart:typed_data';

/// Lightweight pure-Dart MP3 duration parser supporting ID3v2/ID3v1 tags,
/// CBR frame walking, and VBR Xing/Info headers.
class Mp3DurationHelper {
  static const List<int> _mpeg1SampleRates = [44100, 48000, 32000];
  static const List<int> _mpeg2SampleRates = [22050, 24000, 16000];
  static const List<int> _mpeg25SampleRates = [11025, 12000, 8000];

  static const List<int> _mpeg1L1Bitrates = [
    0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448, 0
  ];
  static const List<int> _mpeg1L2Bitrates = [
    0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384, 0
  ];
  static const List<int> _mpeg1L3Bitrates = [
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0
  ];
  static const List<int> _mpeg2L1Bitrates = [
    0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256, 0
  ];
  static const List<int> _mpeg2L2L3Bitrates = [
    0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0
  ];

  static Future<Duration> measureFile(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      return measureBytes(bytes);
    } catch (_) {
      return Duration.zero;
    }
  }

  static Duration measureBytes(Uint8List bytes) {
    if (bytes.length < 4) return Duration.zero;

    int pos = 0;
    // Skip ID3v2 header if present
    if (bytes.length >= 10 &&
        bytes[0] == 0x49 &&
        bytes[1] == 0x44 &&
        bytes[2] == 0x33) {
      final tagSize = ((bytes[6] & 0x7F) << 21) |
          ((bytes[7] & 0x7F) << 14) |
          ((bytes[8] & 0x7F) << 7) |
          (bytes[9] & 0x7F);
      final hasFooter = (bytes[5] & 0x10) != 0;
      pos = 10 + tagSize + (hasFooter ? 10 : 0);
    }

    int end = bytes.length;
    // Skip ID3v1 tag at EOF if present
    if (end >= 128 &&
        bytes[end - 128] == 0x54 &&
        bytes[end - 127] == 0x41 &&
        bytes[end - 126] == 0x47) {
      end -= 128;
    }

    double totalMs = 0.0;
    int frameCount = 0;

    while (pos + 4 <= end) {
      if (bytes[pos] != 0xFF || (bytes[pos + 1] & 0xE0) != 0xE0) {
        pos++;
        continue;
      }

      final header = _parseFrameHeader(bytes, pos);
      if (header == null || pos + header.frameLength > end) {
        pos++;
        continue;
      }

      // Check for Xing/Info VBR header in the very first frame
      if (frameCount == 0 && header.layerBits == 1) {
        final channelMode = (bytes[pos + 3] >> 6) & 0x03;
        final sideInfoSize = header.versionBits == 3
            ? (channelMode == 3 ? 17 : 32)
            : (channelMode == 3 ? 9 : 17);
        final xingPos = pos + 4 + sideInfoSize;
        if (xingPos + 12 <= end) {
          final isXing = bytes[xingPos] == 0x58 &&
              bytes[xingPos + 1] == 0x69 &&
              bytes[xingPos + 2] == 0x6E &&
              bytes[xingPos + 3] == 0x67;
          final isInfo = bytes[xingPos] == 0x49 &&
              bytes[xingPos + 1] == 0x6E &&
              bytes[xingPos + 2] == 0x66 &&
              bytes[xingPos + 3] == 0x6F;
          if (isXing || isInfo) {
            final flags = (bytes[xingPos + 4] << 24) |
                (bytes[xingPos + 5] << 16) |
                (bytes[xingPos + 6] << 8) |
                bytes[xingPos + 7];
            if ((flags & 0x01) != 0) {
              final vbrFrames = (bytes[xingPos + 8] << 24) |
                  (bytes[xingPos + 9] << 16) |
                  (bytes[xingPos + 10] << 8) |
                  bytes[xingPos + 11];
              if (vbrFrames > 0) {
                final ms = (vbrFrames * header.samplesPerFrame * 1000.0) /
                    header.sampleRate;
                return Duration(milliseconds: ms.round());
              }
            }
          }
        }
      }

      totalMs += (header.samplesPerFrame * 1000.0) / header.sampleRate;
      frameCount++;
      pos += header.frameLength;
    }

    if (totalMs <= 0) return Duration.zero;
    return Duration(milliseconds: totalMs.round());
  }

  static _Mp3FrameHeader? _parseFrameHeader(Uint8List bytes, int pos) {
    final b1 = bytes[pos + 1];
    final b2 = bytes[pos + 2];

    final versionBits = (b1 >> 3) & 0x03; // 0=2.5, 1=reserved, 2=2, 3=1
    final layerBits = (b1 >> 1) & 0x03; // 0=reserved, 1=III, 2=II, 3=I
    final bitrateIndex = (b2 >> 4) & 0x0F;
    final sampleRateIndex = (b2 >> 2) & 0x03;
    final padding = (b2 >> 1) & 0x01;

    if (versionBits == 1 ||
        layerBits == 0 ||
        bitrateIndex == 0 ||
        bitrateIndex == 15 ||
        sampleRateIndex == 3) {
      return null;
    }

    final int sampleRate;
    switch (versionBits) {
      case 3:
        sampleRate = _mpeg1SampleRates[sampleRateIndex];
        break;
      case 2:
        sampleRate = _mpeg2SampleRates[sampleRateIndex];
        break;
      default:
        sampleRate = _mpeg25SampleRates[sampleRateIndex];
        break;
    }

    final int bitrateKbps;
    if (versionBits == 3) {
      if (layerBits == 3) {
        bitrateKbps = _mpeg1L1Bitrates[bitrateIndex];
      } else if (layerBits == 2) {
        bitrateKbps = _mpeg1L2Bitrates[bitrateIndex];
      } else {
        bitrateKbps = _mpeg1L3Bitrates[bitrateIndex];
      }
    } else {
      if (layerBits == 3) {
        bitrateKbps = _mpeg2L1Bitrates[bitrateIndex];
      } else {
        bitrateKbps = _mpeg2L2L3Bitrates[bitrateIndex];
      }
    }

    if (bitrateKbps == 0) return null;
    final bitrateBps = bitrateKbps * 1000;

    final int samplesPerFrame;
    final int frameLength;
    if (layerBits == 3) {
      samplesPerFrame = 384;
      frameLength = ((12 * bitrateBps ~/ sampleRate) + padding) * 4;
    } else if (layerBits == 2) {
      samplesPerFrame = 1152;
      frameLength = (144 * bitrateBps ~/ sampleRate) + padding;
    } else {
      samplesPerFrame = versionBits == 3 ? 1152 : 576;
      final coeff = versionBits == 3 ? 144 : 72;
      frameLength = (coeff * bitrateBps ~/ sampleRate) + padding;
    }

    if (frameLength < 4) return null;
    return _Mp3FrameHeader(
      versionBits: versionBits,
      layerBits: layerBits,
      sampleRate: sampleRate,
      samplesPerFrame: samplesPerFrame,
      frameLength: frameLength,
    );
  }
}

class _Mp3FrameHeader {
  final int versionBits;
  final int layerBits;
  final int sampleRate;
  final int samplesPerFrame;
  final int frameLength;

  const _Mp3FrameHeader({
    required this.versionBits,
    required this.layerBits,
    required this.sampleRate,
    required this.samplesPerFrame,
    required this.frameLength,
  });
}
