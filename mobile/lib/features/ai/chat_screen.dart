import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/animal.dart';
import '../../data/models/chat.dart';
import '../../data/providers.dart';
import '../../data/repositories/repositories.dart';
import '../../data/services/device_services.dart';
import '../../data/services/voice_services.dart';
import '../auth/session_controller.dart';
import '../home/weather_providers.dart';
import 'ai_providers.dart';

enum VoiceState { idle, recording, processing, error }

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.conversationId,
    this.animalId,
    this.startWithVoice = false,
  });

  final String? conversationId;
  final String? animalId;
  final bool startWithVoice;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  Conversation? _conversation;
  Animal? _animal;
  bool _loading = false;
  bool _sending = false;
  String? _sendError;
  String? _lastFailedText;
  String? _pendingImage;

  // Voice input
  VoiceState _voice = VoiceState.idle;
  bool _voicePanelOpen = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  // Audio (real device services in API mode, simulated in demo mode)
  late final VoiceInput _recorder;
  PhoneSpeaker? _speaker;
  String _partial = '';
  late final AnswerPlayer _player;
  String? _playingId;
  double _playProgress = 0;

  @override
  void initState() {
    super.initState();
    _recorder = ref.read(voiceInputFactoryProvider)();
    _speaker = ref.read(phoneSpeakerProvider);
    _player = ref.read(answerPlayerFactoryProvider)();
    _init();
  }

  Future<void> _init() async {
    setState(() => _loading = true);
    final ai = ref.read(aiRepositoryProvider);
    final animalId = widget.animalId;
    if (widget.conversationId != null) {
      _conversation = await ai.conversation(widget.conversationId!);
    }
    final linkedAnimal = animalId ?? _conversation?.animalId;
    if (linkedAnimal != null) {
      _animal = await ref.read(animalRepositoryProvider).get(linkedAnimal);
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (widget.startWithVoice) _voicePanelOpen = true;
    });
    _scrollToEnd();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _recorder.dispose();
    _player.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 200,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  AiContext _context() {
    final session = ref.read(sessionProvider);
    return AiContext(
      lang: session.languageCode,
      city: session.user?.city,
      animalSummary: _animal?.aiSummary,
      weather: ref.read(myWeatherProvider).valueOrNull,
    );
  }

  Future<void> _send(String text, {bool viaVoice = false}) async {
    final trimmed = text.trim();
    if ((trimmed.isEmpty && _pendingImage == null) || _sending) return;
    final image = _pendingImage;
    final question = trimmed.isEmpty ? context.tr('image_question_default') : trimmed;
    setState(() {
      _sending = true;
      _sendError = null;
      _pendingImage = null;
      _input.clear();
    });
    _scrollToEnd();
    try {
      final ai = ref.read(aiRepositoryProvider);
      final conv = _conversation ?? await ai.create(animalId: _animal?.id);
      final updated = await ai.send(conv.id,
          text: question, context: _context(), imagePath: image, viaVoice: viaVoice);
      if (!mounted) return;
      setState(() {
        _conversation = updated;
        _sending = false;
        _lastFailedText = null;
      });
      ref.invalidate(conversationsProvider);
      _scrollToEnd();
      if (viaVoice && ref.read(autoSpeakProvider)) {
        _play(updated.messages.last);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sendError = e is AppException && e.code != 'server_error' && e.code != 'bad_response'
            ? context.trError(e)
            : context.tr('err_ai_unavailable');
        _lastFailedText = question;
        _pendingImage = image;
      });
    }
  }

  // ---- Voice (push-to-talk) ----
  // The microphone permission is requested here, on first tap, never at startup.

  Future<void> _startRecording() async {
    _stopPlayback();
    _partial = '';
    final allowed = await _recorder.start(
      lang: ref.read(langProvider),
      onPartial: (t) {
        if (mounted) setState(() => _partial = t);
      },
    );
    if (!mounted) return;
    if (!allowed) {
      setState(() {
        _voice = VoiceState.idle;
        _voicePanelOpen = false;
      });
      showSnack(context, context.tr('err_mic_denied'), error: true);
      return;
    }
    setState(() {
      _voice = VoiceState.recording;
      _recordSeconds = 0;
    });
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _recordSeconds++);
      if (_recordSeconds >= 60) _stopRecording(); // hard limit
    });
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    if (_recordSeconds < 1) {
      await _recorder.cancel();
      if (!mounted) return;
      setState(() => _voice = VoiceState.idle);
      showSnack(context, context.tr('hold_longer'));
      return;
    }
    setState(() => _voice = VoiceState.processing);
    try {
      final result = await _recorder.stop();
      if (result.isEmpty) throw const AppException('no_speech');
      // Phone recogniser text (free) or server transcription of the recording.
      final transcript = result.text ??
          await ref.read(aiRepositoryProvider).transcribe(result.audioPath!, lang: ref.read(langProvider));
      if (!mounted) return;
      setState(() {
        _voice = VoiceState.idle;
        _voicePanelOpen = false;
      });
      await _send(transcript, viaVoice: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _voice = VoiceState.error);
      if (e is AppException && (e.code == 'voice_unavailable' || e.code == 'no_speech' || e.code == 'network')) {
        showSnack(context, context.trError(e), error: true);
      }
    }
  }

  void _cancelRecording() {
    _recordTimer?.cancel();
    _recorder.cancel();
    setState(() => _voice = VoiceState.idle);
  }

  // ---- Playback of spoken answers ----

  Future<void> _play(ChatMessage m) async {
    _stopPlayback();
    setState(() {
      _playingId = m.id;
      _playProgress = 0;
    });
    final lang = ref.read(langProvider);
    final speaker = _speaker;
    if (speaker != null) {
      // Free on-device voice first.
      try {
        await speaker.speak(m.text, lang: lang, onProgress: (p) {
          if (mounted && _playingId == m.id) setState(() => _playProgress = p);
        });
        if (mounted && _playingId == m.id) _stopPlayback();
        return;
      } catch (_) {
        // No Urdu voice on this phone: try the server voice below.
      }
      if (!mounted || _playingId != m.id) return;
    }
    String? path;
    try {
      path = await ref.read(aiRepositoryProvider).synthesize(m.text, lang: lang);
    } catch (_) {
      if (mounted) {
        _stopPlayback();
        showSnack(context, context.tr('err_tts'), error: true);
      }
      return;
    }
    if (!mounted || _playingId != m.id) return;
    final estimated = Duration(milliseconds: (m.text.length * 55).clamp(3000, 20000));
    await _player.play(path, estimated: estimated, onProgress: (p) {
      if (mounted && _playingId == m.id) setState(() => _playProgress = p);
    });
    if (mounted && _playingId == m.id) _stopPlayback();
  }

  void _stopPlayback() {
    _player.stop();
    _speaker?.stop();
    if (_playingId != null && mounted) {
      setState(() {
        _playingId = null;
        _playProgress = 0;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
      if (f != null && mounted) setState(() => _pendingImage = f.path);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_photo_permission'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final autoSpeak = ref.watch(autoSpeakProvider);
    final messages = _conversation?.messages ?? const <ChatMessage>[];
    final lang = context.lang;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('ask_ai')),
        actions: [
          IconButton(
            tooltip: context.tr(autoSpeak ? 'voice_replies_on' : 'voice_replies_off'),
            icon: Icon(autoSpeak ? Icons.volume_up_outlined : Icons.volume_off_outlined),
            onPressed: () => ref.read(autoSpeakProvider.notifier).state = !autoSpeak,
          ),
          IconButton(
            tooltip: context.tr('ai_history'),
            icon: const Icon(Icons.history),
            onPressed: () => context.push(Routes.ai),
          ),
          IconButton(
            tooltip: context.tr('new_chat'),
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () => context.pushReplacement(Routes.newChat()),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    children: [
                      NoticeBanner(text: context.tr('ai_disclaimer'), icon: Icons.health_and_safety_outlined),
                      if (_animal != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              AnimalAvatar(
                                emoji: _animal!.category.emoji,
                                seed: _animal!.id,
                                photo: _animal!.photo,
                                size: 32,
                                emojiSize: 16,
                                radius: 16,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(context.trf('chat_about', {'name': _animal!.displayName(lang)}),
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                      if (messages.isEmpty && !_sending) _Suggestions(onTap: (q) => _send(q)),
                      for (final m in messages)
                        _Bubble(
                          message: m,
                          playing: _playingId == m.id,
                          progress: _playingId == m.id ? _playProgress : 0,
                          onPlay: () => _play(m),
                          onStop: _stopPlayback,
                        ),
                      if (_sending) const _TypingBubble(),
                      if (_sendError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: AppCard(
                            color: AppColors.errorBg,
                            borderColor: AppColors.errorBg,
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, color: AppColors.error),
                                const SizedBox(width: 8),
                                Expanded(child: Text(_sendError!, style: const TextStyle(color: AppColors.error))),
                                TextButton(
                                  onPressed: () => _send(_lastFailedText ?? ''),
                                  child: Text(context.tr('retry')),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_voicePanelOpen)
                  _VoicePanel(
                    state: _voice,
                    seconds: _recordSeconds,
                    partial: _partial,
                    onStart: _startRecording,
                    onStop: _stopRecording,
                    onCancel: _cancelRecording,
                    onClose: () {
                      _cancelRecording();
                      setState(() => _voicePanelOpen = false);
                    },
                  )
                else
                  _InputBar(
                    controller: _input,
                    sending: _sending,
                    pendingImage: _pendingImage,
                    onRemoveImage: () => setState(() => _pendingImage = null),
                    onAttach: _pickImage,
                    onSend: () => _send(_input.text),
                    onMic: () => setState(() => _voicePanelOpen = true),
                    onChanged: () => setState(() {}),
                  ),
              ],
            ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.onTap});
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final items = ['suggest_1', 'suggest_2', 'suggest_3', 'suggest_4'];
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          const ExcludeSemantics(child: Text('🌿', style: TextStyle(fontSize: 48))),
          const SizedBox(height: 8),
          Text(context.tr('ai_welcome'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final k in items)
                ActionChip(label: Text(context.tr(k)), onPressed: () => onTap(context.tr(k))),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.playing,
    required this.progress,
    required this.onPlay,
    required this.onStop,
  });

  final ChatMessage message;
  final bool playing;
  final double progress;
  final VoidCallback onPlay;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final mine = message.role == ChatRole.user;
    final maxW = MediaQuery.of(context).size.width * 0.82;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxW),
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine ? AppColors.forest : AppColors.white,
          border: mine ? null : Border.all(color: AppColors.border),
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(16),
            topEnd: const Radius.circular(16),
            bottomStart: Radius.circular(mine ? 16 : 4),
            bottomEnd: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.imagePath != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AnimalAvatar(emoji: '📷', seed: message.id, photo: message.imagePath, size: 180, radius: 10),
              ),
            if (message.urgent)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: NoticeBanner(text: context.tr('urgent_banner'), kind: NoticeKind.error, icon: Icons.local_hospital_outlined),
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.viaVoice)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6, top: 2),
                    child: Icon(Icons.mic, size: 16, color: mine ? AppColors.sage : AppColors.textMuted),
                  ),
                Flexible(
                  child: SelectableText(
                    message.text,
                    style: TextStyle(color: mine ? Colors.white : AppColors.charcoal, fontSize: 15.5, height: 1.5),
                  ),
                ),
              ],
            ),
            if (!mine) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: context.tr(playing ? 'stop' : 'listen'),
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(backgroundColor: AppColors.sage),
                    icon: Icon(playing ? Icons.stop : Icons.volume_up, color: AppColors.forest, size: 20),
                    onPressed: playing ? onStop : onPlay,
                  ),
                  const SizedBox(width: 8),
                  if (playing)
                    SizedBox(
                      width: 120,
                      child: LinearProgressIndicator(value: progress, minHeight: 4, backgroundColor: AppColors.border),
                    )
                  else
                    Text(context.tr('listen'), style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text(context.tr('thinking')),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.pendingImage,
    required this.onRemoveImage,
    required this.onAttach,
    required this.onSend,
    required this.onMic,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool sending;
  final String? pendingImage;
  final VoidCallback onRemoveImage;
  final VoidCallback onAttach;
  final VoidCallback onSend;
  final VoidCallback onMic;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.trim().isNotEmpty || pendingImage != null;
    return Material(
      color: AppColors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pendingImage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      AnimalAvatar(emoji: '📷', seed: pendingImage!, photo: pendingImage, size: 56, radius: 8),
                      const SizedBox(width: 8),
                      Expanded(child: Text(context.tr('image_attached'))),
                      IconButton(tooltip: context.tr('remove'), icon: const Icon(Icons.close), onPressed: onRemoveImage),
                    ],
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: context.tr('attach_photo'),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    onPressed: sending ? null : onAttach,
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                      onChanged: (_) => onChanged(),
                      decoration: InputDecoration(
                        hintText: context.tr('type_question'),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  hasText
                      ? IconButton.filled(
                          tooltip: context.tr('send'),
                          icon: const Icon(Icons.send),
                          onPressed: sending ? null : onSend,
                        )
                      : IconButton.filled(
                          tooltip: context.tr('ask_by_voice'),
                          icon: const Icon(Icons.mic),
                          onPressed: sending ? null : onMic,
                        ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoicePanel extends StatelessWidget {
  const _VoicePanel({
    required this.state,
    required this.seconds,
    this.partial = '',
    required this.onStart,
    required this.onStop,
    required this.onCancel,
    required this.onClose,
  });

  final VoiceState state;
  final int seconds;
  final String partial;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onCancel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final recording = state == VoiceState.recording;
    final processing = state == VoiceState.processing;
    final label = switch (state) {
      VoiceState.idle => context.tr('tap_to_speak'),
      VoiceState.recording => context.trf('listening', {'s': '0:${seconds.toString().padLeft(2, '0')}'}),
      VoiceState.processing => context.tr('understanding'),
      VoiceState.error => context.tr('err_voice'),
    };

    return Material(
      color: AppColors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(context.tr('voice_title'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  TextButton.icon(
                    onPressed: processing ? null : onClose,
                    icon: const Icon(Icons.keyboard_outlined),
                    label: Text(context.tr('type_instead')),
                  ),
                ],
              ),
              if (recording && partial.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(partial, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                ),
              const SizedBox(height: 8),
              Semantics(
                button: true,
                label: recording ? context.tr('stop_recording') : context.tr('start_recording'),
                child: GestureDetector(
                  onTap: processing ? null : (recording ? onStop : onStart),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: recording ? 104 : 92,
                    height: recording ? 104 : 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: state == VoiceState.error
                          ? AppColors.error
                          : recording
                              ? AppColors.error
                              : AppColors.forest,
                      boxShadow: recording
                          ? [BoxShadow(color: AppColors.error.withValues(alpha: 0.35), blurRadius: 24, spreadRadius: 6)]
                          : null,
                    ),
                    child: processing
                        ? const Padding(
                            padding: EdgeInsets.all(30),
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                          )
                        : Icon(
                            recording ? Icons.stop : (state == VoiceState.error ? Icons.refresh : Icons.mic),
                            color: Colors.white,
                            size: 44,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              if (recording)
                TextButton(onPressed: onCancel, child: Text(context.tr('cancel'))),
              if (AppConfig.useMocks) ...[
                const SizedBox(height: 8),
                NoticeBanner(text: context.tr('demo_voice')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
