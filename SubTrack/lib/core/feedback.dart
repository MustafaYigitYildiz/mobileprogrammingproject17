import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Short UI sounds + haptics. Sounds use the "sonification" audio stream, so
/// they are quiet, never interrupt the user's music, and follow the phone's
/// system-sound volume.
class Sfx {
  Sfx._();

  static final Map<String, AudioPlayer> _players = {};
  static bool enabled = true;

  static const _files = ['tap', 'toggle', 'success', 'delete', 'pop'];

  static Future<void> init() async {
    final ctx = AudioContext(
      android: const AudioContextAndroid(
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.assistanceSonification,
        audioFocus: AndroidAudioFocus.none,
      ),
    );
    for (final f in _files) {
      try {
        final p = AudioPlayer(playerId: 'sfx_$f');
        await p.setAudioContext(ctx);
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setSource(AssetSource('sounds/$f.wav'));
        _players[f] = p;
      } catch (_) {
        // Sound is optional: never let it break the app.
      }
    }
  }

  static void _play(String name, double volume) {
    if (!enabled) return;
    final p = _players[name];
    if (p == null) return;
    p.stop().then((_) => p.play(AssetSource('sounds/$name.wav'), volume: volume)).catchError((_) {});
  }

  /// Buttons, cards, chips.
  static void tap() {
    HapticFeedback.selectionClick();
    _play('tap', 0.35);
  }

  /// Switches and the List / Categories toggle.
  static void toggle() {
    HapticFeedback.lightImpact();
    _play('toggle', 0.4);
  }

  /// Saved, scan finished, Gmail connected.
  static void success() {
    HapticFeedback.mediumImpact();
    _play('success', 0.5);
  }

  /// Mark as cancelled, delete data, sign out.
  static void destructive() {
    HapticFeedback.heavyImpact();
    _play('delete', 0.45);
  }

  /// Opening a new screen.
  static void pop() {
    _play('pop', 0.25);
  }
}
