import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../repositories/repositories.dart';
import 'device_services.dart';

/// Result of a push-to-talk question: either the phone recognised the text
/// itself (free, on-device) or we have an audio file for server transcription.
class VoiceResult {
  const VoiceResult({this.text, this.audioPath});
  final String? text;
  final String? audioPath;
  bool get isEmpty => (text == null || text!.trim().isEmpty) && audioPath == null;
}

abstract class VoiceInput {
  /// Starts listening. Returns false if the microphone permission was denied.
  Future<bool> start({required String lang, void Function(String partial)? onPartial});
  Future<VoiceResult> stop();
  Future<void> cancel();
  Future<void> dispose();
}

/// Uses Android's built-in speech recogniser (supports Urdu `ur_PK` on most
/// phones, free). Falls back to recording audio for server transcription
/// when the phone has no recogniser for the language.
class DeviceVoiceInput implements VoiceInput {
  DeviceVoiceInput(this._fallbackRecorder);

  final SpeechToText _stt = SpeechToText();
  final VoiceRecorder _fallbackRecorder;
  bool _usingStt = false;
  String _text = '';

  Future<String?> _localeFor(String lang) async {
    final locales = await _stt.locales();
    final ids = locales.map((l) => l.localeId).toList();
    String? pick(List<String> prefs) {
      for (final p in prefs) {
        final hit = ids.where((i) => i.toLowerCase().replaceAll('-', '_').startsWith(p)).toList();
        if (hit.isNotEmpty) return hit.first;
      }
      return null;
    }
    return lang == 'ur' ? pick(['ur_pk', 'ur']) : pick(['en_pk', 'en_in', 'en_us', 'en']);
  }

  @override
  Future<bool> start({required String lang, void Function(String partial)? onPartial}) async {
    _text = '';
    _usingStt = false;
    try {
      final ok = await _stt.initialize();
      final locale = ok ? await _localeFor(lang) : null;
      if (ok && locale != null) {
        _usingStt = true;
        await _stt.listen(
          listenOptions: SpeechListenOptions(
            localeId: locale,
            listenFor: const Duration(seconds: 60),
            pauseFor: const Duration(seconds: 6),
            partialResults: true,
            cancelOnError: true,
          ),
          onResult: (r) {
            _text = r.recognizedWords;
            onPartial?.call(_text);
          },
        );
        return true;
      }
      if (!ok && !_stt.isAvailable && !(await _stt.hasPermission)) {
        // Permission denied (initialize returns false without permission).
        return false;
      }
    } catch (_) {
      // fall back to recording below
    }
    return _fallbackRecorder.start();
  }

  @override
  Future<VoiceResult> stop() async {
    if (_usingStt) {
      await _stt.stop();
      // Give the recogniser a moment to deliver the final result.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return VoiceResult(text: _text.trim().isEmpty ? null : _text.trim());
    }
    return VoiceResult(audioPath: await _fallbackRecorder.stop());
  }

  @override
  Future<void> cancel() async {
    if (_usingStt) {
      await _stt.cancel();
    } else {
      await _fallbackRecorder.cancel();
    }
  }

  @override
  Future<void> dispose() => _fallbackRecorder.dispose();
}

/// Demo mode: wraps the fake recorder (the demo AI returns a sample transcript).
class FakeVoiceInput implements VoiceInput {
  final _rec = FakeVoiceRecorder();
  @override
  Future<bool> start({required String lang, void Function(String partial)? onPartial}) => _rec.start();
  @override
  Future<VoiceResult> stop() async => VoiceResult(audioPath: await _rec.stop());
  @override
  Future<void> cancel() => _rec.cancel();
  @override
  Future<void> dispose() => _rec.dispose();
}

/// Reads answers aloud with the phone's text-to-speech engine (free).
class PhoneSpeaker {
  final FlutterTts _tts = FlutterTts();
  Completer<void>? _done;

  /// Throws AppException('tts_lang_missing') if the phone has no voice for [lang].
  Future<void> speak(String text, {required String lang, required void Function(double) onProgress}) async {
    await stop();
    final locale = lang == 'ur' ? 'ur-PK' : 'en-US';
    final available = await _tts.isLanguageAvailable(locale);
    if (available != true && available != 1) {
      if (lang == 'ur' && (await _tts.isLanguageAvailable('ur')) == true) {
        await _tts.setLanguage('ur');
      } else {
        throw const AppException('tts_lang_missing');
      }
    } else {
      await _tts.setLanguage(locale);
    }
    await _tts.setSpeechRate(0.45);
    final done = _done = Completer<void>();
    _tts.setProgressHandler((full, start, end, word) {
      if (full.isNotEmpty) onProgress((end / full.length).clamp(0, 1).toDouble());
    });
    _tts.setCompletionHandler(() {
      if (!done.isCompleted) done.complete();
    });
    _tts.setCancelHandler(() {
      if (!done.isCompleted) done.complete();
    });
    _tts.setErrorHandler((_) {
      if (!done.isCompleted) done.complete();
    });
    await _tts.speak(text);
    return done.future;
  }

  Future<void> stop() async {
    await _tts.stop();
    if (_done != null && !_done!.isCompleted) _done!.complete();
  }
}
