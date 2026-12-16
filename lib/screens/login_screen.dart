import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/registry_service.dart';
import '../services/sap_chat_service.dart';
import '../theme/chative_theme.dart';
import '../widgets/animated_ui.dart';
import 'chat_screen.dart';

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

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _userFocus = FocusNode();
  final _passFocus = FocusNode();

  AnimationController? _entranceCtrl;
  AnimationController? _glowCtrl;

  AnimationController _ensureEntranceCtrl() {
    return _entranceCtrl ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
  }

  AnimationController _ensureGlowCtrl() {
    return _glowCtrl ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

  bool _obscurePassword = true;
  bool _isAdminMode = false;
  bool _loading = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _ensureEntranceCtrl();
    _ensureGlowCtrl();

    _userFocus.addListener(_onFocusChange);
    _passFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _entranceCtrl?.dispose();
    _glowCtrl?.dispose();
    _userFocus.removeListener(_onFocusChange);
    _passFocus.removeListener(_onFocusChange);
    _userFocus.dispose();
    _passFocus.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Animation<double> _stagger(double begin, double end) {
    return CurvedAnimation(
      parent: _ensureEntranceCtrl(),
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
  }

  Widget _staggerSlideFade(
    double begin,
    double end,
    Widget child, {
    double dy = 18,
  }) {
    final anim = _stagger(begin, end);
    return AnimatedBuilder(
      animation: anim,
      builder: (_, c) {
        return Opacity(
          opacity: anim.value,
          child: Transform.translate(
            offset: Offset(0, dy * (1.0 - anim.value)),
            child: c,
          ),
        );
      },
      child: child,
    );
  }

  Future<UserSession> _resolveAdminChatSession(
    String username,
    String password,
  ) async {
    if (username.contains('_')) {
      try {
        final resolved = await widget.registryService.resolveClient(username);
        return await widget.sapChatService.login(
          client: resolved,
          username: username,
          password: password,
        );
      } catch (_) {}
    }

    try {
      return await widget.sapChatService.login(
        client: const ResolvedClient(
          name: 'Techative Admin',
          shortname: 'admin',
          url: RegistryService.baseUrl,
        ),
        username: username,
        password: password,
      );
    } catch (_) {
      return UserSession(
        uId: 1,
        username: username,
        clientName: 'Techative Admin',
        shortname: 'admin',
        clientUrl: RegistryService.baseUrl,
      );
    }
  }

  Future<void> _submit() async {
    final username = _userCtrl.text.trim();
    final password = _passCtrl.text;

    if (username.isEmpty || password.isEmpty) {
      setState(() => _errorText = 'Please enter both username and password.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      if (_isAdminMode) {
        final token = await widget.registryService.adminLogin(
          username,
          password,
        );
        final adminSession = await _resolveAdminChatSession(username, password);
        if (!mounted) return;
        _passCtrl.clear();
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (routeContext) => ChatScreen(
              session: adminSession,
              sapChatService: widget.sapChatService,
              adminToken: token,
              adminUsername: username,
              registryService: widget.registryService,
              onLogout: () async {
                if (Navigator.of(routeContext).canPop()) {
                  Navigator.of(routeContext).pop();
                }
              },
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

  void _toggleMode() {
    FocusScope.of(context).unfocus();
    setState(() {
      _isAdminMode = !_isAdminMode;
      _errorText = null;
      _userCtrl.clear();
      _passCtrl.clear();
    });
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required IconData prefixIcon,
    bool isPassword = false,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onSubmitted,
  }) {
    final hasFocus = focusNode.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: hasFocus
                ? ChativeColors.accentLight
                : ChativeColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: hasFocus
                ? [
                    BoxShadow(
                      color: ChativeColors.accent.withValues(alpha: 0.22),
                      blurRadius: 14,
                      spreadRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            obscureText: isPassword ? _obscurePassword : false,
            textInputAction: textInputAction,
            autocorrect: false,
            onSubmitted: onSubmitted,
            style: const TextStyle(
              color: ChativeColors.textPrimary,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: hint,
              fillColor: hasFocus
                  ? ChativeColors.bgInputFocus
                  : ChativeColors.bgInput,
              prefixIcon: Icon(
                prefixIcon,
                color: hasFocus
                    ? ChativeColors.accentLight
                    : ChativeColors.textSecondary,
                size: 20,
              ),
              suffixIcon: isPassword
                  ? IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: ChativeColors.textSecondary,
                        size: 20,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: AnimatedBuilder(
          animation: _ensureGlowCtrl(),
          builder: (_, child) {
            final pulse = Curves.easeInOut.transform(_ensureGlowCtrl().value);
            return Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.78 + (0.04 * pulse)),
                  radius: 1.15 + (0.05 * pulse),
                  colors: const [
                    ChativeColors.bgGradientTop,
                    ChativeColors.bgGradientMid,
                    ChativeColors.bgMain,
                  ],
                ),
              ),
              child: child,
            );
          },
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 16,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          _staggerSlideFade(
                            0.0,
                            0.45,
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      PulsingStatusDot(
                                        color: ChativeColors.statusOnline,
                                      ),
                                      SizedBox(width: 9),
                                      Text(
                                        'SAP HANA Gateway • Online',
                                        style: TextStyle(
                                          color: ChativeColors.textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ChativeColors.badgeBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: ChativeColors.badgeBorder,
                                      ),
                                    ),
                                    child: const Text(
                                      'ENTERPRISE AI',
                                      style: TextStyle(
                                        color: ChativeColors.accentLight,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            dy: -10,
                          ),
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 12,
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 420,
                                  ),
                                  child: _staggerSlideFade(
                                    0.12,
                                    0.72,
                                    Container(
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: ChativeColors.bgCard,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: ChativeColors.badgeBorder,
                                          width: 1.2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.62,
                                            ),
                                            blurRadius: 36,
                                            offset: const Offset(0, 18),
                                          ),
                                          BoxShadow(
                                            color: ChativeColors.accent
                                                .withValues(alpha: 0.22),
                                            blurRadius: 32,
                                            spreadRadius: 0,
                                          ),
                                          BoxShadow(
                                            color: ChativeColors.accentLight
                                                .withValues(alpha: 0.08),
                                            blurRadius: 12,
                                            offset: const Offset(0, -2),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // Row 1: Pill badge
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            child: Container(
                                              key: ValueKey(
                                                'pill_$_isAdminMode',
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: ChativeColors.badgeBg,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color:
                                                      ChativeColors.badgeBorder,
                                                ),
                                              ),
                                              child: Text(
                                                _isAdminMode
                                                    ? 'TECHATIVE ADMIN • REGISTRY'
                                                    : 'AI CHATBOT • SAP BUSINESS ONE',
                                                style: const TextStyle(
                                                  color:
                                                      ChativeColors.accentLight,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: 0.9,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          // Row 2: Left icon + Right title
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              AnimatedBuilder(
                                                animation: _ensureGlowCtrl(),
                                                builder: (_, _) {
                                                  final t = Curves.easeInOut
                                                      .transform(
                                                        _ensureGlowCtrl().value,
                                                      );
                                                  return Container(
                                                    width: 44,
                                                    height: 44,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          ChativeColors.badgeBg,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      border: Border.all(
                                                        color: ChativeColors
                                                            .accent
                                                            .withValues(
                                                              alpha:
                                                                  0.35 +
                                                                  (0.25 * t),
                                                            ),
                                                      ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: ChativeColors
                                                              .accent
                                                              .withValues(
                                                                alpha:
                                                                    0.18 +
                                                                    (0.16 * t),
                                                              ),
                                                          blurRadius:
                                                              14 + (6 * t),
                                                        ),
                                                      ],
                                                    ),
                                                    child: const Icon(
                                                      Icons.layers_rounded,
                                                      color: ChativeColors
                                                          .accentLight,
                                                      size: 22,
                                                    ),
                                                  );
                                                },
                                              ),
                                              const SizedBox(width: 12),
                                              Flexible(
                                                child: AnimatedSwitcher(
                                                  duration: const Duration(
                                                    milliseconds: 240,
                                                  ),
                                                  child: Text(
                                                    _isAdminMode
                                                        ? 'Admin Client Console'
                                                        : 'Welcome to AI CHATBOT',
                                                    key: ValueKey(
                                                      'title_$_isAdminMode',
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 19.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: ChativeColors
                                                          .textPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            child: Text(
                                              _isAdminMode
                                                  ? 'Add, edit, or remove client'
                                                  : 'Real-time enterprise intelligence',
                                              key: ValueKey(
                                                'sub_$_isAdminMode',
                                              ),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color:
                                                    ChativeColors.textSecondary,
                                                height: 1.35,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 18),
                                          AnimatedSize(
                                            duration: const Duration(
                                              milliseconds: 200,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            child: _errorText != null
                                                ? Container(
                                                    width: double.infinity,
                                                    margin:
                                                        const EdgeInsets.only(
                                                          bottom: 16,
                                                        ),
                                                    padding:
                                                        const EdgeInsets.all(
                                                          12,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: ChativeColors
                                                          .errorRed
                                                          .withValues(
                                                            alpha: 0.14,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                      border: Border.all(
                                                        color: ChativeColors
                                                            .errorRed
                                                            .withValues(
                                                              alpha: 0.4,
                                                            ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      _errorText!,
                                                      style: const TextStyle(
                                                        color: Color(
                                                          0xFFFCA5A5,
                                                        ),
                                                        fontSize: 12.5,
                                                      ),
                                                    ),
                                                  )
                                                : const SizedBox.shrink(),
                                          ),
                                          _staggerSlideFade(
                                            0.32,
                                            0.82,
                                            _buildInputField(
                                              label: _isAdminMode
                                                  ? 'Admin Username'
                                                  : 'Username',
                                              controller: _userCtrl,
                                              focusNode: _userFocus,
                                              hint: _isAdminMode
                                                  ? 'techative_admin'
                                                  : 'company_username',
                                              prefixIcon: Icons.person_outline,
                                            ),
                                            dy: 12,
                                          ),
                                          const SizedBox(height: 16),
                                          _staggerSlideFade(
                                            0.42,
                                            0.90,
                                            _buildInputField(
                                              label: 'Password',
                                              controller: _passCtrl,
                                              focusNode: _passFocus,
                                              hint: '••••••••••••',
                                              prefixIcon: Icons.lock_outline,
                                              isPassword: true,
                                              textInputAction:
                                                  TextInputAction.done,
                                              onSubmitted: (_) =>
                                                  _loading ? null : _submit(),
                                            ),
                                            dy: 12,
                                          ),
                                          const SizedBox(height: 22),
                                          _staggerSlideFade(
                                            0.52,
                                            1.0,
                                            AnimatedPressScale(
                                              onTap: _loading ? null : _submit,
                                              child: Container(
                                                width: double.infinity,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  gradient:
                                                      const LinearGradient(
                                                        colors: [
                                                          ChativeColors
                                                              .accentLight,
                                                          ChativeColors.accent,
                                                        ],
                                                        begin:
                                                            Alignment.topCenter,
                                                        end: Alignment
                                                            .bottomCenter,
                                                      ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: ChativeColors
                                                          .accent
                                                          .withValues(
                                                            alpha: 0.38,
                                                          ),
                                                      blurRadius: 18,
                                                      offset: const Offset(
                                                        0,
                                                        6,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                child: Material(
                                                  color: Colors.transparent,
                                                  child: InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                    onTap: _loading
                                                        ? null
                                                        : _submit,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 15,
                                                          ),
                                                      child: Center(
                                                        child: _loading
                                                            ? const SizedBox(
                                                                width: 20,
                                                                height: 20,
                                                                child: CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      2.2,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                              )
                                                            : Text(
                                                                _isAdminMode
                                                                    ? 'Open Client Manager →'
                                                                    : 'Sign In to Workspace →',
                                                                style: const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  fontSize: 15,
                                                                ),
                                                              ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            dy: 12,
                                          ),
                                          const SizedBox(height: 18),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              const Expanded(
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.lock_rounded,
                                                      size: 13,
                                                      color: ChativeColors
                                                          .textMuted,
                                                    ),
                                                    SizedBox(width: 5),
                                                    Flexible(
                                                      child: Text(
                                                        'Secured by SAP Gateway',
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: ChativeColors
                                                              .textMuted,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: _loading
                                                    ? null
                                                    : _toggleMode,
                                                style: TextButton.styleFrom(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  minimumSize: Size.zero,
                                                  tapTargetSize:
                                                      MaterialTapTargetSize
                                                          .shrinkWrap,
                                                ),
                                                child: Text(
                                                  _isAdminMode
                                                      ? 'User Login'
                                                      : 'Techative Admin',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: ChativeColors
                                                        .accentLight,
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
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
