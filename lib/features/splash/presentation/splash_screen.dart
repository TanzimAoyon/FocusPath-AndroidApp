import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';

/// Custom animated FocusPath launch splash screen (~1.9s total):
/// - Step 1: Green square slides in smoothly from the left and stops in place.
/// - Step 2: White arrow slides up from the bottom and lands cleanly on the green square.
/// - Step 3: "FocusPath" fades in with a subtle slide.
/// - Bottom Center: "By ReverieSoft" aligned neatly at the bottom center.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.onAnimationComplete,
    this.duration = const Duration(milliseconds: 1900),
  });

  final VoidCallback? onAnimationComplete;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _boxSlide;
  late final Animation<double> _boxOpacity;
  late final Animation<Offset> _arrowSlide;
  late final Animation<double> _arrowOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _creditOpacity;

  bool _notifiedComplete = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    // Step 1 (0% -> 36%): Green square slides in smoothly from the left
    _boxSlide = Tween<Offset>(
      begin: const Offset(-3.2, 0.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.36, curve: Curves.easeOutCubic),
      ),
    );
    _boxOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.18, curve: Curves.easeOut),
      ),
    );

    // Step 2 (32% -> 66%): Arrow slides up from the bottom onto the green square
    _arrowSlide = Tween<Offset>(
      begin: const Offset(0.0, 4.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.32, 0.66, curve: Curves.easeOutBack),
      ),
    );
    _arrowOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.32, 0.48, curve: Curves.easeOut),
      ),
    );

    // Step 3 (62% -> 90%): "FocusPath" fades in with a slight slide
    _titleSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.32),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.62, 0.90, curve: Curves.easeOutCubic),
      ),
    );
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.62, 0.90, curve: Curves.easeOut),
      ),
    );

    // Subtle bottom attribution fade-in
    _creditOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.55, 0.92, curve: Curves.easeOut),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_notifiedComplete) {
        _notifiedComplete = true;
        widget.onAnimationComplete?.call();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      if (!_notifiedComplete) {
        _notifiedComplete = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onAnimationComplete?.call();
        });
      }
    } else {
      _controller.forward();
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
    const double logoSize = 76;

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
                          // Step 1: Green square sliding in from the left
                          FadeTransition(
                            opacity: _boxOpacity,
                            child: SlideTransition(
                              position: _boxSlide,
                              child: Container(
                                key: const ValueKey<String>(
                                  'splash_green_square',
                                ),
                                width: logoSize,
                                height: logoSize,
                                decoration: BoxDecoration(
                                  color: FocusPathColors.primaryGreen,
                                  borderRadius: BorderRadius.circular(
                                    logoSize * 0.32,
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
                            ),
                          ),
                          // Step 2: Crisp arrow sliding up from the bottom onto the square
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
            // Bottom center attribution
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: FadeTransition(
                  opacity: _creditOpacity,
                  child: Text(
                    'By ReverieSoft',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fp.mutedInk,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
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
