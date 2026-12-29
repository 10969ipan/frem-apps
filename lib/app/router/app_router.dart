import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/frem_scaffold_shell.dart';
import '../../features/editor/presentation/edit_hub_screen.dart';
import '../../features/editor/presentation/editor_workspace_screen.dart';
import '../../features/export/presentation/export_done_screen.dart';
import '../../features/export/presentation/export_options_screen.dart';
import '../../features/export/presentation/export_progress_screen.dart';
import '../../features/gallery/presentation/batch_edit_screen.dart';
import '../../features/gallery/presentation/gallery_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/onboarding/presentation/language_selection_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/language',
        builder: (context, state) => const LanguageSelectionScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            FremScaffoldShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/edit',
                builder: (context, state) => const EditHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/gallery',
                builder: (context, state) => const GalleryScreen(),
                routes: [
                  GoRoute(
                    path: 'batch',
                    builder: (context, state) => const BatchEditScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/editor/:photoId',
        builder: (context, state) => EditorWorkspaceScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
      GoRoute(
        path: '/export/:photoId',
        builder: (context, state) => ExportOptionsScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
      GoRoute(
        path: '/export/:photoId/progress',
        builder: (context, state) => ExportProgressScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
      GoRoute(
        path: '/export/:photoId/done',
        builder: (context, state) => ExportDoneScreen(
          photoId: state.pathParameters['photoId'] ?? 'unknown',
        ),
      ),
    ],
  );
});
