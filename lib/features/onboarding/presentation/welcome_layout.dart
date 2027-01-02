import 'package:flutter/material.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

String words(
  String code,
  String id,
  String en,
  String ja,
  String zh,
  String ko,
) => switch (code) {
  'id' => id,
  'ja' => ja,
  'zh' => zh,
  'ko' => ko,
  _ => en,
};

Widget welcomeTheme(Widget child) => Theme(
  data: ThemeData.dark().copyWith(
    colorScheme: const ColorScheme.dark(onSurface: Colors.white),
  ),
  child: child,
);

class WelcomeButton extends StatelessWidget {
  const WelcomeButton(this.label, this.action, {super.key});
  final String label;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      minimumSize: const Size.fromHeight(56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: action,
    child: Row(
      children: [
        const SizedBox(width: 24),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        const Icon(Icons.arrow_forward),
      ],
    ),
  );
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({
    super.key,
    required this.title,
    required this.description,
    required this.content,
    required this.button,
    required this.back,
  });
  final String title, description;
  final Widget content, button;
  final VoidCallback? back;
  @override
  Widget build(BuildContext context) => welcomeTheme(
    Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          onPressed: back,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const FremLogo(height: 21),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -.7,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 22),
                    content,
                  ],
                ),
              ),
              const SizedBox(height: 8),
              button,
            ],
          ),
        ),
      ),
    ),
  );
}
