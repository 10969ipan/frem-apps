import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.pageMargin),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'v1.0',
                    style: FremTypography.mono(color: scheme.onSurfaceVariant),
                  ),
                  TextButton(
                    onPressed: () => context.go('/home'),
                    child: Text(l10n.skip),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                'frem',
                style: Theme.of(context).textTheme.displayLarge,
              ),
              const SizedBox(height: FremSpacing.gutterXs),
              Text(
                l10n.tagline,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterLg),
              OutlinedButton.icon(
                onPressed: () => context.go('/language'),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(l10n.startEditing),
              ),
              const Spacer(),
              Text(
                '© 2026 Tim Frem',
                style: FremTypography.mono(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
