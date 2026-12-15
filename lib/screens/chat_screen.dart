import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/app_update_service.dart';
import '../services/sap_chat_service.dart';
import '../services/voice_service.dart';
import '../theme/chative_theme.dart';
import '../widgets/chart_card.dart';
import '../widgets/voice_only_sheet.dart';

class ChatScreen extends StatefulWidget {
  final UserSession session;
  final SapChatService sapChatService;
  final Future<void> Function() onLogout;

  const ChatScreen({
    super.key,
    required this.session,
    required this.sapChatService,
    required this.onLogout,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const String _voiceUnlockedKey = 'chative_voice_mode_unlocked';

  String _versionLabel = 'CHATIVE v1.0.0';

  final TextEditingController _promptCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final VoiceService _voiceService = VoiceService();

  int _chatId = 1;
  int _quesId = 1;
  String? _chatTitle;
  bool _isStreaming = false;
  bool _voiceModeUnlocked = false;
  int _versionTapCount = 0;

  List<ChatMessage> _messages = [];
  List<SavedChatSession> _savedSessions = [];

  static const List<String> _starterPrompts = [
    'Show top 5 customers by sales this year',
    'Branch-wise current stock summary',
    'Monthly revenue trend for current year',
  ];

  @override
  void initState() {
    super.initState();
    _voiceService.onStateChanged = () {
      if (mounted) setState(() {});
    };
    _initSession();
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    _voiceService.dispose();
    super.dispose();
  }

  String get _storageKey =>
      'chative_history_${widget.session.shortname}_${widget.session.username}';

  Future<void> _initSession() async {
    final prefs = await SharedPreferences.getInstance();
    final unlocked = prefs.getBool(_voiceUnlockedKey) ?? false;
    final rawHistory = prefs.getString(_storageKey);

    List<SavedChatSession> loaded = [];
    if (rawHistory != null && rawHistory.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHistory) as List;
        loaded = decoded
            .whereType<Map>()
            .map((e) => SavedChatSession.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }

    final freshChatId = await widget.sapChatService.fetchNextChatId(
      clientUrl: widget.session.clientUrl,
      uId: widget.session.uId,
    );
    final versionLabel = await AppUpdateService.getVersionLabel();

    if (!mounted) return;
    setState(() {
      _versionLabel = versionLabel;
      _voiceModeUnlocked = unlocked;
      _savedSessions = loaded;
      _chatId = freshChatId;
      _quesId = 1;
      _chatTitle = null;
      _messages = [];
    });
  }

  Future<void> _persistSessions() async {
    if (_messages.isEmpty) return;

    final current = SavedChatSession(
      chatId: _chatId,
      title: _chatTitle ?? _messages.first.content,
      quesId: _quesId,
      updatedAt: DateTime.now(),
      messages: _messages,
    );

    final updated = List<SavedChatSession>.from(_savedSessions)
      ..removeWhere((s) => s.chatId == _chatId)
      ..insert(0, current);

    if (updated.length > 25) {
      updated.removeRange(25, updated.length);
    }

    _savedSessions = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(updated.map((s) => s.toJson()).toList()),
    );
  }

  Future<void> _startNewChat() async {
    final freshId = await widget.sapChatService.fetchNextChatId(
      clientUrl: widget.session.clientUrl,
      uId: widget.session.uId,
      fallback: _chatId + 1,
    );
    if (!mounted) return;
    setState(() {
      _chatId = freshId;
      _quesId = 1;
      _chatTitle = null;
      _messages = [];
    });
  }

  void _openSavedSession(SavedChatSession saved) {
    setState(() {
      _chatId = saved.chatId;
      _quesId = saved.quesId;
      _chatTitle = saved.title;
      _messages = List<ChatMessage>.from(saved.messages);
    });
    Navigator.of(context).pop();
    _scrollToBottom();
  }

  String? _findLastSql() {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m.role == 'assistant' && (m.sql ?? '').isNotEmpty) {
        return m.sql;
      }
    }
    return null;
  }

  String? _findLastAssistantReply() {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m.role == 'assistant' && m.content.trim().isNotEmpty) {
        return m.content;
      }
    }
    return null;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSend(String rawPrompt, {bool speakReplyAfter = false}) async {
    final prompt = rawPrompt.trim();
    if (prompt.isEmpty || _isStreaming) return;

    _promptCtrl.clear();
    await _voiceService.stopListening();

    // Zero-token fast path for pure Excel export follow-ups (matches app.py)
    if (SapChatService.isFollowupExport(prompt)) {
      final lastSql = _findLastSql();
      if (lastSql != null) {
        setState(() {
          _messages.add(ChatMessage(role: 'user', content: prompt));
          _messages.add(ChatMessage(
            role: 'assistant',
            content: '📥 Generating and opening your full Excel report...',
            sql: lastSql,
            tables: const ['Exported from previous query'],
            sourceQuestion: prompt,
            allowExcelDownload: true,
          ));
        });
        _scrollToBottom();
        await _triggerExcelDownload(lastSql, prompt);
        await _persistSessions();
        return;
      }
    }

    setState(() {
      _isStreaming = true;
      _messages.add(ChatMessage(role: 'user', content: prompt));
      _messages.add(ChatMessage(role: 'assistant', content: '', sourceQuestion: prompt));
    });
    _scrollToBottom();

    final assistantIdx = _messages.length - 1;
    var currentMsg = _messages[assistantIdx];
    var rawTextBuffer = '';

    try {
      await for (final chunk in widget.sapChatService.askStream(
        clientUrl: widget.session.clientUrl,
        question: prompt,
        uId: widget.session.uId,
        chatId: _chatId,
        quesId: _quesId,
        chatTitle: _chatTitle,
      )) {
        if (!mounted) return;
        final type = chunk['type']?.toString();

        if (type == 'metadata') {
          currentMsg = currentMsg.copyWith(
            sql: chunk['sql']?.toString(),
            tables: ((chunk['tables'] as List?) ?? const []).map((e) => e.toString()).toList(),
            udfs: ((chunk['udfs'] as List?) ?? const []).map((e) => e.toString()).toList(),
          );
        } else if (type == 'clarification_menu') {
          currentMsg = currentMsg.copyWith(
            isClarification: true,
            content: chunk['message']?.toString() ?? 'Please clarify:',
            options: ((chunk['options'] as List?) ?? const []).map((e) => e.toString()).toList(),
          );
          setState(() => _messages[assistantIdx] = currentMsg);
          break;
        } else if (type == 'chat_title') {
          _chatTitle = chunk['title']?.toString();
        } else if (type == 'chunk') {
          rawTextBuffer += chunk['text']?.toString() ?? '';
          currentMsg = currentMsg.copyWith(content: rawTextBuffer);
        } else if (type == 'visual') {
          final visual = chunk['visual'];
          if (visual is Map) {
            final rawCharts = (visual['charts'] as List?) ??
                (visual['chart'] != null ? [visual['chart']] : const []);
            final parsedCharts = rawCharts
                .whereType<Map>()
                .map((e) => ChartPayload.fromJson(Map<String, dynamic>.from(e)))
                .toList();
            currentMsg = currentMsg.copyWith(charts: parsedCharts);
          }
        } else if (type == 'metrics') {
          currentMsg = currentMsg.copyWith(
            timeSeconds: (chunk['time_seconds'] as num?)?.toDouble(),
            inputTokens: (chunk['input_tokens'] as num?)?.toInt(),
            outputTokens: (chunk['output_tokens'] as num?)?.toInt(),
          );
        } else if (type == 'error') {
          currentMsg = currentMsg.copyWith(
            content: chunk['text']?.toString() ?? 'Server error occurred.',
          );
          setState(() => _messages[assistantIdx] = currentMsg);
          break;
        }

        setState(() => _messages[assistantIdx] = currentMsg);
        _scrollToBottom();
      }

      if (!currentMsg.isClarification && rawTextBuffer.isNotEmpty) {
        final followUps = <String>[];
        final cleanLines = <String>[];
        for (final line in rawTextBuffer.split('\n')) {
          if (line.contains('[BUTTON]')) {
            final q = line.replaceAll('[BUTTON]', '').trim();
            if (q.isNotEmpty) followUps.add(q);
          } else {
            cleanLines.add(line);
          }
        }

        final cleanContent = cleanLines.join('\n').trim();
        final shouldOfferExcel =
            (currentMsg.sql ?? '').isNotEmpty && SapChatService.wantsExcel(prompt);

        currentMsg = currentMsg.copyWith(
          content: cleanContent,
          followUps: followUps,
          allowExcelDownload: shouldOfferExcel,
        );
        _quesId += 1;
        setState(() => _messages[assistantIdx] = currentMsg);
      }

      await _persistSessions();

      if (speakReplyAfter && currentMsg.content.isNotEmpty) {
        await _voiceService.speak(currentMsg.content);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages[assistantIdx] = currentMsg.copyWith(
            content: 'Connection error: $e',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _isStreaming = false);
      _scrollToBottom();
    }
  }

  Future<void> _triggerExcelDownload(String sql, String question) async {
    try {
      await widget.sapChatService.downloadAndOpenExcel(
        clientUrl: widget.session.clientUrl,
        sql: sql,
        question: question,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: ChativeColors.errorRed),
        );
      }
    }
  }

  Future<void> _toggleComposerMic() async {
    if (_voiceService.isListening) {
      await _voiceService.stopListening();
      return;
    }

    final ok = await _voiceService.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        _promptCtrl.text = words;
        _promptCtrl.selection = TextSelection.fromPosition(
          TextPosition(offset: _promptCtrl.text.length),
        );
      },
    );

    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission is required for voice input.'),
          backgroundColor: ChativeColors.errorRed,
        ),
      );
    }
  }

  Future<void> _handleVersionTap() async {
    _versionTapCount += 1;
    if (_versionTapCount < 5) return;

    _versionTapCount = 0;
    final next = !_voiceModeUnlocked;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_voiceUnlockedKey, next);
    if (!mounted) return;
    setState(() => _voiceModeUnlocked = next);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          next ? 'Voice-Only Assistant Mode unlocked.' : 'Voice-Only Assistant Mode hidden.',
        ),
        backgroundColor: ChativeColors.accent,
      ),
    );

    if (next) {
      Navigator.of(context).pop();
      _openVoiceOnlySheet();
    }
  }

  void _openVoiceOnlySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VoiceOnlySheet(
        voiceService: _voiceService,
        isBusy: _isStreaming,
        lastAssistantMessage: _findLastAssistantReply(),
        onAskQuery: (q) => _handleSend(q, speakReplyAfter: true),
        onStartNewChat: _startNewChat,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.session.username.isNotEmpty
        ? widget.session.username[0].toUpperCase()
        : 'U';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _chatTitle ?? 'CHATIVE Copilot',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${widget.session.clientName} (${widget.session.shortname.toUpperCase()})',
              style: const TextStyle(fontSize: 11, color: ChativeColors.accent),
            ),
          ],
        ),
        actions: [
          if (_voiceModeUnlocked)
            IconButton(
              onPressed: _openVoiceOnlySheet,
              icon: const Icon(Icons.graphic_eq, color: ChativeColors.accent),
              tooltip: 'Voice-Only Assistant',
            ),
          IconButton(
            onPressed: _isStreaming ? null : _startNewChat,
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: 'New Chat',
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: ChativeColors.accentSubtle,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.layers_rounded, color: ChativeColors.accent),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CHATIVE',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          widget.session.clientName,
                          style: const TextStyle(fontSize: 12, color: ChativeColors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ChativeColors.textPrimary,
                      side: const BorderSide(color: ChativeColors.borderInput),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isStreaming
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            _startNewChat();
                          },
                    icon: const Icon(Icons.add, size: 18, color: ChativeColors.accent),
                    label: const Text('New Conversation'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'RECENT CHATS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ChativeColors.textMuted,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      '${_savedSessions.length}',
                      style: const TextStyle(fontSize: 11, color: ChativeColors.accent),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _savedSessions.isEmpty
                    ? const Center(
                        child: Text(
                          'No saved chats yet',
                          style: TextStyle(color: ChativeColors.textMuted, fontSize: 13),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        itemCount: _savedSessions.length,
                        itemBuilder: (_, idx) {
                          final s = _savedSessions[idx];
                          final active = s.chatId == _chatId;
                          return ListTile(
                            dense: true,
                            selected: active,
                            selectedTileColor: ChativeColors.accentSubtle,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            leading: const Icon(
                              Icons.chat_bubble_outline,
                              size: 16,
                              color: ChativeColors.textSecondary,
                            ),
                            title: Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                            onTap: () => _openSavedSession(s),
                          );
                        },
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: ChativeColors.accent,
                      child: Text(
                        initial,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.session.username,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Row(
                            children: [
                              Icon(Icons.circle, size: 8, color: ChativeColors.statusGreen),
                              SizedBox(width: 5),
                              Text(
                                'Online',
                                style: TextStyle(fontSize: 11, color: ChativeColors.textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        await widget.sapChatService.clearConversation(widget.session.clientUrl);
                        await widget.onLogout();
                      },
                      icon: const Icon(Icons.logout, size: 20, color: ChativeColors.textSecondary),
                      tooltip: 'Sign Out',
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _handleVersionTap,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _versionLabel,
                    style: const TextStyle(fontSize: 11, color: ChativeColors.textMuted),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                    itemCount: _messages.length,
                    itemBuilder: (_, idx) => _buildMessageBubble(idx),
                  ),
          ),
          _buildComposer(),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: ChativeColors.accentSubtle,
                shape: BoxShape.circle,
                border: Border.all(color: ChativeColors.accent.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.layers_rounded, color: ChativeColors.accent, size: 28),
            ),
            const SizedBox(height: 16),
            const Text(
              'Ask SAP Business One Anything',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              'Query live sales, inventory, customers, and financials in plain English.',
              style: TextStyle(fontSize: 13, color: ChativeColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            ..._starterPrompts.map(
              (q) => Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _handleSend(q),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: ChativeColors.bgCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ChativeColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.bolt_rounded, size: 17, color: ChativeColors.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            q,
                            style: const TextStyle(fontSize: 13, color: ChativeColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(int idx) {
    final msg = _messages[idx];
    final isLatest = idx == _messages.length - 1;

    if (msg.role == 'user') {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: ChativeColors.bgUserBubble,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ChativeColors.borderSubtle),
          ),
          child: Text(msg.content, style: const TextStyle(fontSize: 14)),
        ),
      );
    }

    final waitingFirstChunk = isLatest && _isStreaming && msg.content.isEmpty && msg.sql == null;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ChativeColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: msg.isClarification
              ? ChativeColors.warningAmber.withValues(alpha: 0.45)
              : ChativeColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (waitingFirstChunk)
            const Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: ChativeColors.accent),
                ),
                SizedBox(width: 10),
                Text(
                  'Analyzing intent & querying SAP HANA...',
                  style: TextStyle(color: ChativeColors.textSecondary, fontSize: 13),
                ),
              ],
            ),
          if ((msg.sql ?? '').isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 10),
                title: const Text(
                  'View AI Generated SQL & Routing',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ChativeColors.accent,
                  ),
                ),
                children: [
                  if (msg.tables.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'Tables: ${msg.tables.join(", ")}',
                          style: const TextStyle(fontSize: 12, color: ChativeColors.textSecondary),
                        ),
                      ),
                    ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ChativeColors.bgCode,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      msg.sql!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: ChativeColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (msg.content.isNotEmpty)
            MarkdownBody(
              data: isLatest && _isStreaming ? '${msg.content}▌' : msg.content,
              selectable: true,
              styleSheet: MarkdownStyleSheet(
                p: const TextStyle(fontSize: 14, color: ChativeColors.textPrimary, height: 1.45),
                h1: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ChativeColors.textPrimary),
                h2: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ChativeColors.textPrimary),
                h3: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ChativeColors.accent),
                tableHead: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: ChativeColors.textPrimary),
                tableBody: const TextStyle(fontSize: 12, color: ChativeColors.textSecondary),
                tableBorder: TableBorder.all(color: ChativeColors.borderSubtle),
                code: const TextStyle(
                  backgroundColor: ChativeColors.bgCode,
                  color: ChativeColors.accent,
                  fontSize: 12,
                ),
              ),
            ),
          for (final chart in msg.charts) ChartCard(chart: chart),
          if (msg.allowExcelDownload && (msg.sql ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ChativeColors.accent,
                side: const BorderSide(color: ChativeColors.accent),
              ),
              onPressed: () => _triggerExcelDownload(
                msg.sql!,
                msg.sourceQuestion ?? 'SAP Report',
              ),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Download Full Excel (.xlsx)'),
            ),
          ],
          if (msg.isClarification && msg.options.isNotEmpty && isLatest && idx > 0) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: msg.options.map((opt) {
                return ActionChip(
                  backgroundColor: ChativeColors.bgInput,
                  side: const BorderSide(color: ChativeColors.accent),
                  label: Text(opt, style: const TextStyle(fontSize: 12.5)),
                  onPressed: _isStreaming
                      ? null
                      : () {
                          final original = _messages[idx - 1].content;
                          _handleSend('$original (Use exactly: $opt)');
                        },
                );
              }).toList(),
            ),
          ],
          if (!msg.isClarification && msg.followUps.isNotEmpty && isLatest) ...[
            const SizedBox(height: 12),
            const Text(
              'Suggested Follow-ups:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ChativeColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: msg.followUps.map((q) {
                return ActionChip(
                  backgroundColor: ChativeColors.bgInput,
                  side: const BorderSide(color: ChativeColors.borderInput),
                  label: Text(q, style: const TextStyle(fontSize: 12)),
                  onPressed: _isStreaming ? null : () => _handleSend(q),
                );
              }).toList(),
            ),
          ],
          if (msg.timeSeconds != null) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${msg.timeSeconds}s',
                  style: const TextStyle(fontSize: 11, color: ChativeColors.textMuted),
                ),
                Text(
                  'In: ${msg.inputTokens ?? 0} • Out: ${msg.outputTokens ?? 0}',
                  style: const TextStyle(fontSize: 11, color: ChativeColors.textMuted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildComposer() {
    final listening = _voiceService.isListening;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: const BoxDecoration(
        color: ChativeColors.bgSidebar,
        border: Border(top: BorderSide(color: ChativeColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              onPressed: _isStreaming ? null : _toggleComposerMic,
              icon: Icon(
                listening ? Icons.mic : Icons.mic_none_rounded,
                color: listening ? ChativeColors.errorRed : ChativeColors.textSecondary,
              ),
              tooltip: 'Voice Input',
            ),
            Expanded(
              child: TextField(
                controller: _promptCtrl,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (val) => _handleSend(val),
                decoration: InputDecoration(
                  hintText: listening
                      ? 'Listening...'
                      : 'Ask about sales, stock, customers...',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: _isStreaming ? ChativeColors.bgInput : ChativeColors.accent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                onPressed: _isStreaming ? null : () => _handleSend(_promptCtrl.text),
                icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
