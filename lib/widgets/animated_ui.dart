import 'package:flutter/material.dart';
import '../theme/chative_theme.dart';

/// Glowing pulsing dot for live gateway / online status indicators.
class PulsingStatusDot extends StatefulWidget {
  final Color color;
  final double size;

  const PulsingStatusDot({
    super.key,
    this.color = ChativeColors.statusOnline,
    this.size = 8,
  });

  @override
  State<PulsingStatusDot> createState() => _PulsingStatusDotState();
}

class _PulsingStatusDotState extends State<PulsingStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final t = Curves.easeInOut.transform(_ctrl.value);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.45 + (0.45 * t)),
                blurRadius: 6 + (6 * t),
                spreadRadius: 0.5 + (1.2 * t),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Interactive tap-scale wrapper for cards and buttons.
class AnimatedPressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const AnimatedPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<AnimatedPressScale> createState() => _AnimatedPressScaleState();
}

class _AnimatedPressScaleState extends State<AnimatedPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Three-dot pulsing indicator while AI streams SAP HANA data.
class TypingDotsIndicator extends StatefulWidget {
  final Color color;

  const TypingDotsIndicator({
    super.key,
    this.color = ChativeColors.accent,
  });

  @override
  State<TypingDotsIndicator> createState() => _TypingDotsIndicatorState();
}

class _TypingDotsIndicatorState extends State<TypingDotsIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (_ctrl.value - (i * 0.18)) % 1.0;
            final wave = phase < 0.5 ? phase * 2 : (1.0 - phase) * 2;
            final clamped = wave.clamp(0.0, 1.0);
            return Container(
              margin: EdgeInsets.only(right: i == 2 ? 0 : 4),
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.35 + (0.65 * clamped)),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Animated glowing sky-blue sweep bar along the bottom of active thinking/streaming cards.
class AnimatedBlueSweepBar extends StatefulWidget {
  final double height;

  const AnimatedBlueSweepBar({super.key, this.height = 2.5});

  @override
  State<AnimatedBlueSweepBar> createState() => _AnimatedBlueSweepBarState();
}

class _AnimatedBlueSweepBarState extends State<AnimatedBlueSweepBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          final pos = (_ctrl.value * 2.0) - 0.5;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(pos - 0.55, 0),
                end: Alignment(pos + 0.55, 0),
                colors: [
                  Colors.transparent,
                  ChativeColors.accent.withValues(alpha: 0.35),
                  ChativeColors.accentLight,
                  ChativeColors.accent.withValues(alpha: 0.35),
                  Colors.transparent,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
