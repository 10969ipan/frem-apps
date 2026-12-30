import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/app_preferences_provider.dart';

Future<void> enterStudio(BuildContext context, WidgetRef ref) async {
  await ref.read(appPreferencesProvider.notifier).completeOnboarding();
  if (context.mounted) context.go('/home');
}
