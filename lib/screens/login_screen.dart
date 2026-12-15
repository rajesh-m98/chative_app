import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/registry_service.dart';
import '../services/sap_chat_service.dart';
import '../theme/chative_theme.dart';
import 'admin_clients_screen.dart';

class LoginScreen extends StatefulWidget {
  final RegistryService registryService;
  final SapChatService sapChatService;
  final Future<void> Function(UserSession session) onUserAuthenticated;

  const LoginScreen({
    super.key,
    required this.registryService,
    required this.sapChatService,
    required this.onUserAuthenticated,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isAdminMode = false;
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _userCtrl.text.trim();
    final password = _passCtrl.text;

    if (username.isEmpty || password.isEmpty) {
      setState(() => _errorText = 'Please enter both username and password.');
      return;
    }

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      if (_isAdminMode) {
        final token = await widget.registryService.adminLogin(username, password);
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AdminClientsScreen(
              adminToken: token,
              registryService: widget.registryService,
            ),
          ),
        );
      } else {
        final client = await widget.registryService.resolveClient(username);
        final session = await widget.sapChatService.login(
          client: client,
          username: username,
          password: password,
        );
        await widget.onUserAuthenticated(session);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.7),
            radius: 1.1,
            colors: [
              ChativeColors.bgGradientTop,
              ChativeColors.bgGradientMid,
              ChativeColors.bgMain,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: ChativeColors.statusGreen,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: ChativeColors.statusGreen, blurRadius: 8),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'SAP HANA Gateway • Online',
                          style: TextStyle(color: ChativeColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: ChativeColors.accentSubtle,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: ChativeColors.accent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Text(
                        'ENTERPRISE AI',
                        style: TextStyle(
                          color: ChativeColors.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: ChativeColors.bgCard,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: ChativeColors.borderSubtle),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 32,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: ChativeColors.accentSubtle,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: ChativeColors.accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Icon(
                                Icons.layers_rounded,
                                color: ChativeColors.accent,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _isAdminMode
                                  ? 'TECHATIVE ADMIN • REGISTRY'
                                  : 'CHATIVE • SAP BUSINESS ONE',
                              style: const TextStyle(
                                color: ChativeColors.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isAdminMode ? 'Admin Client Console' : 'Welcome to CHATIVE',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: ChativeColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _isAdminMode
                                  ? 'Add, edit, or remove client SAP endpoints'
                                  : 'Sign in with your company prefix (e.g. PAI_JOHN)',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                color: ChativeColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_errorText != null)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: ChativeColors.errorRed.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: ChativeColors.errorRed.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  _errorText!,
                                  style: const TextStyle(
                                    color: Color(0xFFFCA5A5),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            TextField(
                              controller: _userCtrl,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration: InputDecoration(
                                labelText: _isAdminMode ? 'Admin Username' : 'Username',
                                hintText: _isAdminMode ? 'techative_admin' : 'e.g. PAI_JOHN',
                                prefixIcon: const Icon(
                                  Icons.person_outline,
                                  color: ChativeColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _passCtrl,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _loading ? null : _submit(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                hintText: '••••••••••••',
                                prefixIcon: const Icon(
                                  Icons.lock_outline,
                                  color: ChativeColors.textSecondary,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () =>
                                      setState(() => _obscurePassword = !_obscurePassword),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: ChativeColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _loading ? null : _submit,
                                child: _loading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        _isAdminMode
                                            ? 'Open Client Manager →'
                                            : 'Sign In to Workspace →',
                                      ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.lock_rounded, size: 13, color: ChativeColors.textMuted),
                                    SizedBox(width: 5),
                                    Text(
                                      'SAP Enterprise Gateway',
                                      style: TextStyle(fontSize: 11, color: ChativeColors.textMuted),
                                    ),
                                  ],
                                ),
                                TextButton(
                                  onPressed: _loading
                                      ? null
                                      : () {
                                          setState(() {
                                            _isAdminMode = !_isAdminMode;
                                            _errorText = null;
                                          });
                                        },
                                  child: Text(
                                    _isAdminMode ? 'User Login' : 'Techative Admin',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: ChativeColors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
}
