import 'dart:io';
import 'dart:typed_data';

import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the header of a WAV file says is in it.
class _Wav {
  _Wav(Uint8List bytes)
    : _data = ByteData.sublistView(bytes),
      length = bytes.length;

  final ByteData _data;
  final int length;

  String _tag(int at) {
    return String.fromCharCodes([
      for (var i = 0; i < 4; i++) _data.getUint8(at + i),
    ]);
  }

  String get riff => _tag(0);
  String get wave => _tag(8);
  String get formatChunk => _tag(12);

  /// 1 is plain, uncompressed PCM.
  int get encoding => _data.getUint16(20, Endian.little);
  int get channels => _data.getUint16(22, Endian.little);
  int get sampleRate => _data.getUint32(24, Endian.little);
  int get bitsPerSample => _data.getUint16(34, Endian.little);
  String get dataChunk => _tag(36);
  int get dataBytes => _data.getUint32(40, Endian.little);

  double get seconds => dataBytes / (sampleRate * channels * bitsPerSample / 8);
}

/// The tests run from the app's directory, where the assets are.
void main() {
  const folder = 'assets/audio';
  final files = [for (final sfx in Sfx.values) sfx.file, ambienceFile];

  test('the app is built with the audio folder in it', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();

    expect(pubspec.map((line) => line.trim()), contains('- $folder/'));
  });

  test('every sound has a file of its own', () {
    expect(files.toSet(), hasLength(files.length));
    for (final file in files) {
      expect(File('$folder/$file').existsSync(), isTrue, reason: file);
    }
  });

  test('every file in the folder is a sound the game plays', () {
    final present = [
      for (final entry in Directory(folder).listSync())
        entry.uri.pathSegments.last,
    ];

    expect(present.toSet(), files.toSet());
  });

  for (final file in files) {
    test('$file is a 16-bit mono PCM WAV', () {
      final wav = _Wav(File('$folder/$file').readAsBytesSync());

      expect(wav.riff, 'RIFF');
      expect(wav.wave, 'WAVE');
      expect(wav.formatChunk, 'fmt ');
      expect(wav.encoding, 1, reason: 'not uncompressed PCM');
      expect(wav.channels, 1);
      expect(wav.bitsPerSample, 16);
      expect(wav.sampleRate, 22050);
      // And it holds the sound its header says it does, and some sound.
      expect(wav.dataChunk, 'data');
      expect(wav.dataBytes, wav.length - 44);
      expect(wav.dataBytes, greaterThan(0));
      expect(wav.dataBytes.isEven, isTrue);
    });
  }

  test('no effect is long enough to be taken for music, and the ambience '
      'is short enough for a low-latency player to hold whole', () {
    double secondsOf(String file) {
      return _Wav(File('$folder/$file').readAsBytesSync()).seconds;
    }

    for (final sfx in Sfx.values) {
      expect(secondsOf(sfx.file), lessThan(2), reason: sfx.file);
    }
    // Android's SoundPool keeps a sound decoded in memory, and only about
    // a megabyte of it.
    final ambience = _Wav(File('$folder/$ambienceFile').readAsBytesSync());
    expect(ambience.seconds, closeTo(6, 0.01));
    expect(ambience.dataBytes, lessThan(1000000));
  });

  test('every sound has at least one voice, and a gap that is not '
      'negative', () {
    for (final sfx in Sfx.values) {
      expect(sfx.voices, greaterThanOrEqualTo(1), reason: sfx.name);
      expect(sfx.gap, greaterThanOrEqualTo(0), reason: sfx.name);
    }
    // All of them and the ambience at once are within what one SoundPool
    // plays together, which is 32.
    final voices = Sfx.values.fold<int>(1, (sum, sfx) => sum + sfx.voices);
    expect(voices, lessThanOrEqualTo(32));
  });
}
