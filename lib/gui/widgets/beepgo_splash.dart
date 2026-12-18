import 'dart:math' as math;

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/utils/config.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;

/// Same recolour the app headers use: navy logo strokes become white, the
/// gold `Go` and road dashes stay gold.
const ColorFilter _kOnNavyLogoFilter = ColorFilter.matrix(<double>[
  1.0, 0.0, 2.4, 0.0, 0.0,
  0.0, 1.0, 2.1, 0.0, 0.0,
  0.0, 0.0, 2.5, 0.0, 0.0,
  0.0, 0.0, 0.0, 1.0, 0.0,
]);

/// Branded launch screen shown while the app initialises.
///
/// Everything is sized from the shortest screen side, so the layout keeps the
/// same proportions on small phones, large phones and tablets, and ignores the
/// system font scale (the splash is a brand mark, not readable content).
class BeepGoSplash extends StatefulWidget {
  final bool isRtl;
  const BeepGoSplash({super.key, required this.isRtl});

  @override
  State<BeepGoSplash> createState() => _BeepGoSplashState();
}

class _BeepGoSplashState extends State<BeepGoSplash>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end) => CurvedAnimation(
        parent: _intro,
        curve: Interval(begin, end, curve: Curves.easeOutCubic),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final unit = math.min(size.shortestSide, 520.0);
    final tagSize = (unit * 0.04).clamp(13.0, 18.0);

    final mark = _interval(0.0, 0.6);
    final tag = _interval(0.45, 1.0);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: widget.isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.25),
              radius: 1.15,
              colors: [AppTheme.primary, AppTheme.darkPrimary, Color(0xFF030D22)],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
          child: SizedBox.expand(
            child: SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 5),

                  // ── Logo ─────────────────────────────────────
                  FadeTransition(
                    opacity: mark,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.88, end: 1).animate(mark),
                      child: ColorFiltered(
                        colorFilter: _kOnNavyLogoFilter,
                        child: Image.asset(
                          'assets/images/beepgo_logo.png',
                          width: unit * 0.8,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                  // ── Tagline ──────────────────────────────────
                  FadeTransition(
                    opacity: tag,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: unit * 0.1),
                      child: Text(
                        widget.isRtl
                            ? 'رحلتك اليومية، أذكى وأسهل'
                            : 'Your daily ride, smarter and easier',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: tagSize,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),

                  const Spacer(flex: 6),

                  // ── Loading bar ──────────────────────────────
                  FadeTransition(
                    opacity: tag,
                    child: _LoadingBar(
                      animation: _loop,
                      width: unit * 0.22,
                    ),
                  ),

                  SizedBox(height: unit * 0.06),

                  // ── Version ──────────────────────────────────
                  FadeTransition(
                    opacity: tag,
                    child: Text(
                      'v${Config.systemVersion}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.35),
                        fontSize: 11,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),

                  SizedBox(height: unit * 0.05),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin track with a gold segment sliding across it.
class _LoadingBar extends StatelessWidget {
  final Animation<double> animation;
  final double width;
  const _LoadingBar({required this.animation, required this.width});

  @override
  Widget build(BuildContext context) {
    final segment = width * 0.38;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Container(
        width: width,
        height: 3,
        color: Colors.white.withValues(alpha: 0.12),
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(animation.value);
            return Stack(
              children: [
                Positioned(
                  left: -segment + (width + segment) * t,
                  top: 0,
                  bottom: 0,
                  width: segment,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.gold,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
