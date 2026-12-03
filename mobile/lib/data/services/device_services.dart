import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/config/app_config.dart';
import '../catalog.dart';
import '../repositories/repositories.dart';

// ---------------------------------------------------------------------------
// Voice recording (push-to-talk). Mic permission is requested only when the
// user taps the microphone.
// ---------------------------------------------------------------------------
abstract class VoiceRecorder {
  /// Returns false if microphone permission was denied.
  Future<bool> start();

  /// Stops and returns the recorded file path (null if nothing recorded).
  Future<String?> stop();
  Future<void> cancel();
  Future<void> dispose();
}

class DeviceVoiceRecorder implements VoiceRecorder {
  final AudioRecorder _rec = AudioRecorder();

  @override
  Future<bool> start() async {
    if (!await _rec.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/aangan_q_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _rec.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, sampleRate: 16000, numChannels: 1, bitRate: 48000),
      path: path,
    );
    return true;
  }

  @override
  Future<String?> stop() => _rec.stop();

  @override
  Future<void> cancel() => _rec.cancel();

  @override
  Future<void> dispose() => _rec.dispose();
}

/// Demo recorder: no microphone; the demo AI returns a sample transcript.
class FakeVoiceRecorder implements VoiceRecorder {
  @override
  Future<bool> start() async => true;
  @override
  Future<String?> stop() async => 'demo-audio';
  @override
  Future<void> cancel() async {}
  @override
  Future<void> dispose() async {}
}

// ---------------------------------------------------------------------------
// Audio playback for spoken answers.
// ---------------------------------------------------------------------------
abstract class AnswerPlayer {
  /// Plays [path] (or simulates [estimated] duration when path is null).
  /// [onProgress] receives 0..1; completes when playback ends or is stopped.
  Future<void> play(String? path, {required Duration estimated, required void Function(double) onProgress});
  Future<void> stop();
  Future<void> dispose();
}

class DeviceAnswerPlayer implements AnswerPlayer {
  final AudioPlayer _player = AudioPlayer();
  Completer<void>? _done;
  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  Future<void> play(String? path, {required Duration estimated, required void Function(double) onProgress}) async {
    await stop();
    if (path == null) {
      return FakeAnswerPlayer().play(null, estimated: estimated, onProgress: onProgress);
    }
    final done = _done = Completer<void>();
    Duration total = estimated;
    _subs
      ..add(_player.onDurationChanged.listen((d) => total = d))
      ..add(_player.onPositionChanged.listen((p) {
        if (total.inMilliseconds > 0) onProgress((p.inMilliseconds / total.inMilliseconds).clamp(0, 1).toDouble());
      }))
      ..add(_player.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      }));
    await _player.play(DeviceFileSource(path));
    return done.future;
  }

  @override
  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _player.stop();
    if (_done != null && !_done!.isCompleted) _done!.complete();
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}

/// Simulated playback (demo mode): advances progress over the estimate.
class FakeAnswerPlayer implements AnswerPlayer {
  Timer? _timer;
  Completer<void>? _done;

  @override
  Future<void> play(String? path, {required Duration estimated, required void Function(double) onProgress}) {
    stop();
    final done = _done = Completer<void>();
    var elapsed = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      elapsed += 100;
      final p = elapsed / estimated.inMilliseconds;
      if (p >= 1) {
        t.cancel();
        if (!done.isCompleted) done.complete();
      } else {
        onProgress(p);
      }
    });
    return done.future;
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    if (_done != null && !_done!.isCompleted) _done!.complete();
  }

  @override
  Future<void> dispose() => stop();
}

// ---------------------------------------------------------------------------
// Push notifications (Firebase Cloud Messaging).
// ---------------------------------------------------------------------------
class PushService {
  PushService(this._register);

  /// Sends the device token to the backend.
  final Future<void> Function(String token) _register;
  bool _listening = false;

  bool get available => AppConfig.useFirebase;

  /// Registers this device's token. No permission prompt here.
  Future<void> registerDevice() async {
    if (!available) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _register(token);
      if (!_listening) {
        _listening = true;
        FirebaseMessaging.instance.onTokenRefresh.listen((t) => _register(t).catchError((_) {}));
      }
    } catch (_) {
      // Push is best-effort; the app works without it.
    }
  }

  /// Asks for notification permission (Android 13+). Call when the user
  /// creates a reminder or turns notifications on. Returns true if allowed.
  Future<bool> requestPermission() async {
    if (!available) return true;
    try {
      final s = await FirebaseMessaging.instance.requestPermission();
      await registerDevice();
      return s.authorizationStatus == AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }
}

// ---------------------------------------------------------------------------
// Location → nearest supported city. Permission only when the user taps
// "Allow location".
// ---------------------------------------------------------------------------
class LocationService {
  /// Returns the nearest supported city, or throws [AppException]
  /// ('location_denied' / 'location_off' / 'location_failed').
  Future<String> nearestCity() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw const AppException('location_off');
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw const AppException('location_denied');
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
      );
      return Catalog.nearestCity(pos.latitude, pos.longitude);
    } catch (_) {
      throw const AppException('location_failed');
    }
  }
}
