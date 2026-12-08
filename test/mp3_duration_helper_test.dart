import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/services/mp3_duration_helper.dart';

void main() {
  group('Mp3DurationHelper', () {
    test('measures CBR MPEG1 Layer III frames after ID3v2 header', () {
      // ID3v2.3 header of size 10 bytes (total 20 bytes)
      final id3 = <int>[
        0x49, 0x44, 0x33, // "ID3"
        0x03, 0x00, 0x00, // version + flags
        0x00, 0x00, 0x00, 0x0A, // synchsafe size = 10
        ...List.filled(10, 0),
      ];

      // MPEG1 Layer III, 128 kbps, 44100 Hz, no padding -> 417 bytes/frame
      const frameLen = 417;
      const frameCount = 100;
      final builder = BytesBuilder()..add(id3);

      for (int i = 0; i < frameCount; i++) {
        final frame = Uint8List(frameLen);
        frame[0] = 0xFF;
        frame[1] = 0xFB;
        frame[2] = 0x90;
        frame[3] = 0x00;
        builder.add(frame);
      }

      final duration = Mp3DurationHelper.measureBytes(builder.toBytes());
      // 100 * 1152 / 44100 * 1000 = 2612.24 ms
      expect(duration.inMilliseconds, 2612);
    });

    test('measures VBR Xing header frame count', () {
      const frameLen = 417;
      final frame = Uint8List(frameLen);
      frame[0] = 0xFF;
      frame[1] = 0xFB;
      frame[2] = 0x90;
      frame[3] = 0x00; // Stereo -> sideInfo = 32 bytes -> Xing at offset 36
      frame[36] = 0x58; // 'X'
      frame[37] = 0x69; // 'i'
      frame[38] = 0x6E; // 'n'
      frame[39] = 0x67; // 'g'
      frame[43] = 0x01; // flags: frames present
      // 1000 frames = 0x000003E8
      frame[46] = 0x03;
      frame[47] = 0xE8;

      final duration = Mp3DurationHelper.measureBytes(frame);
      // 1000 * 1152 / 44100 * 1000 = 26122.45 ms
      expect(duration.inMilliseconds, 26122);
    });
  });
}
