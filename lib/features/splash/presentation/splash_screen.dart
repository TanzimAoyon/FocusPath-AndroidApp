import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/services/app_settings_controller.dart';
import '../../../core/theme/focuspath_colors.dart';
import '../../auth/presentation/auth_controller.dart';

/// Custom animated FocusPath initial route (`MaterialApp.home`) & parallel loader:
///
/// - Renders the FocusPath cream/dark-forest canvas on frame 1 with zero delay.
/// - Starts app initialization (Supabase, settings, notifications, session restore)
///   immediately in parallel, while waiting until after the first frame + 250ms
///   (`WidgetsBinding.instance.addPostFrameCallback` + `Future.delayed(250ms)`)
///   before calling `_controller.forward()` so cold-start frame lag never skips
///   the animation.
/// - Awaits BOTH `_controller.forward()` completion AND app initialization via
///   `Future.wait` before navigating to the next route (`onReady` / `nextScreenBuilder`).
///
/// Choreography (~1.9s):
/// - Step 1: Green square rolls in clockwise from off-screen left (`-4π -> 0` rad)
///   with `Curves.easeOutCubic` deceleration and lands cleanly upright.
/// - Step 2: Crisp white arrow slides up from the bottom and lands on the green square.
/// - Step 3: "FocusPath" fades and slides in smoothly.
/// - Bottom Center: Bold, high-contrast "By ReverieSoft".
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.onReady,
    this.nextScreenBuilder,
    this.duration = const Duration(milliseconds: 1900),
    this.startDelay = const Duration(milliseconds: 250),
    this.initializerOverride,
  });

  final VoidCallback? onReady;
  final WidgetBuilder? nextScreenBuilder;
  final Duration duration;
  final Duration startDelay;
  final Future<void> Function()? initializerOverride;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  static bool _supabaseInitialized = false;

  late final AnimationController _controller;
  late final Animation<double> _rollProgress;
  late final Animation<double> _boxOpacity;
  late final Animation<Offset> _arrowSlide;
  late final Animation<double> _arrowOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _creditOpacity;

  late final Future<void> _initFuture;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    // Step 1 (0% -> 42%): Green square rolls in clockwise from off-screen left
    _rollProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutCubic),
    );
    _boxOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.14, curve: Curves.easeOut),
      ),
    );

    // Step 2 (40% -> 70%): Arrow slides up from bottom and lands cleanly on the square
    _arrowSlide = Tween<Offset>(
      begin: const Offset(0.0, 4.4),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.40, 0.70, curve: Curves.easeOutBack),
      ),
    );
    _arrowOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.40, 0.54, curve: Curves.easeOut),
      ),
    );

    // Step 3 (68% -> 94%): "FocusPath" fades and slides in smoothly
    _titleSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.30),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.68, 0.94, curve: Curves.easeOutCubic),
      ),
    );
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.68, 0.94, curve: Curves.easeOut),
      ),
    );

    // Bottom center "By ReverieSoft" stays bold & cleanly visible
    _creditOpacity = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );

    // Begin app/Supabase initialization immediately in parallel with rendering frame 1
    _initFuture = _initializeAppServices();

    // Do NOT start _controller.forward() inside initState(); wait until the first
    // frame is visibly rendered + 250ms settle so cold-start lag never skips it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_runSplashSequence());
    });
  }

  Future<void> _runSplashSequence() async {
    final animationFuture = _playAnimationAfterFirstFrame();

    // Wait for BOTH the full animation AND app/Supabase initialization before routing.
    await Future.wait<void>([
      animationFuture,
      _initFuture,
    ]);

    if (!mounted || _navigated) return;
    _navigated = true;

    widget.onReady?.call();

    final nextBuilder = widget.nextScreenBuilder;
    if (nextBuilder != null && mounted) {
      await Navigator.of(context).pushReplacement<void, void>(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (context, _, _) => nextBuilder(context),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: animation,
            child: child,
          ),
        ),
      );
    }
  }

  Future<void> _playAnimationAfterFirstFrame() async {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }

    if (widget.startDelay > Duration.zero) {
      await Future<void>.delayed(widget.startDelay);
    }
    if (!mounted) return;

    try {
      await _controller.forward().orCancel;
    } on TickerCanceled {
      // Widget disposed before completion; safe to ignore.
    }
  }

  Future<void> _initializeAppServices() async {
    if (widget.initializerOverride != null) {
      await widget.initializerOverride!();
      return;
    }

    await Future.wait<void>([
      _initOptionalSupabase(),
      _safeRun(
        () => ref.read(appSettingsProvider.notifier).ensureHydrated(),
      ),
      _safeRun(
        () => ref.read(notificationServiceProvider).initialize(),
      ),
      _safeRun(
        () => ref.read(authControllerProvider.notifier).ensureSessionRestored(),
      ),
    ]);
  }

  Future<void> _initOptionalSupabase() async {
    if (!AppConfig.hasDirectSupabaseConfig || _supabaseInitialized) return;
    _supabaseInitialized = true;
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
      );
    } catch (_) {
      // Primary auth & state sync run through FocusPath's Vercel API.
    }
  }

  Future<void> _safeRun(Future<void> Function() task) async {
    try {
      await task();
    } catch (_) {
      // Never stall splash completion on non-fatal platform init errors.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    const double logoSize = 78;
    // Start fully off-screen left so the rolling square travels smoothly into center.
    final double startOffsetX = -((screenWidth * 0.5) + logoSize);

    return Scaffold(
      backgroundColor: fp.softCanvas,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: RepaintBoundary(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: logoSize,
                      height: logoSize,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          // Step 1: Rolling green square (left -> center + 2 clockwise 360° rotations)
                          AnimatedBuilder(
                            animation: _controller,
                            child: Container(
                              key: const ValueKey<String>(
                                'splash_green_square',
                              ),
                              width: logoSize,
                              height: logoSize,
                              decoration: BoxDecoration(
                                color: FocusPathColors.primaryGreen,
                                borderRadius: BorderRadius.circular(
                                  logoSize * 0.30,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: FocusPathColors.deepForestGreen,
                                    offset: Offset(0, 4),
                                    blurRadius: 0,
                                  ),
                                ],
                              ),
                            ),
                            builder: (context, child) {
                              final t = _rollProgress.value;
                              final dx = startOffsetX * (1.0 - t);
                              // -4π -> 0 rad = 2 clockwise 360° rolls ending cleanly upright at 0 rad
                              final angle = -4.0 * math.pi * (1.0 - t);
                              return Opacity(
                                opacity: _boxOpacity.value,
                                child: Transform.translate(
                                  offset: Offset(dx, 0),
                                  child: Transform.rotate(
                                    angle: angle,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                          ),
                          // Step 2: Crisp arrow sliding up from bottom onto the green square
                          FadeTransition(
                            opacity: _arrowOpacity,
                            child: SlideTransition(
                              position: _arrowSlide,
                              child: const Icon(
                                Icons.north_east_rounded,
                                key: ValueKey<String>('splash_arrow_icon'),
                                color: Colors.white,
                                size: logoSize * 0.58,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Step 3: "FocusPath" fade + slight slide
                    FadeTransition(
                      opacity: _titleOpacity,
                      child: SlideTransition(
                        position: _titleSlide,
                        child: Text(
                          'FocusPath',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.6,
                            color: fp.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // High-contrast bottom center branding
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: FadeTransition(
                  opacity: _creditOpacity,
                  child: Text(
                    'By ReverieSoft',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: fp.ink,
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
}
