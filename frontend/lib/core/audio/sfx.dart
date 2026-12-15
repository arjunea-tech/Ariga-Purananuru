import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Success and error sounds, ported from the Angular `AudioService`.
///
/// The Ionic app ships no MP3s, so it always uses its Web Audio fallback:
/// a C-E-G triangle arpeggio for success and a G3-D3 sawtooth drop for errors.
/// The same tones are rendered here into WAV bytes once and replayed.
class Sfx {
  Sfx._();

  static final _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
  static Uint8List? _success;
  static Uint8List? _error;

  static const _rate = 22050;

  static Future<void> success() => _play(_success ??= _render(const [523.25, 659.25, 783.99], 0.08, 0.3, 0.35, _triangle));

  static Future<void> error() => _play(_error ??= _render(const [196.00, 146.83], 0.1, 0.25, 0.3, _saw));

  static Future<void> _play(Uint8List bytes) async {
    try {
      await _player.stop();
      await _player.play(BytesSource(bytes, mimeType: 'audio/wav'), volume: 0.5);
    } catch (_) {
      // Sound is decoration only.
    }
  }

  static double _triangle(double phase) => 1 - 4 * ((phase - 0.25) % 1 - 0.5).abs();
  static double _saw(double phase) => 2 * (phase % 1) - 1;

  /// Each note starts [stagger] seconds after the previous one, ramps to [peak]
  /// in 20 ms, then decays exponentially to silence over [length] seconds.
  static Uint8List _render(List<double> notes, double stagger, double length, double peak, double Function(double) wave) {
    final total = ((stagger * (notes.length - 1) + length) * _rate).ceil();
    final samples = Float64List(total);
    for (var n = 0; n < notes.length; n++) {
      final start = (n * stagger * _rate).round();
      final count = (length * _rate).round();
      for (var i = 0; i < count && start + i < total; i++) {
        final t = i / _rate;
        final env = t < 0.02 ? peak * t / 0.02 : peak * math.pow(0.001 / peak, (t - 0.02) / (length - 0.02));
        samples[start + i] += wave(notes[n] * t) * env;
      }
    }
    return _wav(samples);
  }

  static Uint8List _wav(Float64List samples) {
    final data = ByteData(44 + samples.length * 2);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    data.setUint32(4, 36 + samples.length * 2, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, _rate, Endian.little);
    data.setUint32(28, _rate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    data.setUint32(40, samples.length * 2, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      data.setInt16(44 + i * 2, (samples[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    }
    return data.buffer.asUint8List();
  }
}
