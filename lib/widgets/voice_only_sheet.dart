import 'package:flutter/material.dart';

import '../services/voice_service.dart';
import '../theme/chative_theme.dart';

class VoiceOnlySheet extends StatefulWidget {
  final VoiceService voiceService;
  final bool isBusy;
  final String? lastAssistantMessage;
  final Future<void> Function(String query) onAskQuery;
  final Future<void> Function() onStartNewChat;

  const VoiceOnlySheet({
    super.key,
    required this.voiceService,
    required this.isBusy,
    required this.lastAssistantMessage,
    required this.onAskQuery,
    required this.onStartNewChat,
  });

  @override
  State<VoiceOnlySheet> createState() => _VoiceOnlySheetState();
}

class _VoiceOnlySheetState extends State<VoiceOnlySheet> {
  String _transcript = '';
  String _statusText = 'Tap the mic and speak';
  bool _handledFinal = false;

  @override
  void initState() {
    super.initState();
    widget.voiceService.onStateChanged = _refresh;
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.voiceService.onStateChanged = null;
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (widget.voiceService.isListening) {
      await widget.voiceService.stopListening();
      if (_transcript.trim().isNotEmpty && !_handledFinal) {
        _handledFinal = true;
        await _executeSpokenText(_transcript);
      }
      return;
    }

    _handledFinal = false;
    setState(() {
      _transcript = '';
      _statusText = 'Listening...';
    });

    final ok = await widget.voiceService.startListening(
      onResult: (words, isFinal) async {
        if (!mounted) return;
        setState(() => _transcript = words);
        if (isFinal && words.trim().isNotEmpty && !_handledFinal) {
          _handledFinal = true;
          await widget.voiceService.stopListening();
          await _executeSpokenText(words);
        }
      },
    );

    if (!ok && mounted) {
      setState(() => _statusText = 'Microphone permission unavailable');
    }
  }

  Future<void> _executeSpokenText(String spoken) async {
    final parsed = VoiceService.parseVoiceCommand(spoken);
    switch (parsed.type) {
      case VoiceCommandType.newChat:
        setState(() => _statusText = 'Starting a new chat...');
        await widget.onStartNewChat();
        await widget.voiceService.speak(
          'Started a new chat. What would you like to ask?',
        );
        if (mounted) {
          setState(() => _statusText = 'Ready for your next question');
        }
        break;

      case VoiceCommandType.readSlowly:
        final reply = widget.lastAssistantMessage?.trim() ?? '';
        if (reply.isEmpty) {
          await widget.voiceService.speak(
            'There is no previous answer to read yet.',
          );
        } else {
          setState(() => _statusText = 'Reading aloud slowly...');
          await widget.voiceService.speak(reply, slow: true);
        }
        break;

      case VoiceCommandType.stopSpeaking:
        await widget.voiceService.stopSpeaking();
        if (mounted) setState(() => _statusText = 'Stopped speaking');
        break;

      case VoiceCommandType.askQuery:
        setState(() => _statusText = 'Analyzing SAP Business One data...');
        await widget.onAskQuery(parsed.text);
        if (mounted) {
          setState(() => _statusText = 'Tap mic to ask another question');
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final listening = widget.voiceService.isListening;
    final speaking = widget.voiceService.isSpeaking;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      decoration: const BoxDecoration(
        color: ChativeColors.bgSidebar,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: ChativeColors.borderSubtle)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: ChativeColors.textMuted,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.graphic_eq, color: ChativeColors.accent, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'AI Voice Assistant',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ChativeColors.textPrimary,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: () {
                  widget.voiceService.stopListening();
                  widget.voiceService.stopSpeaking();
                  Navigator.of(context).pop();
                },
                icon: const Icon(
                  Icons.close,
                  color: ChativeColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.isBusy
                ? 'Fetching answer...'
                : speaking
                ? 'Speaking (Female Voice)...'
                : _statusText,
            style: const TextStyle(
              color: ChativeColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: widget.isBusy ? null : _toggleMic,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: listening ? 104 : 92,
              height: listening ? 104 : 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: listening
                    ? ChativeColors.errorRed.withValues(alpha: 0.2)
                    : ChativeColors.accentSubtle,
                border: Border.all(
                  color: listening
                      ? ChativeColors.errorRed
                      : ChativeColors.accent,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                        (listening
                                ? ChativeColors.errorRed
                                : ChativeColors.accent)
                            .withValues(alpha: 0.35),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: Icon(
                listening ? Icons.stop_rounded : Icons.mic_rounded,
                size: 42,
                color: listening
                    ? ChativeColors.errorRed
                    : ChativeColors.accent,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ChativeColors.bgInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ChativeColors.borderSubtle),
            ),
            child: Text(
              _transcript.isEmpty
                  ? 'Commands: "Start new chat", "Read aloud slowly", "Stop", or ask any SAP question.'
                  : _transcript,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _transcript.isEmpty
                    ? ChativeColors.textMuted
                    : ChativeColors.textPrimary,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (speaking)
            TextButton.icon(
              onPressed: () => widget.voiceService.stopSpeaking(),
              icon: const Icon(
                Icons.volume_off,
                size: 18,
                color: ChativeColors.errorRed,
              ),
              label: const Text(
                'Stop Speaking',
                style: TextStyle(color: ChativeColors.errorRed),
              ),
            ),
        ],
      ),
    );
  }
}
