import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import 'welcome_layout.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashState();
}

class _SplashState extends State<SplashScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const photos = ['mountain', 'city', 'portrait', 'coast', 'meadow'];
  late final clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) advance(1);
        });
  int index = 0;
  final heldZoom = List<double>.filled(photos.length, 0);
  double drag = 0;
  bool reduced = false;
  bool paused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    sync();
    preload();
  }

  void preload() {
    precacheImage(
      AssetImage('assets/welcome/${photos[(index + 1) % photos.length]}.webp'),
      context,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    paused = state != AppLifecycleState.resumed;
    sync();
  }

  void sync() {
    if (reduced || paused) {
      clock.stop();
    } else if (!clock.isAnimating) {
      clock.forward();
    }
  }

  void advance(int step) {
    heldZoom[index] = clock.value;
    setState(() => index = (index + step) % photos.length);
    clock.reset();
    sync();
    preload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slide = index;
    final lang = Localizations.localeOf(context).languageCode;
    void next() => context.go('/language');
    return welcomeTheme(
      Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => drag = 0,
          onHorizontalDragUpdate: (d) => drag += d.delta.dx,
          onHorizontalDragEnd: (d) {
            final speed = d.primaryVelocity ?? 0;
            if (drag.abs() > 32 || speed.abs() > 300) {
              advance((speed.abs() > 300 ? speed : drag) < 0 ? 1 : -1);
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(
                child: AnimatedSwitcher(
                  duration: reduced
                      ? Duration.zero
                      : const Duration(seconds: 1),
                  switchInCurve: Curves.easeInOut,
                  switchOutCurve: const Threshold(0),
                  layoutBuilder: (current, previous) => Stack(
                    fit: StackFit.expand,
                    children: [...previous, ?current],
                  ),
                  child: AnimatedBuilder(
                    key: ValueKey(photos[index]),
                    animation: clock,
                    child: Image.asset(
                      'assets/welcome/${photos[index]}.webp',
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                    builder: (context, child) => Transform.scale(
                      scale: reduced
                          ? 1
                          : 1 +
                                .06 *
                                    (index == slide
                                        ? clock.value
                                        : heldZoom[slide]),
                      child: child,
                    ),
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black54,
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black87,
                      Colors.black,
                    ],
                    stops: [0, .21, .45, .84, 1],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const FremLogo(height: 25),
                          const Spacer(),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                            ),
                            onPressed: next,
                            icon: const Icon(Icons.language, size: 19),
                            label: Text(lang.toUpperCase()),
                          ),
                        ],
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  words(
                                    lang,
                                    'Setiap foto\npunya cerita.',
                                    'Every photo\ntells a story.',
                                    '写真には、\n物語がある。',
                                    '每张照片都有故事。',
                                    '사진마다 이야기가 있어요.',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 40,
                                    height: 1.06,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.3,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  words(
                                    lang,
                                    'Atur cahaya, olah warna, dan temukan gaya visualmu.',
                                    'Shape light, explore color, and find your style.',
                                    '光と色を調整して、自分のスタイルを見つけよう。',
                                    '调整光线和色彩，找到你的风格。',
                                    '빛과 색을 조절하고 나만의 스타일을 찾아보세요.',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.4,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),
                      AnimatedBuilder(
                        animation: clock,
                        builder: (_, _) => Row(
                          children: [
                            for (var i = 0; i < photos.length; i++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: LinearProgressIndicator(
                                    minHeight: 2,
                                    color: Colors.white,
                                    backgroundColor: Colors.white30,
                                    value: i < index
                                        ? 1
                                        : i > index
                                        ? 0
                                        : reduced
                                        ? 1
                                        : clock.value,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      WelcomeButton(
                        words(lang, 'Mulai', 'Start', '始める', '开始', '시작'),
                        next,
                      ),
                    ],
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
