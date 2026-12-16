import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/app_update_service.dart';
import '../services/registry_service.dart';
import '../services/sap_chat_service.dart';
import '../services/voice_service.dart';
import '../theme/chative_theme.dart';
import '../widgets/admin_clients_view.dart';
import '../widgets/animated_ui.dart';
import '../widgets/chart_card.dart';
import '../widgets/client_form_dialog.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/profile_info_row.dart';
import '../widgets/voice_only_sheet.dart';

class ChatScreen extends StatefulWidget {
  final UserSession session;
  final SapChatService sapChatService;
  final Future<void> Function() onLogout;
  final String? adminToken;
  final String? adminUsername;
  final RegistryService? registryService;

  const ChatScreen({
    super.key,
    required this.session,
    required this.sapChatService,
    required this.onLogout,
    this.adminToken,
    this.adminUsername,
    this.registryService,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _StarterInsight {
  final String title;
  final String prompt;
  final IconData icon;
  final Color color;

  const _StarterInsight({
    required this.title,
    required this.prompt,
    required this.icon,
    required this.color,
  });
}

class _ChatScreenState extends State<ChatScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const String _voiceUnlockedKey = 'chative_voice_mode_unlocked';

  String _versionLabel = 'AI Chatbot v1.0.0';

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _promptCtrl = TextEditingController();
  final FocusNode _promptFocusNode = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();
  final VoiceService _voiceService = VoiceService();
  AnimationController? _emptyEntranceCtrl;

  AnimationController _ensureEmptyEntranceCtrl() {
    return _emptyEntranceCtrl ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    )..forward();
  }

  UserSession get _activeSession => widget.session;

  // Admin state
  List<ClientEntry> _clients = [];
  bool _clientsLoading = false;
  String? _clientsError;
  bool _clientsSessionExpired = false;
  bool _showClientsManager = false;
  bool _allowingPop = false;

  // Chat state
  int _chatId = 1;
  int _quesId = 1;
  String? _chatTitle;
  bool _isStreaming = false;
  bool _startingNewChat = false;
  bool _exportingExcel = false;
  bool _voiceModeUnlocked = false;
  int _versionTapCount = 0;
  double _lastBottomInset = 0;

  List<ChatMessage> _messages = [];
  List<SavedChatSession> _savedSessions = [];

  bool get _isAdminMode =>
      widget.adminToken != null && widget.registryService != null;

  String get _displayUsername => _isAdminMode
      ? (widget.adminUsername ?? widget.session.username)
      : widget.session.username;

  static const List<_StarterInsight> _starterInsights = [
    _StarterInsight(
      title: 'Top Selling Brands',
      prompt: 'Show me the top 5 selling brands with revenue',
      icon: Icons.bar_chart_rounded,
      color: ChativeColors.accentLight,
    ),
    _StarterInsight(
      title: 'Gross Profit Breakdown',
      prompt: 'What is our gross profit margin by category?',
      icon: Icons.monetization_on_outlined,
      color: ChativeColors.accentLight,
    ),
    _StarterInsight(
      title: 'Warehouse Stock Status',
      prompt: 'Show current stock quantity and value by warehouse',
      icon: Icons.inventory_2_outlined,
      color: ChativeColors.accentLight,
    ),
    _StarterInsight(
      title: 'Top Customers by Sales',
      prompt: 'List the top 10 customers by net sales amount',
      icon: Icons.people_outline_rounded,
      color: ChativeColors.accentLight,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ensureEmptyEntranceCtrl();
    _promptFocusNode.addListener(_onPromptFocusChanged);
    _voiceService.onStateChanged = () {
      if (mounted) setState(() {});
    };
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _emptyEntranceCtrl?.dispose();
    _promptFocusNode.removeListener(_onPromptFocusChanged);
    _promptFocusNode.dispose();
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    _voiceService.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final versionLabel = await AppUpdateService.getVersionLabel();
    final prefs = await SharedPreferences.getInstance();
    final unlocked = prefs.getBool(_voiceUnlockedKey) ?? false;
    if (!mounted) return;
    setState(() {
      _versionLabel = versionLabel;
      _voiceModeUnlocked = unlocked;
    });

    await Future.wait([
      _initSessionFor(widget.session),
      if (_isAdminMode) _loadAdminClients(),
    ]);
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
      if (bottomInset > _lastBottomInset && _messages.isNotEmpty) {
        _scrollToBottom();
      }
      _lastBottomInset = bottomInset;
    });
  }

  void _onPromptFocusChanged() {
    if (mounted) setState(() {});
    if (_promptFocusNode.hasFocus && _messages.isNotEmpty) {
      _scrollToBottom();
    }
  }

  String get _storageKey {
    final s = _activeSession;
    final prefix = _isAdminMode ? 'admin_' : '';
    return 'chative_history_$prefix${s.shortname}_${s.username}';
  }

  String get _headerConversationTitle {
    if (_isAdminMode && _showClientsManager) {
      return 'Client Registry';
    }
    final explicit = (_chatTitle ?? '').trim();
    if (explicit.isNotEmpty) return explicit;
    if (_messages.isNotEmpty) {
      final firstUser = _messages.first.content.trim();
      if (firstUser.isNotEmpty) return firstUser;
    }
    return 'New Conversation';
  }

  String get _headerSubtitle {
    if (_isAdminMode && _showClientsManager) {
      return 'Techative Admin • ${_clients.length} client${_clients.length == 1 ? '' : 's'}';
    }
    final s = _activeSession;
    return '${s.clientName} (${s.shortname.toUpperCase()})';
  }

  bool get _canDeleteCurrentConversation =>
      _messages.isNotEmpty || _savedSessions.any((s) => s.chatId == _chatId);

  // -------------------- ADMIN CLIENT MANAGEMENT --------------------

  Future<void> _loadAdminClients() async {
    if (!_isAdminMode) return;
    setState(() {
      _clientsLoading = true;
      _clientsError = null;
      _clientsSessionExpired = false;
    });
    try {
      final list = await widget.registryService!.listClients(
        widget.adminToken!,
      );
      if (!mounted) return;
      setState(() => _clients = list);
    } on RegistryException catch (e) {
      if (!mounted) return;
      setState(() {
        _clientsSessionExpired = e.statusCode == 401;
        _clientsError = _clientsSessionExpired
            ? 'Admin session expired. Please sign in again.'
            : e.message;
      });
    } catch (e) {
      if (mounted) setState(() => _clientsError = e.toString());
    } finally {
      if (mounted) setState(() => _clientsLoading = false);
    }
  }

  Future<void> _openClientForm({ClientEntry? existing}) async {
    if (!_isAdminMode) return;
    final saved = await showClientFormDialog(
      context,
      existing: existing,
      adminToken: widget.adminToken!,
      registryService: widget.registryService!,
    );
    if (saved != null && mounted) {
      await _loadAdminClients();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Client "${saved.name}" created.'
                  : 'Client "${saved.name}" updated.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteClient(ClientEntry client) async {
    if (!_isAdminMode) return;
    final confirmed = await showChativeConfirmDialog(
      context,
      title: 'Delete Client?',
      message:
          'Remove "${client.name}" (${client.shortname}_*)? Users for this client will no longer be able to sign in.',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    try {
      await widget.registryService!.deleteClient(
        token: widget.adminToken!,
        id: client.id,
      );
      await _loadAdminClients();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Client "${client.name}" removed.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: ChativeColors.errorRed,
          ),
        );
      }
    }
  }

  // -------------------- CHAT SESSION & HISTORY --------------------

  Future<void> _initSessionFor(UserSession session) async {
    final prefs = await SharedPreferences.getInstance();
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

    if (!mounted) return;
    setState(() {
      _savedSessions = loaded;
      _chatId = loaded.isNotEmpty ? loaded.first.chatId + 1 : 1;
      _quesId = 1;
      _chatTitle = null;
      _messages = [];
    });
    _ensureEmptyEntranceCtrl().forward(from: 0);

    final freshChatId = await widget.sapChatService.fetchNextChatId(
      clientUrl: session.clientUrl,
      uId: session.uId,
      fallback: _chatId,
    );

    if (!mounted || _activeSession.clientUrl != session.clientUrl) return;
    setState(() {
      if (_messages.isEmpty) {
        _chatId = freshChatId;
      }
    });
  }

  Future<void> _writeSessionsToPrefs(List<SavedChatSession> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(sessions.map((s) => s.toJson()).toList()),
    );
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

    if (mounted) {
      setState(() => _savedSessions = updated);
    } else {
      _savedSessions = updated;
    }
    await _writeSessionsToPrefs(updated);
  }

  Future<void> _startNewChat() async {
    final session = _activeSession;
    if (_isStreaming || _startingNewChat) return;
    _startingNewChat = true;

    final fallbackId =
        (_savedSessions.isEmpty
            ? _chatId
            : _savedSessions
                  .map((s) => s.chatId)
                  .reduce((a, b) => a > b ? a : b)) +
        1;

    setState(() {
      _showClientsManager = false;
      _chatId = fallbackId;
      _quesId = 1;
      _chatTitle = null;
      _messages = [];
    });
    _ensureEmptyEntranceCtrl().forward(from: 0);

    try {
      final freshId = await widget.sapChatService.fetchNextChatId(
        clientUrl: session.clientUrl,
        uId: session.uId,
        fallback: fallbackId,
      );
      if (mounted &&
          _messages.isEmpty &&
          _activeSession.clientUrl == session.clientUrl) {
        setState(() => _chatId = freshId);
      }
    } finally {
      _startingNewChat = false;
    }
  }

  void _openSavedSession(SavedChatSession saved) {
    if (_isStreaming) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please wait for the current response to finish before switching chats.',
          ),
        ),
      );
      return;
    }
    _voiceService.stopListening();
    _voiceService.stopSpeaking();
    setState(() {
      _showClientsManager = false;
      _chatId = saved.chatId;
      _quesId = saved.quesId;
      _chatTitle = saved.title;
      _messages = List<ChatMessage>.from(saved.messages);
    });
    Navigator.of(context).pop();
    _scrollToBottom();
  }

  Future<void> _deleteConversation(int chatId, String title) async {
    if (_isStreaming && chatId == _chatId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait for the active response to finish.'),
        ),
      );
      return;
    }

    final confirmed = await showChativeConfirmDialog(
      context,
      title: 'Delete Conversation?',
      message: 'Remove "$title" from your local conversation history?',
      confirmLabel: 'Delete',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    final updated = List<SavedChatSession>.from(_savedSessions)
      ..removeWhere((s) => s.chatId == chatId);
    setState(() => _savedSessions = updated);
    await _writeSessionsToPrefs(updated);

    if (chatId == _chatId) {
      await _startNewChat();
    }

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Conversation deleted.')));
    }
  }

  Future<void> _clearAllHistory() async {
    if (_isStreaming) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait for the active response to finish.'),
        ),
      );
      return;
    }

    final confirmed = await showChativeConfirmDialog(
      context,
      title: 'Clear All Conversations?',
      message:
          'This will remove all ${_savedSessions.length} saved conversations from this device.',
      confirmLabel: 'Clear All',
      isDestructive: true,
      icon: Icons.delete_sweep_outlined,
    );
    if (!confirmed || !mounted) return;

    setState(() => _savedSessions = []);
    await _writeSessionsToPrefs([]);
    await _startNewChat();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conversation history cleared.')),
      );
    }
  }

  Future<void> _confirmLogout({bool closeDrawer = false}) async {
    if (_isStreaming) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please wait for the active response to finish before signing out.',
          ),
        ),
      );
      return;
    }

    final identity = _isAdminMode
        ? '$_displayUsername (Techative Admin)'
        : '$_displayUsername (${_activeSession.clientName})';

    final confirmed = await showChativeConfirmDialog(
      context,
      title: _isAdminMode ? 'Sign Out of Admin?' : 'Sign Out?',
      message:
          'You are signed in as $identity. Are you sure you want to sign out?',
      confirmLabel: 'Sign Out',
      isDestructive: true,
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted) return;

    if (closeDrawer && (_scaffoldKey.currentState?.isDrawerOpen ?? false)) {
      Navigator.of(context).pop();
    }
    await _voiceService.stopListening();
    await _voiceService.stopSpeaking();
    await widget.sapChatService.clearConversation(_activeSession.clientUrl);
    if (_isAdminMode) {
      setState(() => _allowingPop = true);
    }
    await widget.onLogout();
  }

  void _showProfileDialog() {
    final initial = _displayUsername.isNotEmpty
        ? _displayUsername[0].toUpperCase()
        : 'U';

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChativeColors.bgCard,
        surfaceTintColor: Colors.transparent,
        shadowColor: ChativeColors.accent.withValues(alpha: 0.35),
        elevation: 18,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ChativeColors.badgeBorder),
        ),
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [ChativeColors.accentLight, ChativeColors.accent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: ChativeColors.accent.withValues(alpha: 0.35),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _displayUsername,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ChativeColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const PulsingStatusDot(
                        color: ChativeColors.statusOnline,
                        size: 7,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isAdminMode ? 'Techative Admin • Online' : 'Online',
                        style: const TextStyle(
                          fontSize: 12,
                          color: ChativeColors.accentLight,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (_isAdminMode) ...[
              const ProfileInfoRow(
                label: 'Role',
                value: 'Registry Administrator',
              ),
              ProfileInfoRow(
                label: 'Company',
                value: _activeSession.clientName,
              ),
              ProfileInfoRow(
                label: 'Managed Clients',
                value: '${_clients.length}',
              ),
            ] else ...[
              ProfileInfoRow(
                label: 'Company',
                value: _activeSession.clientName,
              ),
              ProfileInfoRow(
                label: 'User ID',
                value: '${_activeSession.uId}',
              ),
            ],
            ProfileInfoRow(
              label: 'Saved Chats',
              value: '${_savedSessions.length}',
            ),
            GestureDetector(
              onTap: _handleVersionTap,
              behavior: HitTestBehavior.opaque,
              child: ProfileInfoRow(label: 'App Version', value: _versionLabel),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ChativeColors.textSecondary,
              side: const BorderSide(color: ChativeColors.borderInput),
              backgroundColor: ChativeColors.bgInput,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ChativeColors.errorRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _confirmLogout(closeDrawer: true);
            },
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  String _formatSessionMeta(SavedChatSession session) {
    final now = DateTime.now();
    final dt = session.updatedAt;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final datePart = isToday
        ? 'Today $hh:$mm'
        : '${dt.day}/${dt.month} $hh:$mm';
    return '$datePart • ${session.messages.length} msgs';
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

  Future<void> _handleSend(
    String rawPrompt, {
    bool speakReplyAfter = false,
  }) async {
    final session = _activeSession;
    final prompt = rawPrompt.trim();
    if (prompt.isEmpty || _isStreaming) return;

    _promptCtrl.clear();
    await _voiceService.stopListening();

    // Zero-token fast path for pure Excel export follow-ups
    if (SapChatService.isFollowupExport(prompt)) {
      final lastSql = _findLastSql();
      if (lastSql != null) {
        setState(() {
          _messages.add(ChatMessage(role: 'user', content: prompt));
          _messages.add(
            ChatMessage(
              role: 'assistant',
              content: '📥 Generating and opening your full Excel report...',
              sql: lastSql,
              tables: const ['Exported from previous query'],
              sourceQuestion: prompt,
              allowExcelDownload: true,
            ),
          );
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
      _messages.add(
        ChatMessage(role: 'assistant', content: '', sourceQuestion: prompt),
      );
    });
    _scrollToBottom();

    final assistantIdx = _messages.length - 1;
    var currentMsg = _messages[assistantIdx];
    var rawTextBuffer = '';

    try {
      await for (final chunk in widget.sapChatService.askStream(
        clientUrl: session.clientUrl,
        question: prompt,
        uId: session.uId,
        chatId: _chatId,
        quesId: _quesId,
        chatTitle: _chatTitle,
      )) {
        if (!mounted) return;
        final type = chunk['type']?.toString();

        if (type == 'metadata') {
          currentMsg = currentMsg.copyWith(
            sql: chunk['sql']?.toString(),
            tables: ((chunk['tables'] as List?) ?? const [])
                .map((e) => e.toString())
                .toList(),
            udfs: ((chunk['udfs'] as List?) ?? const [])
                .map((e) => e.toString())
                .toList(),
          );
        } else if (type == 'clarification_menu') {
          currentMsg = currentMsg.copyWith(
            isClarification: true,
            content: chunk['message']?.toString() ?? 'Please clarify:',
            options: ((chunk['options'] as List?) ?? const [])
                .map((e) => e.toString())
                .toList(),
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
            final rawCharts =
                (visual['charts'] as List?) ??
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
            (currentMsg.sql ?? '').isNotEmpty &&
            SapChatService.wantsExcel(prompt);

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
    final session = _activeSession;
    if (_exportingExcel) return;
    setState(() => _exportingExcel = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Preparing Excel report...'),
        duration: Duration(seconds: 2),
      ),
    );
    try {
      await widget.sapChatService.downloadAndOpenExcel(
        clientUrl: session.clientUrl,
        sql: sql,
        question: question,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: ChativeColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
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
          next
              ? 'Voice-Only Assistant Mode unlocked.'
              : 'Voice-Only Assistant Mode hidden.',
        ),
        backgroundColor: ChativeColors.accent,
      ),
    );

    if (next) {
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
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

  // -------------------- BUILD --------------------

  @override
  Widget build(BuildContext context) {
    final initial = _displayUsername.isNotEmpty
        ? _displayUsername[0].toUpperCase()
        : 'U';

    final scaffold = Scaffold(
      key: _scaffoldKey,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        titleSpacing: 4,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: ChativeColors.borderSubtle,
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _headerConversationTitle,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                const PulsingStatusDot(
                  color: ChativeColors.statusOnline,
                  size: 6.5,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _headerSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: ChativeColors.accentLight,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: _isAdminMode && _showClientsManager
            ? [
                IconButton(
                  onPressed: () => setState(() => _showClientsManager = false),
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: ChativeColors.accentLight,
                  ),
                  tooltip: 'AI Chat',
                ),
                IconButton(
                  onPressed: _loadAdminClients,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh Clients',
                ),
                IconButton(
                  onPressed: () => _openClientForm(),
                  icon: const Icon(
                    Icons.add_business_outlined,
                    color: ChativeColors.accentLight,
                  ),
                  tooltip: 'Create Client',
                ),
              ]
            : [
                if (_isAdminMode)
                  IconButton(
                    onPressed: () => setState(() => _showClientsManager = true),
                    icon: const Icon(
                      Icons.business_outlined,
                      color: ChativeColors.accentLight,
                    ),
                    tooltip: 'Manage Clients',
                  ),
                if (_voiceModeUnlocked)
                  IconButton(
                    onPressed: _openVoiceOnlySheet,
                    icon: const Icon(
                      Icons.graphic_eq,
                      color: ChativeColors.accentLight,
                    ),
                    tooltip: 'Voice-Only Assistant',
                  ),
                IconButton(
                  onPressed: _isStreaming ? null : _startNewChat,
                  icon: const Icon(Icons.add_comment_outlined),
                  tooltip: 'New Conversation',
                ),
                IconButton(
                  onPressed: (!_canDeleteCurrentConversation || _isStreaming)
                      ? null
                      : () => _deleteConversation(
                          _chatId,
                          _headerConversationTitle,
                        ),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: (!_canDeleteCurrentConversation || _isStreaming)
                        ? ChativeColors.textMuted
                        : ChativeColors.errorRed,
                  ),
                  tooltip: 'Delete Conversation',
                ),
              ],
      ),
      drawer: _buildSidebarDrawer(initial),
      floatingActionButton: _isAdminMode && _showClientsManager
          ? FloatingActionButton.extended(
              backgroundColor: ChativeColors.accent,
              foregroundColor: Colors.white,
              onPressed: () => _openClientForm(),
              icon: const Icon(Icons.add),
              label: const Text('Create Client'),
            )
          : null,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.75),
            radius: 1.25,
            colors: [
              ChativeColors.bgGradientTop,
              ChativeColors.bgGradientMid,
              ChativeColors.bgMain,
            ],
          ),
        ),
        child: _isAdminMode && _showClientsManager
            ? AdminClientsView(
                clients: _clients,
                loading: _clientsLoading,
                error: _clientsError,
                isSessionExpired: _clientsSessionExpired,
                onRefresh: _loadAdminClients,
                onSessionExpired: () {
                  setState(() => _allowingPop = true);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) widget.onLogout();
                  });
                },
                onAddClient: () => _openClientForm(),
                onEditClient: (c) => _openClientForm(existing: c),
                onDeleteClient: _confirmDeleteClient,
              )
            : _buildChatBody(),
      ),
    );

    if (!_isAdminMode) return scaffold;

    return PopScope(
      canPop: _allowingPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _allowingPop) return;
        if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
          Navigator.of(context).pop();
          return;
        }
        if (_showClientsManager) {
          setState(() => _showClientsManager = false);
          return;
        }
        _confirmLogout();
      },
      child: scaffold,
    );
  }

  Widget _buildSidebarDrawer(String initial) {
    return Drawer(
      backgroundColor: ChativeColors.bgSidebar,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: ChativeColors.badgeBorder),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: ChativeColors.bgSidebar,
          border: const Border(
            right: BorderSide(color: ChativeColors.badgeBorder, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: ChativeColors.accent.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(4, 0),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. TOP: Profile card & Profile Check
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: ChativeColors.blueGlowShadow,
                  ),
                  child: Material(
                    color: ChativeColors.bgCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: ChativeColors.badgeBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _showProfileDialog,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    ChativeColors.accentLight,
                                    ChativeColors.accent,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: ChativeColors.accent.withValues(
                                      alpha: 0.42,
                                    ),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  initial,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _displayUsername,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: ChativeColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _isAdminMode
                                        ? 'TECHATIVE ADMIN'
                                        : '${_activeSession.clientName} (${_activeSession.shortname.toUpperCase()})',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: ChativeColors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  const Row(
                                    children: [
                                      PulsingStatusDot(
                                        color: ChativeColors.statusOnline,
                                        size: 7,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Online • View Profile',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: ChativeColors.accentLight,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: ChativeColors.accentLight,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Admin Controls: View Switcher + Create Client
              if (_isAdminMode) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _DrawerSegmentButton(
                              icon: Icons.chat_bubble_outline_rounded,
                              label: 'AI Chat',
                              selected: !_showClientsManager,
                              onTap: () {
                                Navigator.of(context).pop();
                                setState(() => _showClientsManager = false);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _DrawerSegmentButton(
                              icon: Icons.business_outlined,
                              label: 'Clients (${_clients.length})',
                              selected: _showClientsManager,
                              onTap: () {
                                Navigator.of(context).pop();
                                setState(() => _showClientsManager = true);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ChativeColors.accentLight,
                            backgroundColor: ChativeColors.bgInput,
                            side: const BorderSide(
                              color: ChativeColors.borderInput,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            _openClientForm();
                          },
                          icon: const Icon(
                            Icons.add_business_rounded,
                            size: 17,
                            color: ChativeColors.accentLight,
                          ),
                          label: const Text(
                            'Create Client',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 2. MIDDLE: New Conversation & Conversation History
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: ChativeColors.blueGlowShadow,
                    ),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ChativeColors.accentLight,
                        backgroundColor: ChativeColors.badgeBg,
                        side: const BorderSide(
                          color: ChativeColors.badgeBorder,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isStreaming
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              _startNewChat();
                            },
                      icon: const Icon(
                        Icons.add,
                        size: 18,
                        color: ChativeColors.accentLight,
                      ),
                      label: const Text(
                        'New Conversation',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'CONVERSATION HISTORY',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: ChativeColors.textMuted,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: ChativeColors.accentSubtle,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_savedSessions.length}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: ChativeColors.accentLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_savedSessions.isNotEmpty)
                        TextButton(
                          onPressed: _isStreaming ? null : _clearAllHistory,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Clear All',
                            style: TextStyle(
                              fontSize: 11,
                              color: ChativeColors.errorRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: _savedSessions.isEmpty
                      ? const Center(
                          child: Text(
                            'No saved conversations yet.\nAsk a question to begin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: ChativeColors.textMuted,
                              fontSize: 12.5,
                              height: 1.45,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          itemCount: _savedSessions.length,
                          itemBuilder: (_, idx) {
                            final s = _savedSessions[idx];
                            final active =
                                s.chatId == _chatId && !_showClientsManager;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: active
                                      ? ChativeColors.badgeBorder
                                      : Colors.transparent,
                                ),
                                boxShadow: active
                                    ? ChativeColors.blueGlowShadow
                                    : null,
                              ),
                              child: ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.only(
                                  left: 12,
                                  right: 4,
                                ),
                                selected: active,
                                selectedTileColor: ChativeColors.badgeBg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                leading: Icon(
                                  Icons.chat_bubble_outline,
                                  size: 16,
                                  color: active
                                      ? ChativeColors.accentLight
                                      : ChativeColors.textSecondary,
                                ),
                                title: Text(
                                  s.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: active
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: ChativeColors.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  _formatSessionMeta(s),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ChativeColors.textMuted,
                                  ),
                                ),
                                trailing: IconButton(
                                  onPressed: _isStreaming
                                      ? null
                                      : () => _deleteConversation(
                                          s.chatId,
                                          s.title,
                                        ),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: ChativeColors.textMuted,
                                  ),
                                  tooltip: 'Delete conversation',
                                ),
                                onTap: () => _openSavedSession(s),
                              ),
                            );
                          },
                        ),
                ),

              // 3. BOTTOM: Logout Option
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: ChativeColors.cardShadow,
                  ),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ChativeColors.errorRed,
                      side: BorderSide(
                        color: ChativeColors.errorRed.withValues(alpha: 0.45),
                      ),
                      backgroundColor: ChativeColors.errorRed.withValues(
                        alpha: 0.08,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _confirmLogout(closeDrawer: true),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text(
                      'Log Out',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatBody() {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      child: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _scrollCtrl,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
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

  Widget _staggerEmpty(double begin, double end, Widget child) {
    final anim = CurvedAnimation(
      parent: _ensureEmptyEntranceCtrl(),
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (_, c) => Opacity(
        opacity: anim.value,
        child: Transform.translate(
          offset: Offset(0, 16 * (1.0 - anim.value)),
          child: c,
        ),
      ),
      child: child,
    );
  }

  Widget _buildEmptyState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 560;
        final cardWidth = isWide
            ? (constraints.maxWidth.clamp(320.0, 680.0) - 44 - 12) / 2
            : double.infinity;

        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 40).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 660),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _staggerEmpty(
                      0.0,
                      0.55,
                      const Column(
                        children: [
                          Text(
                            'What business insight are you looking for today?',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: ChativeColors.textPrimary,
                              height: 1.25,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Ask any question about sales, inventory, gross profit, customers, or branches.',
                            style: TextStyle(
                              fontSize: 13,
                              color: ChativeColors.textSecondary,
                              height: 1.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: List.generate(_starterInsights.length, (i) {
                        final item = _starterInsights[i];
                        final begin = 0.18 + (i * 0.12);
                        final end = (begin + 0.45).clamp(0.0, 1.0);
                        return SizedBox(
                          width: cardWidth,
                          child: _staggerEmpty(
                            begin,
                            end,
                            AnimatedPressScale(
                              onTap: () => _handleSend(item.prompt),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: ChativeColors.bgCard,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: ChativeColors.borderInput,
                                  ),
                                  boxShadow: ChativeColors.cardShadow,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: ChativeColors.badgeBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: ChativeColors.badgeBorder,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: ChativeColors.accent
                                                .withValues(alpha: 0.22),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        item.icon,
                                        size: 18,
                                        color: ChativeColors.accentLight,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: ChativeColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.prompt,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color:
                                                  ChativeColors.textSecondary,
                                              height: 1.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble(int idx) {
    final msg = _messages[idx];
    final isLatest = idx == _messages.length - 1;

    if (msg.role == 'user') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: Container(
                margin: const EdgeInsets.only(left: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: ChativeColors.bgUserBubble,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ChativeColors.borderInput),
                  boxShadow: ChativeColors.cardShadow,
                ),
                child: Text(
                  msg.content,
                  style: const TextStyle(
                    fontSize: 14,
                    color: ChativeColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: ChativeColors.badgeBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: ChativeColors.badgeBorder),
                boxShadow: [
                  BoxShadow(
                    color: ChativeColors.accent.withValues(alpha: 0.2),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Icon(
                Icons.person_rounded,
                size: 17,
                color: ChativeColors.accentLight,
              ),
            ),
          ],
        ),
      );
    }

    final waitingFirstChunk =
        isLatest && _isStreaming && msg.content.isEmpty && msg.sql == null;
    final activelyStreaming = isLatest && _isStreaming;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: ChativeColors.badgeBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ChativeColors.badgeBorder),
              boxShadow: ChativeColors.blueGlowShadow,
            ),
            child: const Icon(
              Icons.smart_toy_rounded,
              size: 18,
              color: ChativeColors.accentLight,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: activelyStreaming
                    ? ChativeColors.blueGlowShadow
                    : ChativeColors.cardShadow,
              ),
              child: Material(
                color: ChativeColors.bgCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: msg.isClarification
                        ? ChativeColors.warningAmber.withValues(alpha: 0.45)
                        : (activelyStreaming
                              ? ChativeColors.badgeBorder
                              : ChativeColors.borderInput),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (waitingFirstChunk)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: ChativeColors.badgeBg,
                                    border: Border.all(
                                      color: ChativeColors.badgeBorder,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: ChativeColors.accent.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.auto_awesome,
                                    size: 14,
                                    color: ChativeColors.accentLight,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Thinking & querying SAP HANA...',
                                        style: TextStyle(
                                          color: ChativeColors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      SizedBox(height: 5),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.bolt_rounded,
                                            size: 14,
                                            color: ChativeColors.accentLight,
                                          ),
                                          SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              'Querying real-time enterprise database...',
                                              style: TextStyle(
                                                color:
                                                    ChativeColors.textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          if ((msg.sql ?? '').isNotEmpty)
                            Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding: const EdgeInsets.only(
                                  bottom: 10,
                                ),
                                iconColor: ChativeColors.accentLight,
                                collapsedIconColor: ChativeColors.accentLight,
                                title: const Text(
                                  'View AI Generated SQL & Routing',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: ChativeColors.accentLight,
                                  ),
                                ),
                                children: [
                                  if (msg.tables.isNotEmpty)
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: Text(
                                          'Tables: ${msg.tables.join(", ")}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ChativeColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: ChativeColors.bgCode,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: ChativeColors.borderSubtle,
                                      ),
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
                              data: isLatest && _isStreaming
                                  ? '${msg.content}▌'
                                  : msg.content,
                              selectable: true,
                              styleSheet: MarkdownStyleSheet(
                                p: const TextStyle(
                                  fontSize: 14,
                                  color: ChativeColors.textPrimary,
                                  height: 1.45,
                                ),
                                h1: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: ChativeColors.textPrimary,
                                ),
                                h2: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: ChativeColors.textPrimary,
                                ),
                                h3: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: ChativeColors.accentLight,
                                ),
                                tableHead: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: ChativeColors.textPrimary,
                                ),
                                tableBody: const TextStyle(
                                  fontSize: 12,
                                  color: ChativeColors.textSecondary,
                                ),
                                tableBorder: TableBorder.all(
                                  color: ChativeColors.borderSubtle,
                                ),
                                code: const TextStyle(
                                  backgroundColor: ChativeColors.bgCode,
                                  color: ChativeColors.accentLight,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          for (final chart in msg.charts)
                            ChartCard(chart: chart),
                          if (msg.allowExcelDownload &&
                              (msg.sql ?? '').isNotEmpty) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ChativeColors.accentLight,
                                backgroundColor: ChativeColors.badgeBg,
                                side: const BorderSide(
                                  color: ChativeColors.badgeBorder,
                                ),
                              ),
                              onPressed: _exportingExcel
                                  ? null
                                  : () => _triggerExcelDownload(
                                      msg.sql!,
                                      msg.sourceQuestion ?? 'SAP Report',
                                    ),
                              icon: _exportingExcel
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: ChativeColors.accentLight,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.download_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                _exportingExcel
                                    ? 'Generating Excel...'
                                    : 'Download Full Excel (.xlsx)',
                              ),
                            ),
                          ],
                          if (msg.isClarification &&
                              msg.options.isNotEmpty &&
                              isLatest &&
                              idx > 0) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: msg.options.map((opt) {
                                return ActionChip(
                                  backgroundColor: ChativeColors.bgInput,
                                  side: const BorderSide(
                                    color: ChativeColors.accent,
                                  ),
                                  label: Text(
                                    opt,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: ChativeColors.textPrimary,
                                    ),
                                  ),
                                  onPressed: _isStreaming
                                      ? null
                                      : () {
                                          final original =
                                              _messages[idx - 1].content;
                                          _handleSend(
                                            '$original (Use exactly: $opt)',
                                          );
                                        },
                                );
                              }).toList(),
                            ),
                          ],
                          if (!msg.isClarification &&
                              msg.followUps.isNotEmpty &&
                              isLatest) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'Suggested Follow-ups:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ChativeColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: msg.followUps.map((q) {
                                return ActionChip(
                                  backgroundColor: ChativeColors.bgInput,
                                  side: const BorderSide(
                                    color: ChativeColors.borderInput,
                                  ),
                                  label: Text(
                                    q,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: ChativeColors.textPrimary,
                                    ),
                                  ),
                                  onPressed: _isStreaming
                                      ? null
                                      : () => _handleSend(q),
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
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ChativeColors.textMuted,
                                  ),
                                ),
                                Text(
                                  'In: ${msg.inputTokens ?? 0} • Out: ${msg.outputTokens ?? 0}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: ChativeColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (activelyStreaming)
                      const AnimatedBlueSweepBar(height: 2.5),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    final listening = _voiceService.isListening;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final hasFocus = _promptFocusNode.hasFocus;

    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, keyboardOpen ? 8 : 10),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: SafeArea(
        top: false,
        bottom: !keyboardOpen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
              decoration: BoxDecoration(
                color: hasFocus
                    ? ChativeColors.bgInputFocus
                    : ChativeColors.bgInput,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: hasFocus
                      ? ChativeColors.accent
                      : ChativeColors.borderInput,
                  width: hasFocus ? 1.4 : 1.0,
                ),
                boxShadow: hasFocus
                    ? [
                        BoxShadow(
                          color: ChativeColors.accent.withValues(alpha: 0.2),
                          blurRadius: 16,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promptCtrl,
                      focusNode: _promptFocusNode,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (val) => _handleSend(val),
                      style: const TextStyle(
                        color: ChativeColors.textPrimary,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: listening
                            ? 'Listening...'
                            : 'Ask about sales, stock...',
                        hintStyle: const TextStyle(
                          color: ChativeColors.textMuted,
                          fontSize: 13.5,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isStreaming ? null : _toggleComposerMic,
                    icon: Icon(
                      listening ? Icons.mic : Icons.mic_none_rounded,
                      color: listening
                          ? ChativeColors.errorRed
                          : ChativeColors.textSecondary,
                      size: 21,
                    ),
                    tooltip: 'Voice Input',
                  ),
                  AnimatedPressScale(
                    onTap: _isStreaming
                        ? null
                        : () => _handleSend(_promptCtrl.text),
                    child: Container(
                      width: 40,
                      height: 40,
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _isStreaming
                            ? null
                            : const LinearGradient(
                                colors: [
                                  ChativeColors.accentLight,
                                  ChativeColors.accent,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        color: _isStreaming ? ChativeColors.bgCard : null,
                        boxShadow: _isStreaming
                            ? null
                            : [
                                BoxShadow(
                                  color: ChativeColors.accent.withValues(
                                    alpha: 0.4,
                                  ),
                                  blurRadius: 12,
                                ),
                              ],
                      ),
                      child: Icon(
                        Icons.send_rounded,
                        color: _isStreaming
                            ? ChativeColors.textMuted
                            : Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!keyboardOpen) ...[
              const SizedBox(height: 6),
              const Text(
                'AI Chatbot can analyze complex ERP transactions.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  color: ChativeColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DrawerSegmentButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DrawerSegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        boxShadow: selected ? ChativeColors.blueGlowShadow : null,
      ),
      child: Material(
        color: selected ? ChativeColors.badgeBg : ChativeColors.bgInput,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: selected
                ? ChativeColors.badgeBorder
                : ChativeColors.borderSubtle,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected
                      ? ChativeColors.accentLight
                      : ChativeColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? ChativeColors.accentLight
                          : ChativeColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
