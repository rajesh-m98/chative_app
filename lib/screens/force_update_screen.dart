import 'package:flutter/material.dart';

import '../services/app_update_service.dart';
import '../theme/chative_theme.dart';

class ForceUpdateScreen extends StatefulWidget {
  final UpdateCheckResult status;
  final Future<void> Function() onRetryCheck;

  const ForceUpdateScreen({
    super.key,
    required this.status,
    required this.onRetryCheck,
  });

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _busy = false;

  Future<void> _handleUpdateTap() async {
    setState(() => _busy = true);
    try {
      await AppUpdateService.triggerUpdate(widget.status.storeUrl);
      await widget.onRetryCheck();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleRetryTap() async {
    setState(() => _busy = true);
    try {
      await widget.onRetryCheck();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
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
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Container(
                    padding: const EdgeInsets.all(26),
                    decoration: BoxDecoration(
                      color: ChativeColors.bgCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: ChativeColors.borderSubtle),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: ChativeColors.badgeBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: ChativeColors.badgeBorder,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: ChativeColors.accent.withValues(
                                  alpha: 0.22,
                                ),
                                blurRadius: 18,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.system_update_rounded,
                            color: ChativeColors.accentLight,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Update Required',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: ChativeColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'A newer version of AI CHATBOT (${widget.status.latestVersion}) is required to continue. Please update from Google Play Store.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: ChativeColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Installed: v${widget.status.currentVersion}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ChativeColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _busy ? null : _handleUpdateTap,
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.download_rounded),
                            label: Text(_busy ? 'Checking...' : 'Update Now'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _busy ? null : _handleRetryTap,
                          child: const Text(
                            'I already updated — Check Again',
                            style: TextStyle(
                              color: ChativeColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
