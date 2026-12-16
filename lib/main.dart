import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models/models.dart';
import 'screens/chat_screen.dart';
import 'screens/force_update_screen.dart';
import 'screens/login_screen.dart';
import 'services/app_update_service.dart';
import 'services/registry_service.dart';
import 'services/sap_chat_service.dart';
import 'theme/chative_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChativeApp());
}

class ChativeApp extends StatefulWidget {
  const ChativeApp({super.key});

  @override
  State<ChativeApp> createState() => _ChativeAppState();
}

class _ChativeAppState extends State<ChativeApp> with WidgetsBindingObserver {
  static const String _sessionKey = 'chative_user_session';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final RegistryService _registryService = RegistryService();
  final SapChatService _sapChatService = SapChatService();

  UserSession? _session;
  bool _restoring = true;
  UpdateCheckResult? _forceUpdate;
  DateTime? _lastUpdateCheckAt;
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_restoring) {
      final last = _lastUpdateCheckAt;
      if (last == null || DateTime.now().difference(last) > const Duration(seconds: 30)) {
        _checkUpdate();
      }
    }
  }

  Future<void> _bootstrap() async {
    await Future.wait([_restoreSession(), _checkUpdate()]);
    if (mounted) setState(() => _restoring = false);
  }

  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    try {
      final result = await AppUpdateService.checkForceUpdate();
      _lastUpdateCheckAt = DateTime.now();
      if (!mounted) return;
      setState(() {
        _forceUpdate = result.required ? result : null;
      });
    } finally {
      _checkingUpdate = false;
    }
  }

  Future<void> _restoreSession() async {
    try {
      final raw = await _storage.read(key: _sessionKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _session = UserSession.fromJson(decoded);
      }
    } catch (_) {
      _session = null;
    }
  }

  Future<void> _saveSession(UserSession session) async {
    await _storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));
    if (mounted) setState(() => _session = session);
  }

  Future<void> _logout() async {
    await _storage.delete(key: _sessionKey);
    if (mounted) setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CHATIVE',
      debugShowCheckedModeBanner: false,
      theme: buildChativeTheme(),
      home: _restoring
          ? const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: ChativeColors.accent),
              ),
            )
          : _forceUpdate != null
              ? ForceUpdateScreen(
                  status: _forceUpdate!,
                  onRetryCheck: _checkUpdate,
                )
              : _session == null
                  ? LoginScreen(
                      registryService: _registryService,
                      sapChatService: _sapChatService,
                      onUserAuthenticated: _saveSession,
                    )
                  : ChatScreen(
                      session: _session!,
                      sapChatService: _sapChatService,
                      onLogout: _logout,
                    ),
    );
  }
}
