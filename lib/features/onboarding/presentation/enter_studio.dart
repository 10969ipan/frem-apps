import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/workspace_picker.dart';

Future<void> enterStudio(BuildContext context, WidgetRef ref) async {
  if (!await pickWorkspace(context, onboarding: true)) return;
  if (context.mounted) context.go('/home');
}
